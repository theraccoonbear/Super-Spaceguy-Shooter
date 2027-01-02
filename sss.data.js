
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 216}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 216, "end": 2293}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2293, "end": 3850}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3850, "end": 5938}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5938, "end": 7824}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7824, "end": 10092}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 10092, "end": 11884}, {"filename": "/app/assets/32px/refuel.png", "start": 11884, "end": 14244}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14244, "end": 17078}, {"filename": "/app/assets/32px/shield_regen.png", "start": 17078, "end": 19745}, {"filename": "/app/assets/32px/shields.png", "start": 19745, "end": 22185}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22185, "end": 23911}, {"filename": "/app/assets/32px/thrusters.png", "start": 23911, "end": 25877}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25877, "end": 27460}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27460, "end": 29460}, {"filename": "/app/assets/backdrops.txt", "start": 29460, "end": 35029}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 35029, "end": 39514}, {"filename": "/app/assets/backdrops/tug.png", "start": 39514, "end": 39942}, {"filename": "/app/assets/cantina/oilspell/closeup.png", "start": 39942, "end": 195634}, {"filename": "/app/assets/cantina/oilspell/closeuplogo.png", "start": 195634, "end": 204267}, {"filename": "/app/assets/cantina/oilspell/closeupmouth1.png", "start": 204267, "end": 204800}, {"filename": "/app/assets/cantina/oilspell/closeuppatrons.png", "start": 204800, "end": 211537}, {"filename": "/app/assets/cantina/oilspell/mouth.png", "start": 211537, "end": 211728}, {"filename": "/app/assets/cmudict-0.txt", "start": 211728, "end": 3928442}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 3928442, "end": 3938346}, {"filename": "/app/assets/config/abilities.ini", "start": 3938346, "end": 3939342}, {"filename": "/app/assets/config/bosses.ini", "start": 3939342, "end": 3948859}, {"filename": "/app/assets/config/camera.ini", "start": 3948859, "end": 3952639}, {"filename": "/app/assets/config/difficulty.ini", "start": 3952639, "end": 3956693}, {"filename": "/app/assets/config/economy.ini", "start": 3956693, "end": 3963942}, {"filename": "/app/assets/config/enemies.ini", "start": 3963942, "end": 3966351}, {"filename": "/app/assets/config/gigs.ini", "start": 3966351, "end": 3973366}, {"filename": "/app/assets/config/narrator.ini", "start": 3973366, "end": 3974772}, {"filename": "/app/assets/config/powerups.ini", "start": 3974772, "end": 3981076}, {"filename": "/app/assets/config/slingshot.ini", "start": 3981076, "end": 4008503}, {"filename": "/app/assets/config/speech.ini", "start": 4008503, "end": 4015787}, {"filename": "/app/assets/config/speech_formants.ini", "start": 4015787, "end": 4021486}, {"filename": "/app/assets/config/thruster.ini", "start": 4021486, "end": 4022951}, {"filename": "/app/assets/config/upgrades.ini", "start": 4022951, "end": 4025249}, {"filename": "/app/assets/config/venues.ini", "start": 4025249, "end": 4029978}, {"filename": "/app/assets/config/waves.ini", "start": 4029978, "end": 4037026}, {"filename": "/app/assets/ctut_game_studios.png", "start": 4037026, "end": 4116696}, {"filename": "/app/assets/custom_words.txt", "start": 4116696, "end": 4117886}, {"filename": "/app/assets/dock_bg.png", "start": 4117886, "end": 4246014}, {"filename": "/app/assets/explosions.txt", "start": 4246014, "end": 4249527}, {"filename": "/app/assets/gametext.txt", "start": 4249527, "end": 4263146}, {"filename": "/app/assets/gamevalues.ini", "start": 4263146, "end": 4264794}, {"filename": "/app/assets/grotuk.png", "start": 4264794, "end": 4323794}, {"filename": "/app/assets/just_juliaing.png", "start": 4323794, "end": 4361110}, {"filename": "/app/assets/models.e3d", "start": 4361110, "end": 4365138}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4365138, "end": 4372079}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4372079, "end": 4390593}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4390593, "end": 4418125}, {"filename": "/app/assets/music.mus", "start": 4418125, "end": 4450354}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4450354, "end": 4452194}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4452194, "end": 4453309}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4453309, "end": 4454547}, {"filename": "/app/assets/music/theme1.mus", "start": 4454547, "end": 4455729}, {"filename": "/app/assets/music/theme2.mus", "start": 4455729, "end": 4456898}, {"filename": "/app/assets/music/theme3.mus", "start": 4456898, "end": 4458112}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4458112, "end": 4458299}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4458299, "end": 4458515}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4458515, "end": 4459095}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4459095, "end": 4459257}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4459257, "end": 4459725}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4459725, "end": 4460006}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4460006, "end": 4460434}, {"filename": "/app/assets/payslip_deductions.txt", "start": 4460434, "end": 4462868}, {"filename": "/app/assets/payslip_smallprint.txt", "start": 4462868, "end": 4463628}, {"filename": "/app/assets/planet-01-clean.png", "start": 4463628, "end": 4908772}, {"filename": "/app/assets/planet-02-clean.png", "start": 4908772, "end": 5356560}, {"filename": "/app/assets/planet-03-clean.png", "start": 5356560, "end": 5863236}, {"filename": "/app/assets/planet-04-clean.png", "start": 5863236, "end": 6464750}, {"filename": "/app/assets/planet-05-clean.png", "start": 6464750, "end": 6942803}, {"filename": "/app/assets/planet-06-clean.png", "start": 6942803, "end": 7365043}, {"filename": "/app/assets/sequence.txt", "start": 7365043, "end": 7370980}, {"filename": "/app/assets/speech_dict.txt", "start": 7370980, "end": 7386143}, {"filename": "/app/assets/sss-title-final.png", "start": 7386143, "end": 7414746}, {"filename": "/app/assets/tutorial.txt", "start": 7414746, "end": 7416700}], "remote_package_size": 7416700});

  })();
