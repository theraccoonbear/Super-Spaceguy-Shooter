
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
Module['FS_createPath']("/app/assets/cantina", "sansan", true, true);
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 104}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 104, "end": 2181}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2181, "end": 3738}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3738, "end": 5826}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5826, "end": 7712}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7712, "end": 9980}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 9980, "end": 11772}, {"filename": "/app/assets/32px/refuel.png", "start": 11772, "end": 14132}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14132, "end": 16966}, {"filename": "/app/assets/32px/shield_regen.png", "start": 16966, "end": 19633}, {"filename": "/app/assets/32px/shields.png", "start": 19633, "end": 22073}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22073, "end": 23799}, {"filename": "/app/assets/32px/thrusters.png", "start": 23799, "end": 25765}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25765, "end": 27348}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27348, "end": 29348}, {"filename": "/app/assets/backdrops.txt", "start": 29348, "end": 34917}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 34917, "end": 39402}, {"filename": "/app/assets/backdrops/tug.png", "start": 39402, "end": 39830}, {"filename": "/app/assets/cantina/bar/closeup.png", "start": 39830, "end": 155283}, {"filename": "/app/assets/cantina/bar/closeupeyes.png", "start": 155283, "end": 155710}, {"filename": "/app/assets/cantina/bar/closeupmouth1.png", "start": 155710, "end": 158173}, {"filename": "/app/assets/cantina/bar/kitchen.png", "start": 158173, "end": 215140}, {"filename": "/app/assets/cantina/bar/kitchencook.png", "start": 215140, "end": 228323}, {"filename": "/app/assets/cantina/bar/kitcheneyes.png", "start": 228323, "end": 229711}, {"filename": "/app/assets/cantina/bar/kitchenmouth.png", "start": 229711, "end": 233021}, {"filename": "/app/assets/cantina/oilspell/closeup.png", "start": 233021, "end": 388713}, {"filename": "/app/assets/cantina/oilspell/closeuplogo.png", "start": 388713, "end": 397346}, {"filename": "/app/assets/cantina/oilspell/closeupmouth1.png", "start": 397346, "end": 397879}, {"filename": "/app/assets/cantina/oilspell/closeuppatrons.png", "start": 397879, "end": 404616}, {"filename": "/app/assets/cantina/oilspell/mouth.png", "start": 404616, "end": 404807}, {"filename": "/app/assets/cantina/sansan/closeup.png", "start": 404807, "end": 593162}, {"filename": "/app/assets/cantina/sansan/closeuplogo.png", "start": 593162, "end": 598519}, {"filename": "/app/assets/cantina/sansan/closeupmouth1.png", "start": 598519, "end": 599098}, {"filename": "/app/assets/cantina/sansan/closeupmouth2.png", "start": 599098, "end": 599715}, {"filename": "/app/assets/cantina/sansan/closeuppatrons.png", "start": 599715, "end": 602332}, {"filename": "/app/assets/cmudict-0.txt", "start": 602332, "end": 4319046}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 4319046, "end": 4328950}, {"filename": "/app/assets/config/abilities.ini", "start": 4328950, "end": 4329946}, {"filename": "/app/assets/config/bosses.ini", "start": 4329946, "end": 4339463}, {"filename": "/app/assets/config/camera.ini", "start": 4339463, "end": 4343243}, {"filename": "/app/assets/config/difficulty.ini", "start": 4343243, "end": 4347297}, {"filename": "/app/assets/config/economy.ini", "start": 4347297, "end": 4354546}, {"filename": "/app/assets/config/enemies.ini", "start": 4354546, "end": 4356955}, {"filename": "/app/assets/config/gigs.ini", "start": 4356955, "end": 4364403}, {"filename": "/app/assets/config/narrator.ini", "start": 4364403, "end": 4365809}, {"filename": "/app/assets/config/powerups.ini", "start": 4365809, "end": 4372113}, {"filename": "/app/assets/config/slingshot.ini", "start": 4372113, "end": 4399540}, {"filename": "/app/assets/config/speech.ini", "start": 4399540, "end": 4406882}, {"filename": "/app/assets/config/speech_formants.ini", "start": 4406882, "end": 4412581}, {"filename": "/app/assets/config/thruster.ini", "start": 4412581, "end": 4414046}, {"filename": "/app/assets/config/upgrades.ini", "start": 4414046, "end": 4416344}, {"filename": "/app/assets/config/venues.ini", "start": 4416344, "end": 4423437}, {"filename": "/app/assets/config/waves.ini", "start": 4423437, "end": 4430485}, {"filename": "/app/assets/ctut_game_studios.png", "start": 4430485, "end": 4510155}, {"filename": "/app/assets/custom_words.txt", "start": 4510155, "end": 4511410}, {"filename": "/app/assets/dock_bg.png", "start": 4511410, "end": 4639538}, {"filename": "/app/assets/explosions.txt", "start": 4639538, "end": 4643051}, {"filename": "/app/assets/gametext.txt", "start": 4643051, "end": 4659742}, {"filename": "/app/assets/gamevalues.ini", "start": 4659742, "end": 4661422}, {"filename": "/app/assets/grotuk.png", "start": 4661422, "end": 4720422}, {"filename": "/app/assets/just_juliaing.png", "start": 4720422, "end": 4757738}, {"filename": "/app/assets/models.e3d", "start": 4757738, "end": 4761766}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4761766, "end": 4768707}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4768707, "end": 4787221}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4787221, "end": 4814753}, {"filename": "/app/assets/music.mus", "start": 4814753, "end": 4846982}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4846982, "end": 4848822}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4848822, "end": 4849937}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4849937, "end": 4851175}, {"filename": "/app/assets/music/theme1.mus", "start": 4851175, "end": 4852357}, {"filename": "/app/assets/music/theme2.mus", "start": 4852357, "end": 4853526}, {"filename": "/app/assets/music/theme3.mus", "start": 4853526, "end": 4854740}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4854740, "end": 4854927}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4854927, "end": 4855143}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4855143, "end": 4855723}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4855723, "end": 4855885}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4855885, "end": 4856353}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4856353, "end": 4856634}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4856634, "end": 4857062}, {"filename": "/app/assets/payslip_deductions.txt", "start": 4857062, "end": 4859496}, {"filename": "/app/assets/payslip_smallprint.txt", "start": 4859496, "end": 4860256}, {"filename": "/app/assets/planet-01-clean.png", "start": 4860256, "end": 5305400}, {"filename": "/app/assets/planet-02-clean.png", "start": 5305400, "end": 5753188}, {"filename": "/app/assets/planet-03-clean.png", "start": 5753188, "end": 6259864}, {"filename": "/app/assets/planet-04-clean.png", "start": 6259864, "end": 6861378}, {"filename": "/app/assets/planet-05-clean.png", "start": 6861378, "end": 7339431}, {"filename": "/app/assets/planet-06-clean.png", "start": 7339431, "end": 7761671}, {"filename": "/app/assets/sequence.txt", "start": 7761671, "end": 7767608}, {"filename": "/app/assets/speech_dict.txt", "start": 7767608, "end": 7784708}, {"filename": "/app/assets/sss-title-final.png", "start": 7784708, "end": 7813311}, {"filename": "/app/assets/tutorial.txt", "start": 7813311, "end": 7815265}], "remote_package_size": 7815265});

  })();
