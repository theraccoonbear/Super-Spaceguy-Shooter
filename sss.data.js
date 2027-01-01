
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 216}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 216, "end": 2293}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2293, "end": 3850}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3850, "end": 5938}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5938, "end": 7824}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7824, "end": 10092}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 10092, "end": 11884}, {"filename": "/app/assets/32px/refuel.png", "start": 11884, "end": 14244}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14244, "end": 17078}, {"filename": "/app/assets/32px/shield_regen.png", "start": 17078, "end": 19745}, {"filename": "/app/assets/32px/shields.png", "start": 19745, "end": 22185}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22185, "end": 23911}, {"filename": "/app/assets/32px/thrusters.png", "start": 23911, "end": 25877}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25877, "end": 27460}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27460, "end": 29460}, {"filename": "/app/assets/backdrops.txt", "start": 29460, "end": 35029}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 35029, "end": 39514}, {"filename": "/app/assets/backdrops/tug.png", "start": 39514, "end": 39942}, {"filename": "/app/assets/cantina/oilspell/closeup.png", "start": 39942, "end": 195634}, {"filename": "/app/assets/cantina/oilspell/closeuplogo.png", "start": 195634, "end": 204267}, {"filename": "/app/assets/cantina/oilspell/closeupmouth1.png", "start": 204267, "end": 204800}, {"filename": "/app/assets/cantina/oilspell/closeuppatrons.png", "start": 204800, "end": 211537}, {"filename": "/app/assets/cantina/oilspell/mouth.png", "start": 211537, "end": 211728}, {"filename": "/app/assets/cmudict-0.txt", "start": 211728, "end": 3928442}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 3928442, "end": 3938346}, {"filename": "/app/assets/config/abilities.ini", "start": 3938346, "end": 3939342}, {"filename": "/app/assets/config/bosses.ini", "start": 3939342, "end": 3948859}, {"filename": "/app/assets/config/camera.ini", "start": 3948859, "end": 3952639}, {"filename": "/app/assets/config/difficulty.ini", "start": 3952639, "end": 3956693}, {"filename": "/app/assets/config/economy.ini", "start": 3956693, "end": 3963942}, {"filename": "/app/assets/config/enemies.ini", "start": 3963942, "end": 3966351}, {"filename": "/app/assets/config/gigs.ini", "start": 3966351, "end": 3970453}, {"filename": "/app/assets/config/narrator.ini", "start": 3970453, "end": 3971859}, {"filename": "/app/assets/config/powerups.ini", "start": 3971859, "end": 3978163}, {"filename": "/app/assets/config/slingshot.ini", "start": 3978163, "end": 4005590}, {"filename": "/app/assets/config/speech.ini", "start": 4005590, "end": 4012874}, {"filename": "/app/assets/config/speech_formants.ini", "start": 4012874, "end": 4018573}, {"filename": "/app/assets/config/thruster.ini", "start": 4018573, "end": 4020038}, {"filename": "/app/assets/config/upgrades.ini", "start": 4020038, "end": 4022336}, {"filename": "/app/assets/config/venues.ini", "start": 4022336, "end": 4026738}, {"filename": "/app/assets/config/waves.ini", "start": 4026738, "end": 4033786}, {"filename": "/app/assets/ctut_game_studios.png", "start": 4033786, "end": 4113456}, {"filename": "/app/assets/custom_words.txt", "start": 4113456, "end": 4114614}, {"filename": "/app/assets/dock_bg.png", "start": 4114614, "end": 4242742}, {"filename": "/app/assets/explosions.txt", "start": 4242742, "end": 4246255}, {"filename": "/app/assets/gametext.txt", "start": 4246255, "end": 4259065}, {"filename": "/app/assets/gamevalues.ini", "start": 4259065, "end": 4260587}, {"filename": "/app/assets/grotuk.png", "start": 4260587, "end": 4319587}, {"filename": "/app/assets/just_juliaing.png", "start": 4319587, "end": 4356903}, {"filename": "/app/assets/models.e3d", "start": 4356903, "end": 4360931}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4360931, "end": 4367872}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4367872, "end": 4386386}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4386386, "end": 4413918}, {"filename": "/app/assets/music.mus", "start": 4413918, "end": 4446147}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4446147, "end": 4447987}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4447987, "end": 4449102}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4449102, "end": 4450340}, {"filename": "/app/assets/music/theme1.mus", "start": 4450340, "end": 4451522}, {"filename": "/app/assets/music/theme2.mus", "start": 4451522, "end": 4452691}, {"filename": "/app/assets/music/theme3.mus", "start": 4452691, "end": 4453905}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4453905, "end": 4454092}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4454092, "end": 4454308}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4454308, "end": 4454888}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4454888, "end": 4455050}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4455050, "end": 4455518}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4455518, "end": 4455799}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4455799, "end": 4456227}, {"filename": "/app/assets/planet-01-clean.png", "start": 4456227, "end": 4901371}, {"filename": "/app/assets/planet-02-clean.png", "start": 4901371, "end": 5349159}, {"filename": "/app/assets/planet-03-clean.png", "start": 5349159, "end": 5855835}, {"filename": "/app/assets/planet-04-clean.png", "start": 5855835, "end": 6457349}, {"filename": "/app/assets/planet-05-clean.png", "start": 6457349, "end": 6935402}, {"filename": "/app/assets/planet-06-clean.png", "start": 6935402, "end": 7357642}, {"filename": "/app/assets/sequence.txt", "start": 7357642, "end": 7363579}, {"filename": "/app/assets/speech_dict.txt", "start": 7363579, "end": 7378259}, {"filename": "/app/assets/sss-title-final.png", "start": 7378259, "end": 7406862}, {"filename": "/app/assets/tutorial.txt", "start": 7406862, "end": 7408816}], "remote_package_size": 7408816});

  })();
