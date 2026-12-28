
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 104}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 104, "end": 2181}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2181, "end": 3738}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3738, "end": 5826}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5826, "end": 7712}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7712, "end": 9980}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 9980, "end": 11772}, {"filename": "/app/assets/32px/refuel.png", "start": 11772, "end": 14132}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14132, "end": 16966}, {"filename": "/app/assets/32px/shield_regen.png", "start": 16966, "end": 19633}, {"filename": "/app/assets/32px/shields.png", "start": 19633, "end": 22073}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22073, "end": 23799}, {"filename": "/app/assets/32px/thrusters.png", "start": 23799, "end": 25765}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25765, "end": 27348}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27348, "end": 29348}, {"filename": "/app/assets/backdrops.txt", "start": 29348, "end": 34917}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 34917, "end": 39402}, {"filename": "/app/assets/backdrops/tug.png", "start": 39402, "end": 39830}, {"filename": "/app/assets/cantina/oilspell/mouth.png", "start": 39830, "end": 40021}, {"filename": "/app/assets/cmudict-0.txt", "start": 40021, "end": 3756735}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 3756735, "end": 3766639}, {"filename": "/app/assets/config/abilities.ini", "start": 3766639, "end": 3767635}, {"filename": "/app/assets/config/bosses.ini", "start": 3767635, "end": 3769849}, {"filename": "/app/assets/config/camera.ini", "start": 3769849, "end": 3773629}, {"filename": "/app/assets/config/difficulty.ini", "start": 3773629, "end": 3777806}, {"filename": "/app/assets/config/economy.ini", "start": 3777806, "end": 3788084}, {"filename": "/app/assets/config/enemies.ini", "start": 3788084, "end": 3790493}, {"filename": "/app/assets/config/gigs.ini", "start": 3790493, "end": 3794051}, {"filename": "/app/assets/config/narrator.ini", "start": 3794051, "end": 3795457}, {"filename": "/app/assets/config/powerups.ini", "start": 3795457, "end": 3801761}, {"filename": "/app/assets/config/slingshot.ini", "start": 3801761, "end": 3829188}, {"filename": "/app/assets/config/speech.ini", "start": 3829188, "end": 3835906}, {"filename": "/app/assets/config/speech_formants.ini", "start": 3835906, "end": 3841605}, {"filename": "/app/assets/config/thruster.ini", "start": 3841605, "end": 3843070}, {"filename": "/app/assets/config/upgrades.ini", "start": 3843070, "end": 3845368}, {"filename": "/app/assets/config/venues.ini", "start": 3845368, "end": 3848652}, {"filename": "/app/assets/config/waves.ini", "start": 3848652, "end": 3855700}, {"filename": "/app/assets/ctut_game_studios.png", "start": 3855700, "end": 3935370}, {"filename": "/app/assets/custom_words.txt", "start": 3935370, "end": 3936528}, {"filename": "/app/assets/dock_bg.png", "start": 3936528, "end": 4064656}, {"filename": "/app/assets/explosions.txt", "start": 4064656, "end": 4068169}, {"filename": "/app/assets/gametext.txt", "start": 4068169, "end": 4080979}, {"filename": "/app/assets/gamevalues.ini", "start": 4080979, "end": 4082501}, {"filename": "/app/assets/grotuk.png", "start": 4082501, "end": 4141501}, {"filename": "/app/assets/just_juliaing.png", "start": 4141501, "end": 4178817}, {"filename": "/app/assets/models.e3d", "start": 4178817, "end": 4182845}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4182845, "end": 4189786}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4189786, "end": 4208300}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4208300, "end": 4235832}, {"filename": "/app/assets/music.mus", "start": 4235832, "end": 4268061}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4268061, "end": 4269901}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4269901, "end": 4271016}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4271016, "end": 4272254}, {"filename": "/app/assets/music/theme1.mus", "start": 4272254, "end": 4273436}, {"filename": "/app/assets/music/theme2.mus", "start": 4273436, "end": 4274605}, {"filename": "/app/assets/music/theme3.mus", "start": 4274605, "end": 4275819}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4275819, "end": 4276006}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4276006, "end": 4276222}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4276222, "end": 4276802}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4276802, "end": 4276964}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4276964, "end": 4277432}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4277432, "end": 4277713}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4277713, "end": 4278141}, {"filename": "/app/assets/planet-01-clean.png", "start": 4278141, "end": 4723285}, {"filename": "/app/assets/planet-02-clean.png", "start": 4723285, "end": 5171073}, {"filename": "/app/assets/planet-03-clean.png", "start": 5171073, "end": 5677749}, {"filename": "/app/assets/planet-04-clean.png", "start": 5677749, "end": 6279263}, {"filename": "/app/assets/planet-05-clean.png", "start": 6279263, "end": 6757316}, {"filename": "/app/assets/planet-06-clean.png", "start": 6757316, "end": 7179556}, {"filename": "/app/assets/sequence.txt", "start": 7179556, "end": 7185492}, {"filename": "/app/assets/speech_dict.txt", "start": 7185492, "end": 7200172}, {"filename": "/app/assets/sss-title-final.png", "start": 7200172, "end": 7228775}, {"filename": "/app/assets/tutorial.txt", "start": 7228775, "end": 7230729}], "remote_package_size": 7230729});

  })();
