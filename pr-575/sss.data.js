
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
Module['FS_createPath']("/app/assets", "config", true, true);
Module['FS_createPath']("/app/assets", "models", true, true);
Module['FS_createPath']("/app/assets/models", "asteroid_02", true, true);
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 104}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 104, "end": 2181}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2181, "end": 3738}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3738, "end": 5826}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5826, "end": 7712}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7712, "end": 9980}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 9980, "end": 11772}, {"filename": "/app/assets/32px/refuel.png", "start": 11772, "end": 14132}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14132, "end": 16966}, {"filename": "/app/assets/32px/shield_regen.png", "start": 16966, "end": 19633}, {"filename": "/app/assets/32px/shields.png", "start": 19633, "end": 22073}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22073, "end": 23799}, {"filename": "/app/assets/32px/thrusters.png", "start": 23799, "end": 25765}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25765, "end": 27348}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27348, "end": 29348}, {"filename": "/app/assets/backdrops.txt", "start": 29348, "end": 34916}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 34916, "end": 39401}, {"filename": "/app/assets/backdrops/tug.png", "start": 39401, "end": 39829}, {"filename": "/app/assets/cmudict-0.txt", "start": 39829, "end": 3756543}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 3756543, "end": 3766447}, {"filename": "/app/assets/config/abilities.ini", "start": 3766447, "end": 3767443}, {"filename": "/app/assets/config/bosses.ini", "start": 3767443, "end": 3769657}, {"filename": "/app/assets/config/camera.ini", "start": 3769657, "end": 3773437}, {"filename": "/app/assets/config/difficulty.ini", "start": 3773437, "end": 3777614}, {"filename": "/app/assets/config/economy.ini", "start": 3777614, "end": 3785452}, {"filename": "/app/assets/config/enemies.ini", "start": 3785452, "end": 3787861}, {"filename": "/app/assets/config/narrator.ini", "start": 3787861, "end": 3789267}, {"filename": "/app/assets/config/powerups.ini", "start": 3789267, "end": 3795571}, {"filename": "/app/assets/config/slingshot.ini", "start": 3795571, "end": 3822998}, {"filename": "/app/assets/config/speech.ini", "start": 3822998, "end": 3829716}, {"filename": "/app/assets/config/speech_formants.ini", "start": 3829716, "end": 3835415}, {"filename": "/app/assets/config/thruster.ini", "start": 3835415, "end": 3836880}, {"filename": "/app/assets/config/upgrades.ini", "start": 3836880, "end": 3839178}, {"filename": "/app/assets/config/waves.ini", "start": 3839178, "end": 3844960}, {"filename": "/app/assets/ctut_game_studios.png", "start": 3844960, "end": 3924630}, {"filename": "/app/assets/custom_words.txt", "start": 3924630, "end": 3925788}, {"filename": "/app/assets/dock_bg.png", "start": 3925788, "end": 4053916}, {"filename": "/app/assets/explosions.txt", "start": 4053916, "end": 4057429}, {"filename": "/app/assets/gametext.txt", "start": 4057429, "end": 4069326}, {"filename": "/app/assets/gamevalues.ini", "start": 4069326, "end": 4070730}, {"filename": "/app/assets/grotuk.png", "start": 4070730, "end": 4129730}, {"filename": "/app/assets/just_juliaing.png", "start": 4129730, "end": 4167046}, {"filename": "/app/assets/models.e3d", "start": 4167046, "end": 4177367}, {"filename": "/app/assets/models/asteroid_02/materials.mtl", "start": 4177367, "end": 4177401}, {"filename": "/app/assets/models/asteroid_02/model.obj", "start": 4177401, "end": 4206409}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4206409, "end": 4213350}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4213350, "end": 4231864}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4231864, "end": 4259396}, {"filename": "/app/assets/music.mus", "start": 4259396, "end": 4286244}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4286244, "end": 4288084}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4288084, "end": 4289199}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4289199, "end": 4290437}, {"filename": "/app/assets/music/theme1.mus", "start": 4290437, "end": 4291619}, {"filename": "/app/assets/music/theme2.mus", "start": 4291619, "end": 4292788}, {"filename": "/app/assets/music/theme3.mus", "start": 4292788, "end": 4294002}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4294002, "end": 4294189}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4294189, "end": 4294405}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4294405, "end": 4294985}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4294985, "end": 4295147}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4295147, "end": 4295615}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4295615, "end": 4295896}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4295896, "end": 4296324}, {"filename": "/app/assets/planet-01-clean.png", "start": 4296324, "end": 4741468}, {"filename": "/app/assets/planet-02-clean.png", "start": 4741468, "end": 5189256}, {"filename": "/app/assets/planet-03-clean.png", "start": 5189256, "end": 5695932}, {"filename": "/app/assets/planet-04-clean.png", "start": 5695932, "end": 6297446}, {"filename": "/app/assets/planet-05-clean.png", "start": 6297446, "end": 6775499}, {"filename": "/app/assets/planet-06-clean.png", "start": 6775499, "end": 7197739}, {"filename": "/app/assets/sequence.txt", "start": 7197739, "end": 7203675}, {"filename": "/app/assets/speech_dict.txt", "start": 7203675, "end": 7217686}, {"filename": "/app/assets/sss-title-final.png", "start": 7217686, "end": 7250793}, {"filename": "/app/assets/tutorial.txt", "start": 7250793, "end": 7252747}], "remote_package_size": 7252747});

  })();
