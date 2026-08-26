
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';

const MODULE_CONFIG = {
	module: 'service',
	moduleCapitalized: 'Services',
	modulePlural: 'services',
	modulePluralCapitalized: 'Services',
	columnCustomizer: {
		skipHeaders: { display_id: 'service_name' }
	},
	viewIndexRoute: EMBER_ROUTES.services.view.index.name,
	viewRoute: EMBER_ROUTES.services.view.show.name,
	queryParams: ['page', 'order_by', 'order_type', 'query_hash', 'search'],
	interfacePrefCacheKey: 'services/list/interface',
	defaultView: 'all',
	moduleViewModel: 'services-filter',
	filterUnSupportedViews: [],
	queryHashKey: 'servicesListQueryHash',
	viewIdKey: 'view',
	selectedViewIdKey: 'servicesListSelectedView'
}

export {
	MODULE_CONFIG
};
