import { EMBER_ROUTES } from '../ember-route';
import { MODULE_CONFIG as DEFAULT_MODULE_CONFIG } from './asset-list-view';


const CLOUD_ASSET_REF_ID = 110000000000000;

const MODULE_CONFIG = {
    ...DEFAULT_MODULE_CONFIG,
    module: 'cloud',
    rootModule: 'asset',
    moduleUrlNameSpace: 'cloud-assets',
    moduleLabel: 'fs.modules.cloud_assets',
    moduleLabelSingular: 'fs.modules.cloud_asset',
    moduleViewModel: 'cloud-view-filter',
    learnSyncLink: 'https://support.freshservice.com/en/support/solutions/articles/50000004733-get-started-with-freshservice-cloud-management',
    viewIndexRoute: EMBER_ROUTES.cloudAssets.view.index.name,
    viewRoute: EMBER_ROUTES.cloudAssets.view.show.name,
    IMG_URL: {
        EMPTY_ASSET: '/a/assets/images/empty-states/empty-cloud-list.svg',
        EMPTY_SEARCH_RESULT: '/a/assets/images/empty-states/empty-asset-search-result.svg',
    },
    skipSavedViews: ['deleted', 'last_30_days', 'all'],
    ADMIN_PAGE: 'admin.cloud-management.index',
    API: {
        ...DEFAULT_MODULE_CONFIG.API,
        exportFieldsURL: 'cloud-assets-export',
    }
}

const CLOUD_API_CONFIG = {
    LIST_VIEW: {
        INCLUDE_TYPE_FIELDS: true,
        URL_NAMESPACE: 'cloud-assets'
    }
};

const BULK_OPTIONS_API_CONFIG = {
    BULK_DELETE: 'bulk-destroy'
};

const TAKE_ACTION_ERROR_TYPES = {
    PERMISSION: 'access_denied',
    REMOVED: 'catalog_items',
}

const MKP_AWS_DISCOVERY_APP_CONFIG = {
    staging: { appId: 26518 },
    production: { appId: 309085 } 
};

export { 
    MODULE_CONFIG,
    CLOUD_ASSET_REF_ID,
    CLOUD_API_CONFIG,
    TAKE_ACTION_ERROR_TYPES,
    BULK_OPTIONS_API_CONFIG,
    MKP_AWS_DISCOVERY_APP_CONFIG
}
