import { env, exports } from "cloudflare:workers";
import { describe, expect, it } from "vitest";
import worker from "../src/index";
import { ORIGIN, fakeLimiter, gameHeaders, get, post, postWith, seedScores } from "./helpers";

const PAGES = "https://theraccoonbear.github.io";
const ELSEWHERE = "https://evil.example.com";
const GAME_QUERY = "/top_scores?order=score.desc&limit=10&select=player_name,score,difficulty";
const SCORE = JSON.stringify({ player_id: "p", player_name: "ACE", score: 900, wave: 2, session: "s" });
const EVENT = JSON.stringify({ session: "s", ev_time: 1, event: "session_start", player_id: "p", data: "x=1" });

function preflight(path: string, origin: string, method = "POST"): Promise<Response> {
  return exports.default.fetch(
    new Request(ORIGIN + path, {
      method: "OPTIONS",
      headers: {
        Origin: origin,
        "Access-Control-Request-Method": method,
        "Access-Control-Request-Headers": "apikey,authorization,content-type,prefer",
      },
    }),
  );
}

function expectCors(res: Response, origin = PAGES): void {
  expect(res.headers.get("Access-Control-Allow-Origin")).toBe(origin);
  expect(res.headers.get("Vary")).toBe("Origin");
}

function expectNoCors(res: Response): void {
  for (const [name] of res.headers) expect(name).not.toMatch(/^access-control-/);
  expect(res.headers.get("Vary")).toBeNull();
}

describe("CORS (#552)", () => {
  it("allows only the GitHub Pages origin in wrangler.toml: no wildcard, no localhost", () => {
    expect(env.CORS_ORIGINS).toBe(PAGES);
  });

  it("answers a preflight from an allowed origin with 204 and the game's methods and headers", async () => {
    for (const path of ["/sss_telemetry", "/scores", "/top_scores", "/rest/v1/scores"]) {
      const res = await preflight(path, PAGES);
      expect(res.status).toBe(204);
      expect(await res.text()).toBe("");
      expectCors(res);
      expect(res.headers.get("Access-Control-Allow-Methods")).toBe("GET, POST, OPTIONS");
      const allowed = res.headers.get("Access-Control-Allow-Headers")!.split(", ").map((h) => h.toLowerCase());
      expect(allowed).toEqual(expect.arrayContaining(["apikey", "authorization", "content-type", "prefer", "accept"]));
      expect(Number(res.headers.get("Access-Control-Max-Age"))).toBeGreaterThan(0);
    }
  });

  it("gives a preflight from an unlisted origin no CORS headers, as before", async () => {
    for (const origin of [ELSEWHERE, "http://theraccoonbear.github.io", PAGES + ".evil.com", "null", "*"]) {
      const res = await preflight("/scores", origin);
      expect(res.status).toBe(405);
      expectNoCors(res);
    }
  });

  it("adds the headers to a telemetry POST and a scores POST from an allowed origin", async () => {
    const telem = await post("/sss_telemetry", EVENT, { ...gameHeaders(), Origin: PAGES });
    expect(telem.status).toBe(201);
    expectCors(telem);
    const score = await post("/scores", SCORE, { ...gameHeaders(), Origin: PAGES });
    expect(score.status).toBe(201);
    expectCors(score);
  });

  it("adds the headers to a top_scores GET from an allowed origin, body unchanged", async () => {
    await seedScores([["ACE", 1234, 4]]);
    const res = await get(GAME_QUERY, { ...gameHeaders(), Origin: PAGES });
    expect(res.status).toBe(200);
    expectCors(res);
    expect(res.headers.get("Content-Type")).toBe("application/json");
    expect(await res.text()).toBe('[{"player_name":"ACE","score":1234,"difficulty":"normal"}]');
  });

  it("adds the headers to 4xx responses from an allowed origin", async () => {
    const withOrigin = (h: Record<string, string>) => ({ ...h, Origin: PAGES });
    const cases: [Promise<Response>, number][] = [
      [post("/sss_telemetry", EVENT, withOrigin(gameHeaders("wrong"))), 401],
      [post("/scores", "{not json", withOrigin(gameHeaders())), 400],
      [get("/scores", withOrigin({})), 405],
      [get("/top_scores?limit=0", withOrigin({})), 400],
      [get("/nope", withOrigin({})), 404],
    ];
    for (const [pending, status] of cases) {
      const res = await pending;
      expect(res.status).toBe(status);
      expectCors(res);
      expect(((await res.json()) as { message: string }).message).toBeTruthy();
    }
    const limiter = fakeLimiter(0);
    const limited = await postWith({ SCORES_LIMITER: limiter }, "/scores", SCORE, "10.9.9.9", withOrigin(gameHeaders()));
    expect(limited.status).toBe(429);
    expectCors(limited);
  });

  it("adds the headers to 5xx responses from an allowed origin", async () => {
    const noKey = await postWith({ API_KEY: "" }, "/scores", SCORE, "10.9.9.8", { ...gameHeaders(), Origin: PAGES });
    expect(noKey.status).toBe(500);
    expectCors(noKey);

    const brokenDb = {
      ...env,
      DB: {
        prepare() {
          throw new Error("db down");
        },
      } as unknown as D1Database,
    };
    const req = new Request(ORIGIN + GAME_QUERY, { headers: { Origin: PAGES } });
    const res = await worker.fetch(req, brokenDb);
    expect(res.status).toBe(500);
    expectCors(res);
    expect(await res.json()).toEqual({ message: "internal error" });
  });

  it("leaves requests with no Origin exactly as before", async () => {
    await seedScores([["ACE", 1234, 4]]);
    const read = await get(GAME_QUERY, gameHeaders());
    expect(read.status).toBe(200);
    expectNoCors(read);
    const write = await post("/scores", SCORE);
    expect(write.status).toBe(201);
    expectNoCors(write);
    const bad = await post("/scores", "{not json");
    expect(bad.status).toBe(400);
    expectNoCors(bad);
    const options = await exports.default.fetch(new Request(ORIGIN + "/scores", { method: "OPTIONS" }));
    expect(options.status).toBe(405);
    expectNoCors(options);

    const brokenDb = { ...env, DB: { prepare: () => { throw new Error("db down"); } } as unknown as D1Database };
    await expect(worker.fetch(new Request(ORIGIN + GAME_QUERY), brokenDb)).rejects.toThrow("db down");
  });

  it("gives an unlisted origin's normal and error responses no CORS headers", async () => {
    const ok = await post("/sss_telemetry", EVENT, { ...gameHeaders(), Origin: ELSEWHERE });
    expect(ok.status).toBe(201);
    expectNoCors(ok);
    const bad = await get("/top_scores?limit=0", { Origin: ELSEWHERE });
    expect(bad.status).toBe(400);
    expectNoCors(bad);
  });

  it("reads the allow-list from CORS_ORIGINS, comma-separated, and allows nothing when unset", async () => {
    const local = "http://localhost:8080";
    const req = (origin: string) => new Request(ORIGIN + GAME_QUERY, { headers: { Origin: origin } });
    const listed = await worker.fetch(req(local), { ...env, CORS_ORIGINS: `${PAGES}, ${local}` });
    expectCors(listed, local);
    const unset = await worker.fetch(req(PAGES), { ...env, CORS_ORIGINS: undefined });
    expectNoCors(unset);
  });
});
