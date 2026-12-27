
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 104}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 104, "end": 2181}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2181, "end": 3738}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3738, "end": 5826}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5826, "end": 7712}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7712, "end": 9980}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 9980, "end": 11772}, {"filename": "/app/assets/32px/refuel.png", "start": 11772, "end": 14132}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14132, "end": 16966}, {"filename": "/app/assets/32px/shield_regen.png", "start": 16966, "end": 19633}, {"filename": "/app/assets/32px/shields.png", "start": 19633, "end": 22073}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22073, "end": 23799}, {"filename": "/app/assets/32px/thrusters.png", "start": 23799, "end": 25765}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25765, "end": 27348}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27348, "end": 29348}, {"filename": "/app/assets/backdrops.txt", "start": 29348, "end": 34917}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 34917, "end": 39402}, {"filename": "/app/assets/backdrops/tug.png", "start": 39402, "end": 39830}, {"filename": "/app/assets/cmudict-0.txt", "start": 39830, "end": 3756544}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 3756544, "end": 3766448}, {"filename": "/app/assets/config/abilities.ini", "start": 3766448, "end": 3767444}, {"filename": "/app/assets/config/bosses.ini", "start": 3767444, "end": 3769658}, {"filename": "/app/assets/config/camera.ini", "start": 3769658, "end": 3773438}, {"filename": "/app/assets/config/difficulty.ini", "start": 3773438, "end": 3777615}, {"filename": "/app/assets/config/economy.ini", "start": 3777615, "end": 3785453}, {"filename": "/app/assets/config/enemies.ini", "start": 3785453, "end": 3787862}, {"filename": "/app/assets/config/narrator.ini", "start": 3787862, "end": 3789268}, {"filename": "/app/assets/config/powerups.ini", "start": 3789268, "end": 3795572}, {"filename": "/app/assets/config/slingshot.ini", "start": 3795572, "end": 3822999}, {"filename": "/app/assets/config/speech.ini", "start": 3822999, "end": 3829717}, {"filename": "/app/assets/config/speech_formants.ini", "start": 3829717, "end": 3835416}, {"filename": "/app/assets/config/thruster.ini", "start": 3835416, "end": 3836881}, {"filename": "/app/assets/config/upgrades.ini", "start": 3836881, "end": 3839179}, {"filename": "/app/assets/config/waves.ini", "start": 3839179, "end": 3846227}, {"filename": "/app/assets/ctut_game_studios.png", "start": 3846227, "end": 3925897}, {"filename": "/app/assets/custom_words.txt", "start": 3925897, "end": 3927055}, {"filename": "/app/assets/dock_bg.png", "start": 3927055, "end": 4055183}, {"filename": "/app/assets/explosions.txt", "start": 4055183, "end": 4058696}, {"filename": "/app/assets/gametext.txt", "start": 4058696, "end": 4070593}, {"filename": "/app/assets/gamevalues.ini", "start": 4070593, "end": 4071997}, {"filename": "/app/assets/grotuk.png", "start": 4071997, "end": 4130997}, {"filename": "/app/assets/just_juliaing.png", "start": 4130997, "end": 4168313}, {"filename": "/app/assets/models.e3d", "start": 4168313, "end": 4178634}, {"filename": "/app/assets/models/asteroid_02/materials.mtl", "start": 4178634, "end": 4178668}, {"filename": "/app/assets/models/asteroid_02/model.obj", "start": 4178668, "end": 4207676}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4207676, "end": 4214617}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4214617, "end": 4233131}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4233131, "end": 4260663}, {"filename": "/app/assets/music.mus", "start": 4260663, "end": 4287511}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4287511, "end": 4289351}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4289351, "end": 4290466}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4290466, "end": 4291704}, {"filename": "/app/assets/music/theme1.mus", "start": 4291704, "end": 4292886}, {"filename": "/app/assets/music/theme2.mus", "start": 4292886, "end": 4294055}, {"filename": "/app/assets/music/theme3.mus", "start": 4294055, "end": 4295269}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4295269, "end": 4295456}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4295456, "end": 4295672}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4295672, "end": 4296252}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4296252, "end": 4296414}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4296414, "end": 4296882}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4296882, "end": 4297163}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4297163, "end": 4297591}, {"filename": "/app/assets/planet-01-clean.png", "start": 4297591, "end": 4742735}, {"filename": "/app/assets/planet-02-clean.png", "start": 4742735, "end": 5190523}, {"filename": "/app/assets/planet-03-clean.png", "start": 5190523, "end": 5697199}, {"filename": "/app/assets/planet-04-clean.png", "start": 5697199, "end": 6298713}, {"filename": "/app/assets/planet-05-clean.png", "start": 6298713, "end": 6776766}, {"filename": "/app/assets/planet-06-clean.png", "start": 6776766, "end": 7199006}, {"filename": "/app/assets/sequence.txt", "start": 7199006, "end": 7204942}, {"filename": "/app/assets/speech_dict.txt", "start": 7204942, "end": 7218953}, {"filename": "/app/assets/sss-title-final.png", "start": 7218953, "end": 7247556}, {"filename": "/app/assets/tutorial.txt", "start": 7247556, "end": 7249510}], "remote_package_size": 7249510});

  })();
