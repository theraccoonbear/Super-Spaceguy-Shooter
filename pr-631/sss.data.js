
  var Module = typeof Module !== 'undefined' ? Module : {};

  if (!Module['expectedDataFileDownloads']) Module['expectedDataFileDownloads'] = 0;
  Module['expectedDataFileDownloads']++;
  (() => {
    // Do not attempt to redownload the virtual filesystem data when in a pthread or a Wasm Worker context.
    var isPthread = typeof ENVIRONMENT_IS_PTHREAD !== 'undefined' && ENVIRONMENT_IS_PTHREAD;
    var isWasmWorker = typeof ENVIRONMENT_IS_WASM_WORKER !== 'undefined' && ENVIRONMENT_IS_WASM_WORKER;
    if (isPthread || isWasmWorker) return;
    async function loadPackage(metadata) {

      var PACKAGE_PATH = '';
      if (typeof window === 'object') {
        PACKAGE_PATH = window['encodeURIComponent'](window.location.pathname.substring(0, window.location.pathname.lastIndexOf('/')) + '/');
      } else if (typeof process === 'undefined' && typeof location !== 'undefined') {
        // web worker
        PACKAGE_PATH = encodeURIComponent(location.pathname.substring(0, location.pathname.lastIndexOf('/')) + '/');
      }
      var PACKAGE_NAME = '/home/runner/work/Super-Spaceguy-Shooter/Super-Spaceguy-Shooter/build/web/sss.data';
      var REMOTE_PACKAGE_BASE = 'sss.data';
      var REMOTE_PACKAGE_NAME = Module['locateFile'] ? Module['locateFile'](REMOTE_PACKAGE_BASE, '') : REMOTE_PACKAGE_BASE;
      var REMOTE_PACKAGE_SIZE = metadata['remote_package_size'];

      async function fetchRemotePackage(packageName, packageSize) {
        
        if (!Module['dataFileDownloads']) Module['dataFileDownloads'] = {};
        try {
          var response = await fetch(packageName);
        } catch (e) {
          throw new Error(`Network Error: ${packageName}`, {e});
        }
        if (!response.ok) {
          throw new Error(`${response.status}: ${response.url}`);
        }

        const chunks = [];
        const headers = response.headers;
        const total = Number(headers.get('Content-Length') || packageSize);
        let loaded = 0;

        Module['setStatus'] && Module['setStatus']('Downloading data...');
        const reader = response.body.getReader();

        while (1) {
          var {done, value} = await reader.read();
          if (done) break;
          chunks.push(value);
          loaded += value.length;
          Module['dataFileDownloads'][packageName] = {loaded, total};

          let totalLoaded = 0;
          let totalSize = 0;

          for (const download of Object.values(Module['dataFileDownloads'])) {
            totalLoaded += download.loaded;
            totalSize += download.total;
          }

          Module['setStatus'] && Module['setStatus'](`Downloading data... (${totalLoaded}/${totalSize})`);
        }

        const packageData = new Uint8Array(chunks.map((c) => c.length).reduce((a, b) => a + b, 0));
        let offset = 0;
        for (const chunk of chunks) {
          packageData.set(chunk, offset);
          offset += chunk.length;
        }
        return packageData.buffer;
      }

      var fetchPromise;
      var fetched = Module['getPreloadedPackage'] && Module['getPreloadedPackage'](REMOTE_PACKAGE_NAME, REMOTE_PACKAGE_SIZE);

      if (!fetched) {
        // Note that we don't use await here because we want to execute the
        // the rest of this function immediately.
        fetchPromise = fetchRemotePackage(REMOTE_PACKAGE_NAME, REMOTE_PACKAGE_SIZE);
      }

    async function runWithFS(Module) {

      function assert(check, msg) {
        if (!check) throw new Error(msg);
      }
Module['FS_createPath']("/", "app", true, true);
Module['FS_createPath']("/app", "assets", true, true);
Module['FS_createPath']("/app/assets", "32px", true, true);
Module['FS_createPath']("/app/assets", "backdrops", true, true);
Module['FS_createPath']("/app/assets", "cantina", true, true);
Module['FS_createPath']("/app/assets/cantina", "bar", true, true);
Module['FS_createPath']("/app/assets/cantina", "oilspell", true, true);
Module['FS_createPath']("/app/assets", "config", true, true);
Module['FS_createPath']("/app/assets", "music", true, true);
Module['FS_createPath']("/app/assets", "narrators", true, true);
Module['FS_createPath']("/app/assets/narrators", "narrator", true, true);
Module['FS_createPath']("/app/assets/narrators", "pilot", true, true);

      async function processPackageData(arrayBuffer) {
        assert(arrayBuffer, 'Loading data file failed.');
        assert(arrayBuffer.constructor.name === ArrayBuffer.name, 'bad input to processPackageData ' + arrayBuffer.constructor.name);
        var byteArray = new Uint8Array(arrayBuffer);
        var curr;
        // Reuse the bytearray from the XHR as the source for file reads.
          for (var file of metadata['files']) {
            var name = file['filename'];
            var data = byteArray.subarray(file['start'], file['end']);
            // canOwn this data in the filesystem, it is a slice into the heap that will never change
        Module['FS_createDataFile'](name, null, data, true, true, true);
          }
          Module['removeRunDependency']('datafile_/home/runner/work/Super-Spaceguy-Shooter/Super-Spaceguy-Shooter/build/web/sss.data');
      }
      Module['addRunDependency']('datafile_/home/runner/work/Super-Spaceguy-Shooter/Super-Spaceguy-Shooter/build/web/sss.data');

      if (!Module['preloadResults']) Module['preloadResults'] = {};

      Module['preloadResults'][PACKAGE_NAME] = {fromCache: false};
      if (!fetched) {
        fetched = await fetchPromise;
      }
      await processPackageData(fetched);

    }
    // Detect whether the module JS file has already been loaded.
    if (Module['FS_createPath']) {
      runWithFS(Module);
    } else {
      if (!Module['preRun']) Module['preRun'] = [];
      Module['preRun'].push(runWithFS); // FS is not initialized yet, wait for it
    }

    }
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 104}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 104, "end": 2181}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2181, "end": 3738}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3738, "end": 5826}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5826, "end": 7712}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7712, "end": 9980}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 9980, "end": 11772}, {"filename": "/app/assets/32px/refuel.png", "start": 11772, "end": 14132}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14132, "end": 16966}, {"filename": "/app/assets/32px/shield_regen.png", "start": 16966, "end": 19633}, {"filename": "/app/assets/32px/shields.png", "start": 19633, "end": 22073}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22073, "end": 23799}, {"filename": "/app/assets/32px/thrusters.png", "start": 23799, "end": 25765}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25765, "end": 27348}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27348, "end": 29348}, {"filename": "/app/assets/backdrops.txt", "start": 29348, "end": 34917}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 34917, "end": 39402}, {"filename": "/app/assets/backdrops/tug.png", "start": 39402, "end": 39830}, {"filename": "/app/assets/cantina/bar/closeup.png", "start": 39830, "end": 155283}, {"filename": "/app/assets/cantina/bar/closeupeyes.png", "start": 155283, "end": 155710}, {"filename": "/app/assets/cantina/bar/closeupmouth1.png", "start": 155710, "end": 158173}, {"filename": "/app/assets/cantina/oilspell/closeup.png", "start": 158173, "end": 313865}, {"filename": "/app/assets/cantina/oilspell/closeuplogo.png", "start": 313865, "end": 322498}, {"filename": "/app/assets/cantina/oilspell/closeupmouth1.png", "start": 322498, "end": 323031}, {"filename": "/app/assets/cantina/oilspell/closeuppatrons.png", "start": 323031, "end": 329768}, {"filename": "/app/assets/cantina/oilspell/mouth.png", "start": 329768, "end": 329959}, {"filename": "/app/assets/cmudict-0.txt", "start": 329959, "end": 4046673}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 4046673, "end": 4056577}, {"filename": "/app/assets/config/abilities.ini", "start": 4056577, "end": 4057573}, {"filename": "/app/assets/config/bosses.ini", "start": 4057573, "end": 4067090}, {"filename": "/app/assets/config/camera.ini", "start": 4067090, "end": 4070870}, {"filename": "/app/assets/config/difficulty.ini", "start": 4070870, "end": 4074924}, {"filename": "/app/assets/config/economy.ini", "start": 4074924, "end": 4082173}, {"filename": "/app/assets/config/enemies.ini", "start": 4082173, "end": 4084582}, {"filename": "/app/assets/config/gigs.ini", "start": 4084582, "end": 4091574}, {"filename": "/app/assets/config/narrator.ini", "start": 4091574, "end": 4092980}, {"filename": "/app/assets/config/powerups.ini", "start": 4092980, "end": 4099284}, {"filename": "/app/assets/config/slingshot.ini", "start": 4099284, "end": 4126711}, {"filename": "/app/assets/config/speech.ini", "start": 4126711, "end": 4133429}, {"filename": "/app/assets/config/speech_formants.ini", "start": 4133429, "end": 4139128}, {"filename": "/app/assets/config/thruster.ini", "start": 4139128, "end": 4140593}, {"filename": "/app/assets/config/upgrades.ini", "start": 4140593, "end": 4142891}, {"filename": "/app/assets/config/venues.ini", "start": 4142891, "end": 4148837}, {"filename": "/app/assets/config/waves.ini", "start": 4148837, "end": 4155885}, {"filename": "/app/assets/ctut_game_studios.png", "start": 4155885, "end": 4235555}, {"filename": "/app/assets/custom_words.txt", "start": 4235555, "end": 4236745}, {"filename": "/app/assets/dock_bg.png", "start": 4236745, "end": 4364873}, {"filename": "/app/assets/explosions.txt", "start": 4364873, "end": 4368386}, {"filename": "/app/assets/gametext.txt", "start": 4368386, "end": 4382285}, {"filename": "/app/assets/gamevalues.ini", "start": 4382285, "end": 4383881}, {"filename": "/app/assets/grotuk.png", "start": 4383881, "end": 4442881}, {"filename": "/app/assets/just_juliaing.png", "start": 4442881, "end": 4480197}, {"filename": "/app/assets/models.e3d", "start": 4480197, "end": 4484225}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4484225, "end": 4491166}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4491166, "end": 4509680}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4509680, "end": 4537212}, {"filename": "/app/assets/music.mus", "start": 4537212, "end": 4569441}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4569441, "end": 4571281}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4571281, "end": 4572396}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4572396, "end": 4573634}, {"filename": "/app/assets/music/theme1.mus", "start": 4573634, "end": 4574816}, {"filename": "/app/assets/music/theme2.mus", "start": 4574816, "end": 4575985}, {"filename": "/app/assets/music/theme3.mus", "start": 4575985, "end": 4577199}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4577199, "end": 4577386}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4577386, "end": 4577602}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4577602, "end": 4578182}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4578182, "end": 4578344}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4578344, "end": 4578812}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4578812, "end": 4579093}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4579093, "end": 4579521}, {"filename": "/app/assets/planet-01-clean.png", "start": 4579521, "end": 5024665}, {"filename": "/app/assets/planet-02-clean.png", "start": 5024665, "end": 5472453}, {"filename": "/app/assets/planet-03-clean.png", "start": 5472453, "end": 5979129}, {"filename": "/app/assets/planet-04-clean.png", "start": 5979129, "end": 6580643}, {"filename": "/app/assets/planet-05-clean.png", "start": 6580643, "end": 7058696}, {"filename": "/app/assets/planet-06-clean.png", "start": 7058696, "end": 7480936}, {"filename": "/app/assets/sequence.txt", "start": 7480936, "end": 7486873}, {"filename": "/app/assets/speech_dict.txt", "start": 7486873, "end": 7502243}, {"filename": "/app/assets/sss-title-final.png", "start": 7502243, "end": 7530846}, {"filename": "/app/assets/tutorial.txt", "start": 7530846, "end": 7532800}], "remote_package_size": 7532800});

  })();
