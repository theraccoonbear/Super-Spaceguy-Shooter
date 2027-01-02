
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 104}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 104, "end": 2181}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2181, "end": 3738}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3738, "end": 5826}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5826, "end": 7712}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7712, "end": 9980}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 9980, "end": 11772}, {"filename": "/app/assets/32px/refuel.png", "start": 11772, "end": 14132}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14132, "end": 16966}, {"filename": "/app/assets/32px/shield_regen.png", "start": 16966, "end": 19633}, {"filename": "/app/assets/32px/shields.png", "start": 19633, "end": 22073}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22073, "end": 23799}, {"filename": "/app/assets/32px/thrusters.png", "start": 23799, "end": 25765}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25765, "end": 27348}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27348, "end": 29348}, {"filename": "/app/assets/backdrops.txt", "start": 29348, "end": 34917}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 34917, "end": 39402}, {"filename": "/app/assets/backdrops/tug.png", "start": 39402, "end": 39830}, {"filename": "/app/assets/cantina/oilspell/closeup.png", "start": 39830, "end": 195522}, {"filename": "/app/assets/cantina/oilspell/closeuplogo.png", "start": 195522, "end": 204155}, {"filename": "/app/assets/cantina/oilspell/closeupmouth1.png", "start": 204155, "end": 204688}, {"filename": "/app/assets/cantina/oilspell/closeuppatrons.png", "start": 204688, "end": 211425}, {"filename": "/app/assets/cantina/oilspell/mouth.png", "start": 211425, "end": 211616}, {"filename": "/app/assets/cmudict-0.txt", "start": 211616, "end": 3928330}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 3928330, "end": 3938234}, {"filename": "/app/assets/config/abilities.ini", "start": 3938234, "end": 3939230}, {"filename": "/app/assets/config/bosses.ini", "start": 3939230, "end": 3948747}, {"filename": "/app/assets/config/camera.ini", "start": 3948747, "end": 3952527}, {"filename": "/app/assets/config/difficulty.ini", "start": 3952527, "end": 3956581}, {"filename": "/app/assets/config/economy.ini", "start": 3956581, "end": 3963830}, {"filename": "/app/assets/config/enemies.ini", "start": 3963830, "end": 3966239}, {"filename": "/app/assets/config/gigs.ini", "start": 3966239, "end": 3973982}, {"filename": "/app/assets/config/narrator.ini", "start": 3973982, "end": 3975388}, {"filename": "/app/assets/config/powerups.ini", "start": 3975388, "end": 3981692}, {"filename": "/app/assets/config/slingshot.ini", "start": 3981692, "end": 4009119}, {"filename": "/app/assets/config/speech.ini", "start": 4009119, "end": 4016403}, {"filename": "/app/assets/config/speech_formants.ini", "start": 4016403, "end": 4022102}, {"filename": "/app/assets/config/thruster.ini", "start": 4022102, "end": 4023567}, {"filename": "/app/assets/config/upgrades.ini", "start": 4023567, "end": 4025865}, {"filename": "/app/assets/config/venues.ini", "start": 4025865, "end": 4030594}, {"filename": "/app/assets/config/waves.ini", "start": 4030594, "end": 4037642}, {"filename": "/app/assets/ctut_game_studios.png", "start": 4037642, "end": 4117312}, {"filename": "/app/assets/custom_words.txt", "start": 4117312, "end": 4118502}, {"filename": "/app/assets/dock_bg.png", "start": 4118502, "end": 4246630}, {"filename": "/app/assets/explosions.txt", "start": 4246630, "end": 4250143}, {"filename": "/app/assets/gametext.txt", "start": 4250143, "end": 4263762}, {"filename": "/app/assets/gamevalues.ini", "start": 4263762, "end": 4265410}, {"filename": "/app/assets/grotuk.png", "start": 4265410, "end": 4324410}, {"filename": "/app/assets/just_juliaing.png", "start": 4324410, "end": 4361726}, {"filename": "/app/assets/models.e3d", "start": 4361726, "end": 4365754}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4365754, "end": 4372695}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4372695, "end": 4391209}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4391209, "end": 4418741}, {"filename": "/app/assets/music.mus", "start": 4418741, "end": 4450970}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4450970, "end": 4452810}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4452810, "end": 4453925}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4453925, "end": 4455163}, {"filename": "/app/assets/music/theme1.mus", "start": 4455163, "end": 4456345}, {"filename": "/app/assets/music/theme2.mus", "start": 4456345, "end": 4457514}, {"filename": "/app/assets/music/theme3.mus", "start": 4457514, "end": 4458728}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4458728, "end": 4458915}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4458915, "end": 4459131}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4459131, "end": 4459711}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4459711, "end": 4459873}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4459873, "end": 4460341}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4460341, "end": 4460622}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4460622, "end": 4461050}, {"filename": "/app/assets/payslip_deductions.txt", "start": 4461050, "end": 4463484}, {"filename": "/app/assets/payslip_smallprint.txt", "start": 4463484, "end": 4464244}, {"filename": "/app/assets/planet-01-clean.png", "start": 4464244, "end": 4909388}, {"filename": "/app/assets/planet-02-clean.png", "start": 4909388, "end": 5357176}, {"filename": "/app/assets/planet-03-clean.png", "start": 5357176, "end": 5863852}, {"filename": "/app/assets/planet-04-clean.png", "start": 5863852, "end": 6465366}, {"filename": "/app/assets/planet-05-clean.png", "start": 6465366, "end": 6943419}, {"filename": "/app/assets/planet-06-clean.png", "start": 6943419, "end": 7365659}, {"filename": "/app/assets/sequence.txt", "start": 7365659, "end": 7371596}, {"filename": "/app/assets/speech_dict.txt", "start": 7371596, "end": 7386759}, {"filename": "/app/assets/sss-title-final.png", "start": 7386759, "end": 7415362}, {"filename": "/app/assets/tutorial.txt", "start": 7415362, "end": 7417316}], "remote_package_size": 7417316});

  })();
