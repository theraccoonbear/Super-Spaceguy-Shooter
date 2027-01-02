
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 104}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 104, "end": 2181}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2181, "end": 3738}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3738, "end": 5826}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5826, "end": 7712}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7712, "end": 9980}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 9980, "end": 11772}, {"filename": "/app/assets/32px/refuel.png", "start": 11772, "end": 14132}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14132, "end": 16966}, {"filename": "/app/assets/32px/shield_regen.png", "start": 16966, "end": 19633}, {"filename": "/app/assets/32px/shields.png", "start": 19633, "end": 22073}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22073, "end": 23799}, {"filename": "/app/assets/32px/thrusters.png", "start": 23799, "end": 25765}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25765, "end": 27348}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27348, "end": 29348}, {"filename": "/app/assets/backdrops.txt", "start": 29348, "end": 34917}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 34917, "end": 39402}, {"filename": "/app/assets/backdrops/tug.png", "start": 39402, "end": 39830}, {"filename": "/app/assets/cantina/bar/closeup.png", "start": 39830, "end": 155283}, {"filename": "/app/assets/cantina/bar/closeupeyes.png", "start": 155283, "end": 155710}, {"filename": "/app/assets/cantina/bar/closeupmouth1.png", "start": 155710, "end": 158173}, {"filename": "/app/assets/cantina/oilspell/closeup.png", "start": 158173, "end": 313865}, {"filename": "/app/assets/cantina/oilspell/closeuplogo.png", "start": 313865, "end": 322498}, {"filename": "/app/assets/cantina/oilspell/closeupmouth1.png", "start": 322498, "end": 323031}, {"filename": "/app/assets/cantina/oilspell/closeuppatrons.png", "start": 323031, "end": 329768}, {"filename": "/app/assets/cantina/oilspell/mouth.png", "start": 329768, "end": 329959}, {"filename": "/app/assets/cmudict-0.txt", "start": 329959, "end": 4046673}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 4046673, "end": 4056577}, {"filename": "/app/assets/config/abilities.ini", "start": 4056577, "end": 4057573}, {"filename": "/app/assets/config/bosses.ini", "start": 4057573, "end": 4067090}, {"filename": "/app/assets/config/camera.ini", "start": 4067090, "end": 4070870}, {"filename": "/app/assets/config/difficulty.ini", "start": 4070870, "end": 4074924}, {"filename": "/app/assets/config/economy.ini", "start": 4074924, "end": 4082173}, {"filename": "/app/assets/config/enemies.ini", "start": 4082173, "end": 4084582}, {"filename": "/app/assets/config/gigs.ini", "start": 4084582, "end": 4092325}, {"filename": "/app/assets/config/narrator.ini", "start": 4092325, "end": 4093731}, {"filename": "/app/assets/config/powerups.ini", "start": 4093731, "end": 4100035}, {"filename": "/app/assets/config/slingshot.ini", "start": 4100035, "end": 4127462}, {"filename": "/app/assets/config/speech.ini", "start": 4127462, "end": 4134746}, {"filename": "/app/assets/config/speech_formants.ini", "start": 4134746, "end": 4140445}, {"filename": "/app/assets/config/thruster.ini", "start": 4140445, "end": 4141910}, {"filename": "/app/assets/config/upgrades.ini", "start": 4141910, "end": 4144208}, {"filename": "/app/assets/config/venues.ini", "start": 4144208, "end": 4150154}, {"filename": "/app/assets/config/waves.ini", "start": 4150154, "end": 4157202}, {"filename": "/app/assets/ctut_game_studios.png", "start": 4157202, "end": 4236872}, {"filename": "/app/assets/custom_words.txt", "start": 4236872, "end": 4238062}, {"filename": "/app/assets/dock_bg.png", "start": 4238062, "end": 4366190}, {"filename": "/app/assets/explosions.txt", "start": 4366190, "end": 4369703}, {"filename": "/app/assets/gametext.txt", "start": 4369703, "end": 4383602}, {"filename": "/app/assets/gamevalues.ini", "start": 4383602, "end": 4385198}, {"filename": "/app/assets/grotuk.png", "start": 4385198, "end": 4444198}, {"filename": "/app/assets/just_juliaing.png", "start": 4444198, "end": 4481514}, {"filename": "/app/assets/models.e3d", "start": 4481514, "end": 4485542}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4485542, "end": 4492483}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4492483, "end": 4510997}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4510997, "end": 4538529}, {"filename": "/app/assets/music.mus", "start": 4538529, "end": 4570758}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4570758, "end": 4572598}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4572598, "end": 4573713}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4573713, "end": 4574951}, {"filename": "/app/assets/music/theme1.mus", "start": 4574951, "end": 4576133}, {"filename": "/app/assets/music/theme2.mus", "start": 4576133, "end": 4577302}, {"filename": "/app/assets/music/theme3.mus", "start": 4577302, "end": 4578516}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4578516, "end": 4578703}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4578703, "end": 4578919}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4578919, "end": 4579499}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4579499, "end": 4579661}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4579661, "end": 4580129}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4580129, "end": 4580410}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4580410, "end": 4580838}, {"filename": "/app/assets/payslip_deductions.txt", "start": 4580838, "end": 4583272}, {"filename": "/app/assets/payslip_smallprint.txt", "start": 4583272, "end": 4584032}, {"filename": "/app/assets/planet-01-clean.png", "start": 4584032, "end": 5029176}, {"filename": "/app/assets/planet-02-clean.png", "start": 5029176, "end": 5476964}, {"filename": "/app/assets/planet-03-clean.png", "start": 5476964, "end": 5983640}, {"filename": "/app/assets/planet-04-clean.png", "start": 5983640, "end": 6585154}, {"filename": "/app/assets/planet-05-clean.png", "start": 6585154, "end": 7063207}, {"filename": "/app/assets/planet-06-clean.png", "start": 7063207, "end": 7485447}, {"filename": "/app/assets/sequence.txt", "start": 7485447, "end": 7491384}, {"filename": "/app/assets/speech_dict.txt", "start": 7491384, "end": 7506754}, {"filename": "/app/assets/sss-title-final.png", "start": 7506754, "end": 7535357}, {"filename": "/app/assets/tutorial.txt", "start": 7535357, "end": 7537311}], "remote_package_size": 7537311});

  })();
