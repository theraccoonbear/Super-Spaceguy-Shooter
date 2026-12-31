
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 104}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 104, "end": 2181}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2181, "end": 3738}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3738, "end": 5826}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5826, "end": 7712}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7712, "end": 9980}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 9980, "end": 11772}, {"filename": "/app/assets/32px/refuel.png", "start": 11772, "end": 14132}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14132, "end": 16966}, {"filename": "/app/assets/32px/shield_regen.png", "start": 16966, "end": 19633}, {"filename": "/app/assets/32px/shields.png", "start": 19633, "end": 22073}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22073, "end": 23799}, {"filename": "/app/assets/32px/thrusters.png", "start": 23799, "end": 25765}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25765, "end": 27348}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27348, "end": 29348}, {"filename": "/app/assets/backdrops.txt", "start": 29348, "end": 34917}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 34917, "end": 39402}, {"filename": "/app/assets/backdrops/tug.png", "start": 39402, "end": 39830}, {"filename": "/app/assets/cantina/oilspell/closeup.png", "start": 39830, "end": 195522}, {"filename": "/app/assets/cantina/oilspell/closeuplogo.png", "start": 195522, "end": 204155}, {"filename": "/app/assets/cantina/oilspell/closeupmouth1.png", "start": 204155, "end": 204688}, {"filename": "/app/assets/cantina/oilspell/closeuppatrons.png", "start": 204688, "end": 211425}, {"filename": "/app/assets/cantina/oilspell/mouth.png", "start": 211425, "end": 211616}, {"filename": "/app/assets/cmudict-0.txt", "start": 211616, "end": 3928330}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 3928330, "end": 3938234}, {"filename": "/app/assets/config/abilities.ini", "start": 3938234, "end": 3939230}, {"filename": "/app/assets/config/bosses.ini", "start": 3939230, "end": 3948747}, {"filename": "/app/assets/config/camera.ini", "start": 3948747, "end": 3952527}, {"filename": "/app/assets/config/difficulty.ini", "start": 3952527, "end": 3956581}, {"filename": "/app/assets/config/economy.ini", "start": 3956581, "end": 3963830}, {"filename": "/app/assets/config/enemies.ini", "start": 3963830, "end": 3966239}, {"filename": "/app/assets/config/gigs.ini", "start": 3966239, "end": 3973885}, {"filename": "/app/assets/config/narrator.ini", "start": 3973885, "end": 3975291}, {"filename": "/app/assets/config/powerups.ini", "start": 3975291, "end": 3981595}, {"filename": "/app/assets/config/slingshot.ini", "start": 3981595, "end": 4009022}, {"filename": "/app/assets/config/speech.ini", "start": 4009022, "end": 4015740}, {"filename": "/app/assets/config/speech_formants.ini", "start": 4015740, "end": 4021439}, {"filename": "/app/assets/config/thruster.ini", "start": 4021439, "end": 4022904}, {"filename": "/app/assets/config/upgrades.ini", "start": 4022904, "end": 4025202}, {"filename": "/app/assets/config/venues.ini", "start": 4025202, "end": 4029931}, {"filename": "/app/assets/config/waves.ini", "start": 4029931, "end": 4036979}, {"filename": "/app/assets/ctut_game_studios.png", "start": 4036979, "end": 4116649}, {"filename": "/app/assets/custom_words.txt", "start": 4116649, "end": 4117839}, {"filename": "/app/assets/dock_bg.png", "start": 4117839, "end": 4245967}, {"filename": "/app/assets/explosions.txt", "start": 4245967, "end": 4249480}, {"filename": "/app/assets/gametext.txt", "start": 4249480, "end": 4263099}, {"filename": "/app/assets/gamevalues.ini", "start": 4263099, "end": 4264747}, {"filename": "/app/assets/grotuk.png", "start": 4264747, "end": 4323747}, {"filename": "/app/assets/just_juliaing.png", "start": 4323747, "end": 4361063}, {"filename": "/app/assets/models.e3d", "start": 4361063, "end": 4365091}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4365091, "end": 4372032}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4372032, "end": 4390546}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4390546, "end": 4418078}, {"filename": "/app/assets/music.mus", "start": 4418078, "end": 4450307}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4450307, "end": 4452147}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4452147, "end": 4453262}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4453262, "end": 4454500}, {"filename": "/app/assets/music/theme1.mus", "start": 4454500, "end": 4455682}, {"filename": "/app/assets/music/theme2.mus", "start": 4455682, "end": 4456851}, {"filename": "/app/assets/music/theme3.mus", "start": 4456851, "end": 4458065}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4458065, "end": 4458252}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4458252, "end": 4458468}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4458468, "end": 4459048}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4459048, "end": 4459210}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4459210, "end": 4459678}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4459678, "end": 4459959}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4459959, "end": 4460387}, {"filename": "/app/assets/planet-01-clean.png", "start": 4460387, "end": 4905531}, {"filename": "/app/assets/planet-02-clean.png", "start": 4905531, "end": 5353319}, {"filename": "/app/assets/planet-03-clean.png", "start": 5353319, "end": 5859995}, {"filename": "/app/assets/planet-04-clean.png", "start": 5859995, "end": 6461509}, {"filename": "/app/assets/planet-05-clean.png", "start": 6461509, "end": 6939562}, {"filename": "/app/assets/planet-06-clean.png", "start": 6939562, "end": 7361802}, {"filename": "/app/assets/sequence.txt", "start": 7361802, "end": 7367739}, {"filename": "/app/assets/speech_dict.txt", "start": 7367739, "end": 7382902}, {"filename": "/app/assets/sss-title-final.png", "start": 7382902, "end": 7411505}, {"filename": "/app/assets/tutorial.txt", "start": 7411505, "end": 7413459}], "remote_package_size": 7413459});

  })();
