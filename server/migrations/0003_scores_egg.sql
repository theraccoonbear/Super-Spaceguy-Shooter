-- An easter-egg run (#378: the slingshot's 1UP collected) is stored like any score but never
-- shown on the leaderboard (top_scores reads egg = 0 only).
ALTER TABLE scores ADD COLUMN egg INTEGER NOT NULL DEFAULT 0;
