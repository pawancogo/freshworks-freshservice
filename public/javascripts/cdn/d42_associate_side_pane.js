function parseSelectedData(templateData, dataName) {
    try {
      if (templateData && templateData !== 'undefined') {
        var parsed = JSON.parse(templateData);
        if (!Array.isArray(parsed)) {
          return [];
        }
        return parsed;
      }
    } catch (e) {
      console.warn('Error parsing ' + dataName + ':', e);
    }
    return [];
  }

  function initD42AssociateSidePane(config, remoteModule) {
    if (!config || !config.d42Url) {
      console.error('initD42AssociateSidePane: config.d42Url is required');
      return;
    }
    window.IS_D42_MFE = true;

    var selectedDevices = parseSelectedData(config.selectedDevices, 'selectedDevices');
    var selectedAssets = parseSelectedData(config.selectedAssets, 'selectedAssets');
    var selectedResources = parseSelectedData(config.selectedResources, 'selectedResources');
    var selectedServices = parseSelectedData(config.selectedServices, 'selectedServices');

    var props = {
      includeRequesterTab: true,
      showOnlyRequesterTab: !!config.showOnlyRequesterTab,
      fromRequestorPortal: true,
      hideColumnCustomizer: true,
      requesterDetails: {
        id: config.requestorId,
        name: config.requestorName || ''
      },
      selectedRecords: {
        devices: selectedDevices,
        assets: selectedAssets,
        resources: selectedResources,
        services: selectedServices
      },
      tableConfig: {
        sendSelectedAsRecord: false
      }
    };

    function runWithModule(module) {
      return module.init().then(function() {
        return module.get('./d42RemoteComponent').then(function(app) {
          return app().default({
            componentName: 'AssociationModal',
            domElementSelectorId: '#requestor-portal-association',
            props: props
          });
        });
      });
    }

    if (!remoteModule) {
      console.error('initD42AssociateSidePane: remoteModule is required (use initD42AssociateSidePane from layout)');
      return;
    }

    runWithModule(remoteModule)
      .then(function() {
        console.log("[Vue] Loading Vue Component 'AssociationModal' in Staging/Prod Mode");
      })
      .catch(function(error) {
        console.error('Error loading remote module:', error);
      });
  }
  
  window.initD42AssociateSidePane = initD42AssociateSidePane;
  