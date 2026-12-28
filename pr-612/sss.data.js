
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 104}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 104, "end": 2181}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2181, "end": 3738}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3738, "end": 5826}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5826, "end": 7712}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7712, "end": 9980}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 9980, "end": 11772}, {"filename": "/app/assets/32px/refuel.png", "start": 11772, "end": 14132}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14132, "end": 16966}, {"filename": "/app/assets/32px/shield_regen.png", "start": 16966, "end": 19633}, {"filename": "/app/assets/32px/shields.png", "start": 19633, "end": 22073}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22073, "end": 23799}, {"filename": "/app/assets/32px/thrusters.png", "start": 23799, "end": 25765}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25765, "end": 27348}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27348, "end": 29348}, {"filename": "/app/assets/backdrops.txt", "start": 29348, "end": 34917}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 34917, "end": 39402}, {"filename": "/app/assets/backdrops/tug.png", "start": 39402, "end": 39830}, {"filename": "/app/assets/cmudict-0.txt", "start": 39830, "end": 3756544}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 3756544, "end": 3766448}, {"filename": "/app/assets/config/abilities.ini", "start": 3766448, "end": 3767444}, {"filename": "/app/assets/config/bosses.ini", "start": 3767444, "end": 3769658}, {"filename": "/app/assets/config/camera.ini", "start": 3769658, "end": 3773438}, {"filename": "/app/assets/config/difficulty.ini", "start": 3773438, "end": 3777492}, {"filename": "/app/assets/config/economy.ini", "start": 3777492, "end": 3784741}, {"filename": "/app/assets/config/enemies.ini", "start": 3784741, "end": 3787150}, {"filename": "/app/assets/config/gigs.ini", "start": 3787150, "end": 3791241}, {"filename": "/app/assets/config/narrator.ini", "start": 3791241, "end": 3792647}, {"filename": "/app/assets/config/powerups.ini", "start": 3792647, "end": 3798951}, {"filename": "/app/assets/config/slingshot.ini", "start": 3798951, "end": 3826378}, {"filename": "/app/assets/config/speech.ini", "start": 3826378, "end": 3833096}, {"filename": "/app/assets/config/speech_formants.ini", "start": 3833096, "end": 3838795}, {"filename": "/app/assets/config/thruster.ini", "start": 3838795, "end": 3840260}, {"filename": "/app/assets/config/upgrades.ini", "start": 3840260, "end": 3842558}, {"filename": "/app/assets/config/waves.ini", "start": 3842558, "end": 3849606}, {"filename": "/app/assets/ctut_game_studios.png", "start": 3849606, "end": 3929276}, {"filename": "/app/assets/custom_words.txt", "start": 3929276, "end": 3930434}, {"filename": "/app/assets/dock_bg.png", "start": 3930434, "end": 4058562}, {"filename": "/app/assets/explosions.txt", "start": 4058562, "end": 4062075}, {"filename": "/app/assets/gametext.txt", "start": 4062075, "end": 4074885}, {"filename": "/app/assets/gamevalues.ini", "start": 4074885, "end": 4076407}, {"filename": "/app/assets/grotuk.png", "start": 4076407, "end": 4135407}, {"filename": "/app/assets/just_juliaing.png", "start": 4135407, "end": 4172723}, {"filename": "/app/assets/models.e3d", "start": 4172723, "end": 4176751}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4176751, "end": 4183692}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4183692, "end": 4202206}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4202206, "end": 4229738}, {"filename": "/app/assets/music.mus", "start": 4229738, "end": 4261967}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4261967, "end": 4263807}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4263807, "end": 4264922}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4264922, "end": 4266160}, {"filename": "/app/assets/music/theme1.mus", "start": 4266160, "end": 4267342}, {"filename": "/app/assets/music/theme2.mus", "start": 4267342, "end": 4268511}, {"filename": "/app/assets/music/theme3.mus", "start": 4268511, "end": 4269725}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4269725, "end": 4269912}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4269912, "end": 4270128}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4270128, "end": 4270708}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4270708, "end": 4270870}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4270870, "end": 4271338}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4271338, "end": 4271619}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4271619, "end": 4272047}, {"filename": "/app/assets/planet-01-clean.png", "start": 4272047, "end": 4717191}, {"filename": "/app/assets/planet-02-clean.png", "start": 4717191, "end": 5164979}, {"filename": "/app/assets/planet-03-clean.png", "start": 5164979, "end": 5671655}, {"filename": "/app/assets/planet-04-clean.png", "start": 5671655, "end": 6273169}, {"filename": "/app/assets/planet-05-clean.png", "start": 6273169, "end": 6751222}, {"filename": "/app/assets/planet-06-clean.png", "start": 6751222, "end": 7173462}, {"filename": "/app/assets/sequence.txt", "start": 7173462, "end": 7179398}, {"filename": "/app/assets/speech_dict.txt", "start": 7179398, "end": 7194078}, {"filename": "/app/assets/sss-title-final.png", "start": 7194078, "end": 7222681}, {"filename": "/app/assets/tutorial.txt", "start": 7222681, "end": 7224635}], "remote_package_size": 7224635});

  })();
