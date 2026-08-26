// import Freshservice from '../freshservice';
import ENV from 'freshservice/config/environment';

export function initialize(appInstance) {
  // let { bootstrap } = Freshservice.getAppInfo();
  let container = appInstance.lookup ? appInstance : appInstance.container;
  let routerService = container.lookup('service:router');
  let gatewayService = container.lookup('service:gateway');

	// Method to transfer keyMetaData between analytics adapters
	let transferAnalyticsMetaData = (fromAnalyticsAdapter, toAnalyticsAdapter) => {
		window[toAnalyticsAdapter].keyMetaData = window[fromAnalyticsAdapter].keyMetaData;
	}

  window['FSAppInstance'] = {
    appInstance: container,
    routerService,
    gatewayService
  };

  // Having controller in test environment is failing canned response insertion related testcases. Skipping it for test environment alone.
  if(ENV.environment != 'test') {
    let marketplaceAppsController = container.lookup('controller:admin/marketplace/apps');
    window['FSAppInstance']['marketplaceAppsController'] = marketplaceAppsController;
  }

  if(window.FW_RUM_EMBER_ADAPTER) {
    // Transfer data to ember adapter here for first time transition to ember page from non-ember page.
    if(window.FW_RUM_REACT_ADAPTER) {
      // Transition from React to Ember
      transferAnalyticsMetaData('FW_RUM_REACT_ADAPTER', 'FW_RUM_EMBER_ADAPTER');
    } else if(window.FW_RUM_VUE_ADAPTER) {
      // Transition from Vue to Ember
      transferAnalyticsMetaData('FW_RUM_VUE_ADAPTER', 'FW_RUM_EMBER_ADAPTER');
    } else if(window.FW_RUM_SSR_ADAPTER) {
      // Transition from Rails to Ember
      transferAnalyticsMetaData('FW_RUM_SSR_ADAPTER', 'FW_RUM_EMBER_ADAPTER');
    }

    routerService._router.one('willTransition', this, function() {
      if(window.FW_RUM_EMBER_ADAPTER) {
        window.FW_RUM_EMBER_ADAPTER.registerRouteTransition('/pjax-to-ember');
      }
    });
  }
  // let store = container.lookup('service:store');
  // store.pushPayload({ bootstrap });
  [
    'component',
    'controller',
    'route',
    'adapter'
  ].forEach((type) => {
    appInstance.inject(type, 'currentUser', 'service:current-user');
    appInstance.inject(type, 'currentAccount', 'service:current-account');
    // appInstance.inject(type, 'currentPortal', 'service:current-portal');
    appInstance.inject(type, 'intl', 'service:intl');
  });
}

export default {
  name: 'bootstrap',
  after: 'custom-ember-onerror',
  initialize
};
