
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 104}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 104, "end": 2181}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2181, "end": 3738}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3738, "end": 5826}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5826, "end": 7712}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7712, "end": 9980}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 9980, "end": 11772}, {"filename": "/app/assets/32px/refuel.png", "start": 11772, "end": 14132}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14132, "end": 16966}, {"filename": "/app/assets/32px/shield_regen.png", "start": 16966, "end": 19633}, {"filename": "/app/assets/32px/shields.png", "start": 19633, "end": 22073}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22073, "end": 23799}, {"filename": "/app/assets/32px/thrusters.png", "start": 23799, "end": 25765}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25765, "end": 27348}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27348, "end": 29348}, {"filename": "/app/assets/backdrops.txt", "start": 29348, "end": 34917}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 34917, "end": 39402}, {"filename": "/app/assets/backdrops/tug.png", "start": 39402, "end": 39830}, {"filename": "/app/assets/cantina/bar/closeup.png", "start": 39830, "end": 155283}, {"filename": "/app/assets/cantina/bar/closeupeyes.png", "start": 155283, "end": 155710}, {"filename": "/app/assets/cantina/bar/closeupmouth1.png", "start": 155710, "end": 158173}, {"filename": "/app/assets/cantina/bar/kitchen.png", "start": 158173, "end": 215140}, {"filename": "/app/assets/cantina/bar/kitchencook.png", "start": 215140, "end": 228323}, {"filename": "/app/assets/cantina/bar/kitcheneyes.png", "start": 228323, "end": 229711}, {"filename": "/app/assets/cantina/bar/kitchenmouth.png", "start": 229711, "end": 233021}, {"filename": "/app/assets/cantina/oilspell/closeup.png", "start": 233021, "end": 388713}, {"filename": "/app/assets/cantina/oilspell/closeuplogo.png", "start": 388713, "end": 397346}, {"filename": "/app/assets/cantina/oilspell/closeupmouth1.png", "start": 397346, "end": 397879}, {"filename": "/app/assets/cantina/oilspell/closeuppatrons.png", "start": 397879, "end": 404616}, {"filename": "/app/assets/cantina/oilspell/mouth.png", "start": 404616, "end": 404807}, {"filename": "/app/assets/cmudict-0.txt", "start": 404807, "end": 4121521}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 4121521, "end": 4131425}, {"filename": "/app/assets/config/abilities.ini", "start": 4131425, "end": 4132421}, {"filename": "/app/assets/config/bosses.ini", "start": 4132421, "end": 4141938}, {"filename": "/app/assets/config/camera.ini", "start": 4141938, "end": 4145718}, {"filename": "/app/assets/config/difficulty.ini", "start": 4145718, "end": 4149772}, {"filename": "/app/assets/config/economy.ini", "start": 4149772, "end": 4157021}, {"filename": "/app/assets/config/enemies.ini", "start": 4157021, "end": 4159430}, {"filename": "/app/assets/config/gigs.ini", "start": 4159430, "end": 4166878}, {"filename": "/app/assets/config/narrator.ini", "start": 4166878, "end": 4168284}, {"filename": "/app/assets/config/powerups.ini", "start": 4168284, "end": 4174588}, {"filename": "/app/assets/config/slingshot.ini", "start": 4174588, "end": 4202015}, {"filename": "/app/assets/config/speech.ini", "start": 4202015, "end": 4209299}, {"filename": "/app/assets/config/speech_formants.ini", "start": 4209299, "end": 4214998}, {"filename": "/app/assets/config/thruster.ini", "start": 4214998, "end": 4216463}, {"filename": "/app/assets/config/upgrades.ini", "start": 4216463, "end": 4218761}, {"filename": "/app/assets/config/venues.ini", "start": 4218761, "end": 4225177}, {"filename": "/app/assets/config/waves.ini", "start": 4225177, "end": 4232225}, {"filename": "/app/assets/ctut_game_studios.png", "start": 4232225, "end": 4311895}, {"filename": "/app/assets/custom_words.txt", "start": 4311895, "end": 4313085}, {"filename": "/app/assets/dock_bg.png", "start": 4313085, "end": 4441213}, {"filename": "/app/assets/explosions.txt", "start": 4441213, "end": 4444726}, {"filename": "/app/assets/gametext.txt", "start": 4444726, "end": 4460558}, {"filename": "/app/assets/gamevalues.ini", "start": 4460558, "end": 4462154}, {"filename": "/app/assets/grotuk.png", "start": 4462154, "end": 4521154}, {"filename": "/app/assets/just_juliaing.png", "start": 4521154, "end": 4558470}, {"filename": "/app/assets/models.e3d", "start": 4558470, "end": 4562498}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4562498, "end": 4569439}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4569439, "end": 4587953}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4587953, "end": 4615485}, {"filename": "/app/assets/music.mus", "start": 4615485, "end": 4647714}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4647714, "end": 4649554}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4649554, "end": 4650669}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4650669, "end": 4651907}, {"filename": "/app/assets/music/theme1.mus", "start": 4651907, "end": 4653089}, {"filename": "/app/assets/music/theme2.mus", "start": 4653089, "end": 4654258}, {"filename": "/app/assets/music/theme3.mus", "start": 4654258, "end": 4655472}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4655472, "end": 4655659}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4655659, "end": 4655875}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4655875, "end": 4656455}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4656455, "end": 4656617}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4656617, "end": 4657085}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4657085, "end": 4657366}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4657366, "end": 4657794}, {"filename": "/app/assets/payslip_deductions.txt", "start": 4657794, "end": 4660228}, {"filename": "/app/assets/payslip_smallprint.txt", "start": 4660228, "end": 4660988}, {"filename": "/app/assets/planet-01-clean.png", "start": 4660988, "end": 5106132}, {"filename": "/app/assets/planet-02-clean.png", "start": 5106132, "end": 5553920}, {"filename": "/app/assets/planet-03-clean.png", "start": 5553920, "end": 6060596}, {"filename": "/app/assets/planet-04-clean.png", "start": 6060596, "end": 6662110}, {"filename": "/app/assets/planet-05-clean.png", "start": 6662110, "end": 7140163}, {"filename": "/app/assets/planet-06-clean.png", "start": 7140163, "end": 7562403}, {"filename": "/app/assets/sequence.txt", "start": 7562403, "end": 7568340}, {"filename": "/app/assets/speech_dict.txt", "start": 7568340, "end": 7584887}, {"filename": "/app/assets/sss-title-final.png", "start": 7584887, "end": 7613490}, {"filename": "/app/assets/tutorial.txt", "start": 7613490, "end": 7615444}], "remote_package_size": 7615444});

  })();
