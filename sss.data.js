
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 216}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 216, "end": 2293}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2293, "end": 3850}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3850, "end": 5938}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5938, "end": 7824}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7824, "end": 10092}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 10092, "end": 11884}, {"filename": "/app/assets/32px/refuel.png", "start": 11884, "end": 14244}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14244, "end": 17078}, {"filename": "/app/assets/32px/shield_regen.png", "start": 17078, "end": 19745}, {"filename": "/app/assets/32px/shields.png", "start": 19745, "end": 22185}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22185, "end": 23911}, {"filename": "/app/assets/32px/thrusters.png", "start": 23911, "end": 25877}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25877, "end": 27460}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27460, "end": 29460}, {"filename": "/app/assets/backdrops.txt", "start": 29460, "end": 35029}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 35029, "end": 39514}, {"filename": "/app/assets/backdrops/tug.png", "start": 39514, "end": 39942}, {"filename": "/app/assets/cantina/bar/closeup.png", "start": 39942, "end": 155395}, {"filename": "/app/assets/cantina/bar/closeupeyes.png", "start": 155395, "end": 155822}, {"filename": "/app/assets/cantina/bar/closeupmouth1.png", "start": 155822, "end": 158285}, {"filename": "/app/assets/cantina/bar/kitchen.png", "start": 158285, "end": 215252}, {"filename": "/app/assets/cantina/bar/kitchencook.png", "start": 215252, "end": 228435}, {"filename": "/app/assets/cantina/bar/kitcheneyes.png", "start": 228435, "end": 229823}, {"filename": "/app/assets/cantina/bar/kitchenmouth.png", "start": 229823, "end": 233133}, {"filename": "/app/assets/cantina/oilspell/closeup.png", "start": 233133, "end": 388825}, {"filename": "/app/assets/cantina/oilspell/closeuplogo.png", "start": 388825, "end": 397458}, {"filename": "/app/assets/cantina/oilspell/closeupmouth1.png", "start": 397458, "end": 397991}, {"filename": "/app/assets/cantina/oilspell/closeuppatrons.png", "start": 397991, "end": 404728}, {"filename": "/app/assets/cantina/oilspell/mouth.png", "start": 404728, "end": 404919}, {"filename": "/app/assets/cmudict-0.txt", "start": 404919, "end": 4121633}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 4121633, "end": 4131537}, {"filename": "/app/assets/config/abilities.ini", "start": 4131537, "end": 4132533}, {"filename": "/app/assets/config/bosses.ini", "start": 4132533, "end": 4142050}, {"filename": "/app/assets/config/camera.ini", "start": 4142050, "end": 4145830}, {"filename": "/app/assets/config/difficulty.ini", "start": 4145830, "end": 4149884}, {"filename": "/app/assets/config/economy.ini", "start": 4149884, "end": 4157133}, {"filename": "/app/assets/config/enemies.ini", "start": 4157133, "end": 4159542}, {"filename": "/app/assets/config/gigs.ini", "start": 4159542, "end": 4166990}, {"filename": "/app/assets/config/narrator.ini", "start": 4166990, "end": 4168396}, {"filename": "/app/assets/config/powerups.ini", "start": 4168396, "end": 4174700}, {"filename": "/app/assets/config/slingshot.ini", "start": 4174700, "end": 4202127}, {"filename": "/app/assets/config/speech.ini", "start": 4202127, "end": 4209411}, {"filename": "/app/assets/config/speech_formants.ini", "start": 4209411, "end": 4215110}, {"filename": "/app/assets/config/thruster.ini", "start": 4215110, "end": 4216575}, {"filename": "/app/assets/config/upgrades.ini", "start": 4216575, "end": 4218873}, {"filename": "/app/assets/config/venues.ini", "start": 4218873, "end": 4225289}, {"filename": "/app/assets/config/waves.ini", "start": 4225289, "end": 4232337}, {"filename": "/app/assets/ctut_game_studios.png", "start": 4232337, "end": 4312007}, {"filename": "/app/assets/custom_words.txt", "start": 4312007, "end": 4313197}, {"filename": "/app/assets/dock_bg.png", "start": 4313197, "end": 4441325}, {"filename": "/app/assets/explosions.txt", "start": 4441325, "end": 4444838}, {"filename": "/app/assets/gametext.txt", "start": 4444838, "end": 4460670}, {"filename": "/app/assets/gamevalues.ini", "start": 4460670, "end": 4462266}, {"filename": "/app/assets/grotuk.png", "start": 4462266, "end": 4521266}, {"filename": "/app/assets/just_juliaing.png", "start": 4521266, "end": 4558582}, {"filename": "/app/assets/models.e3d", "start": 4558582, "end": 4562610}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4562610, "end": 4569551}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4569551, "end": 4588065}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4588065, "end": 4615597}, {"filename": "/app/assets/music.mus", "start": 4615597, "end": 4647826}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4647826, "end": 4649666}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4649666, "end": 4650781}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4650781, "end": 4652019}, {"filename": "/app/assets/music/theme1.mus", "start": 4652019, "end": 4653201}, {"filename": "/app/assets/music/theme2.mus", "start": 4653201, "end": 4654370}, {"filename": "/app/assets/music/theme3.mus", "start": 4654370, "end": 4655584}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4655584, "end": 4655771}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4655771, "end": 4655987}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4655987, "end": 4656567}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4656567, "end": 4656729}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4656729, "end": 4657197}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4657197, "end": 4657478}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4657478, "end": 4657906}, {"filename": "/app/assets/payslip_deductions.txt", "start": 4657906, "end": 4660340}, {"filename": "/app/assets/payslip_smallprint.txt", "start": 4660340, "end": 4661100}, {"filename": "/app/assets/planet-01-clean.png", "start": 4661100, "end": 5106244}, {"filename": "/app/assets/planet-02-clean.png", "start": 5106244, "end": 5554032}, {"filename": "/app/assets/planet-03-clean.png", "start": 5554032, "end": 6060708}, {"filename": "/app/assets/planet-04-clean.png", "start": 6060708, "end": 6662222}, {"filename": "/app/assets/planet-05-clean.png", "start": 6662222, "end": 7140275}, {"filename": "/app/assets/planet-06-clean.png", "start": 7140275, "end": 7562515}, {"filename": "/app/assets/sequence.txt", "start": 7562515, "end": 7568452}, {"filename": "/app/assets/speech_dict.txt", "start": 7568452, "end": 7584999}, {"filename": "/app/assets/sss-title-final.png", "start": 7584999, "end": 7613602}, {"filename": "/app/assets/tutorial.txt", "start": 7613602, "end": 7615556}], "remote_package_size": 7615556});

  })();
