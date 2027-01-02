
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 216}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 216, "end": 2293}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2293, "end": 3850}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3850, "end": 5938}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5938, "end": 7824}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7824, "end": 10092}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 10092, "end": 11884}, {"filename": "/app/assets/32px/refuel.png", "start": 11884, "end": 14244}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14244, "end": 17078}, {"filename": "/app/assets/32px/shield_regen.png", "start": 17078, "end": 19745}, {"filename": "/app/assets/32px/shields.png", "start": 19745, "end": 22185}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22185, "end": 23911}, {"filename": "/app/assets/32px/thrusters.png", "start": 23911, "end": 25877}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25877, "end": 27460}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27460, "end": 29460}, {"filename": "/app/assets/backdrops.txt", "start": 29460, "end": 35029}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 35029, "end": 39514}, {"filename": "/app/assets/backdrops/tug.png", "start": 39514, "end": 39942}, {"filename": "/app/assets/cantina/oilspell/closeup.png", "start": 39942, "end": 195634}, {"filename": "/app/assets/cantina/oilspell/closeuplogo.png", "start": 195634, "end": 204267}, {"filename": "/app/assets/cantina/oilspell/closeupmouth1.png", "start": 204267, "end": 204800}, {"filename": "/app/assets/cantina/oilspell/closeuppatrons.png", "start": 204800, "end": 211537}, {"filename": "/app/assets/cantina/oilspell/mouth.png", "start": 211537, "end": 211728}, {"filename": "/app/assets/cmudict-0.txt", "start": 211728, "end": 3928442}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 3928442, "end": 3938346}, {"filename": "/app/assets/config/abilities.ini", "start": 3938346, "end": 3939342}, {"filename": "/app/assets/config/bosses.ini", "start": 3939342, "end": 3948859}, {"filename": "/app/assets/config/camera.ini", "start": 3948859, "end": 3952639}, {"filename": "/app/assets/config/difficulty.ini", "start": 3952639, "end": 3956693}, {"filename": "/app/assets/config/economy.ini", "start": 3956693, "end": 3963942}, {"filename": "/app/assets/config/enemies.ini", "start": 3963942, "end": 3966351}, {"filename": "/app/assets/config/gigs.ini", "start": 3966351, "end": 3974094}, {"filename": "/app/assets/config/narrator.ini", "start": 3974094, "end": 3975500}, {"filename": "/app/assets/config/powerups.ini", "start": 3975500, "end": 3981804}, {"filename": "/app/assets/config/slingshot.ini", "start": 3981804, "end": 4009231}, {"filename": "/app/assets/config/speech.ini", "start": 4009231, "end": 4016515}, {"filename": "/app/assets/config/speech_formants.ini", "start": 4016515, "end": 4022214}, {"filename": "/app/assets/config/thruster.ini", "start": 4022214, "end": 4023679}, {"filename": "/app/assets/config/upgrades.ini", "start": 4023679, "end": 4025977}, {"filename": "/app/assets/config/venues.ini", "start": 4025977, "end": 4030706}, {"filename": "/app/assets/config/waves.ini", "start": 4030706, "end": 4037754}, {"filename": "/app/assets/ctut_game_studios.png", "start": 4037754, "end": 4117424}, {"filename": "/app/assets/custom_words.txt", "start": 4117424, "end": 4118614}, {"filename": "/app/assets/dock_bg.png", "start": 4118614, "end": 4246742}, {"filename": "/app/assets/explosions.txt", "start": 4246742, "end": 4250255}, {"filename": "/app/assets/gametext.txt", "start": 4250255, "end": 4263874}, {"filename": "/app/assets/gamevalues.ini", "start": 4263874, "end": 4265522}, {"filename": "/app/assets/grotuk.png", "start": 4265522, "end": 4324522}, {"filename": "/app/assets/just_juliaing.png", "start": 4324522, "end": 4361838}, {"filename": "/app/assets/models.e3d", "start": 4361838, "end": 4365866}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4365866, "end": 4372807}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4372807, "end": 4391321}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4391321, "end": 4418853}, {"filename": "/app/assets/music.mus", "start": 4418853, "end": 4451082}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4451082, "end": 4452922}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4452922, "end": 4454037}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4454037, "end": 4455275}, {"filename": "/app/assets/music/theme1.mus", "start": 4455275, "end": 4456457}, {"filename": "/app/assets/music/theme2.mus", "start": 4456457, "end": 4457626}, {"filename": "/app/assets/music/theme3.mus", "start": 4457626, "end": 4458840}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4458840, "end": 4459027}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4459027, "end": 4459243}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4459243, "end": 4459823}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4459823, "end": 4459985}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4459985, "end": 4460453}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4460453, "end": 4460734}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4460734, "end": 4461162}, {"filename": "/app/assets/payslip_deductions.txt", "start": 4461162, "end": 4463596}, {"filename": "/app/assets/payslip_smallprint.txt", "start": 4463596, "end": 4464356}, {"filename": "/app/assets/planet-01-clean.png", "start": 4464356, "end": 4909500}, {"filename": "/app/assets/planet-02-clean.png", "start": 4909500, "end": 5357288}, {"filename": "/app/assets/planet-03-clean.png", "start": 5357288, "end": 5863964}, {"filename": "/app/assets/planet-04-clean.png", "start": 5863964, "end": 6465478}, {"filename": "/app/assets/planet-05-clean.png", "start": 6465478, "end": 6943531}, {"filename": "/app/assets/planet-06-clean.png", "start": 6943531, "end": 7365771}, {"filename": "/app/assets/sequence.txt", "start": 7365771, "end": 7371708}, {"filename": "/app/assets/speech_dict.txt", "start": 7371708, "end": 7386871}, {"filename": "/app/assets/sss-title-final.png", "start": 7386871, "end": 7415474}, {"filename": "/app/assets/tutorial.txt", "start": 7415474, "end": 7417428}], "remote_package_size": 7417428});

  })();
