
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 104}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 104, "end": 2181}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2181, "end": 3738}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3738, "end": 5826}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5826, "end": 7712}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7712, "end": 9980}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 9980, "end": 11772}, {"filename": "/app/assets/32px/refuel.png", "start": 11772, "end": 14132}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14132, "end": 16966}, {"filename": "/app/assets/32px/shield_regen.png", "start": 16966, "end": 19633}, {"filename": "/app/assets/32px/shields.png", "start": 19633, "end": 22073}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22073, "end": 23799}, {"filename": "/app/assets/32px/thrusters.png", "start": 23799, "end": 25765}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25765, "end": 27348}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27348, "end": 29348}, {"filename": "/app/assets/backdrops.txt", "start": 29348, "end": 34917}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 34917, "end": 39402}, {"filename": "/app/assets/backdrops/tug.png", "start": 39402, "end": 39830}, {"filename": "/app/assets/cantina/oilspell/mouth.png", "start": 39830, "end": 40021}, {"filename": "/app/assets/cmudict-0.txt", "start": 40021, "end": 3756735}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 3756735, "end": 3766639}, {"filename": "/app/assets/config/abilities.ini", "start": 3766639, "end": 3767635}, {"filename": "/app/assets/config/bosses.ini", "start": 3767635, "end": 3769849}, {"filename": "/app/assets/config/camera.ini", "start": 3769849, "end": 3773629}, {"filename": "/app/assets/config/difficulty.ini", "start": 3773629, "end": 3777683}, {"filename": "/app/assets/config/economy.ini", "start": 3777683, "end": 3784932}, {"filename": "/app/assets/config/enemies.ini", "start": 3784932, "end": 3787341}, {"filename": "/app/assets/config/gigs.ini", "start": 3787341, "end": 3791143}, {"filename": "/app/assets/config/narrator.ini", "start": 3791143, "end": 3792549}, {"filename": "/app/assets/config/powerups.ini", "start": 3792549, "end": 3798853}, {"filename": "/app/assets/config/slingshot.ini", "start": 3798853, "end": 3826280}, {"filename": "/app/assets/config/speech.ini", "start": 3826280, "end": 3832998}, {"filename": "/app/assets/config/speech_formants.ini", "start": 3832998, "end": 3838697}, {"filename": "/app/assets/config/thruster.ini", "start": 3838697, "end": 3840162}, {"filename": "/app/assets/config/upgrades.ini", "start": 3840162, "end": 3842460}, {"filename": "/app/assets/config/venues.ini", "start": 3842460, "end": 3845744}, {"filename": "/app/assets/config/waves.ini", "start": 3845744, "end": 3852792}, {"filename": "/app/assets/ctut_game_studios.png", "start": 3852792, "end": 3932462}, {"filename": "/app/assets/custom_words.txt", "start": 3932462, "end": 3933620}, {"filename": "/app/assets/dock_bg.png", "start": 3933620, "end": 4061748}, {"filename": "/app/assets/explosions.txt", "start": 4061748, "end": 4065261}, {"filename": "/app/assets/gametext.txt", "start": 4065261, "end": 4078071}, {"filename": "/app/assets/gamevalues.ini", "start": 4078071, "end": 4079593}, {"filename": "/app/assets/grotuk.png", "start": 4079593, "end": 4138593}, {"filename": "/app/assets/just_juliaing.png", "start": 4138593, "end": 4175909}, {"filename": "/app/assets/models.e3d", "start": 4175909, "end": 4179937}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4179937, "end": 4186878}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4186878, "end": 4205392}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4205392, "end": 4232924}, {"filename": "/app/assets/music.mus", "start": 4232924, "end": 4265153}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4265153, "end": 4266993}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4266993, "end": 4268108}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4268108, "end": 4269346}, {"filename": "/app/assets/music/theme1.mus", "start": 4269346, "end": 4270528}, {"filename": "/app/assets/music/theme2.mus", "start": 4270528, "end": 4271697}, {"filename": "/app/assets/music/theme3.mus", "start": 4271697, "end": 4272911}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4272911, "end": 4273098}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4273098, "end": 4273314}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4273314, "end": 4273894}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4273894, "end": 4274056}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4274056, "end": 4274524}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4274524, "end": 4274805}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4274805, "end": 4275233}, {"filename": "/app/assets/planet-01-clean.png", "start": 4275233, "end": 4720377}, {"filename": "/app/assets/planet-02-clean.png", "start": 4720377, "end": 5168165}, {"filename": "/app/assets/planet-03-clean.png", "start": 5168165, "end": 5674841}, {"filename": "/app/assets/planet-04-clean.png", "start": 5674841, "end": 6276355}, {"filename": "/app/assets/planet-05-clean.png", "start": 6276355, "end": 6754408}, {"filename": "/app/assets/planet-06-clean.png", "start": 6754408, "end": 7176648}, {"filename": "/app/assets/sequence.txt", "start": 7176648, "end": 7182584}, {"filename": "/app/assets/speech_dict.txt", "start": 7182584, "end": 7197264}, {"filename": "/app/assets/sss-title-final.png", "start": 7197264, "end": 7225867}, {"filename": "/app/assets/tutorial.txt", "start": 7225867, "end": 7227821}], "remote_package_size": 7227821});

  })();
