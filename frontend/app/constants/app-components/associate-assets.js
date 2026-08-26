const DEFAULT_PER_PAGE = 30;
const FIRST_PAGE = 1;
const PAGINATION_ROUNDED_COUNT = 4;
const MAX_ASSOCIATIONS = 100;

const ALL_ASSET_FILTER = (intl) => {
    return [{
        id: "all",
        label: intl.t('fs.assets.associate_assets.all_assets')
    }];
};

const MIN_SEACH_LEN = 2;
const ASSET_TYPE_FIELD_PER_PAGE = 1000;

const ASSET_ASSOCIATION_EVENT_NAMESPACE = 'assetAssociation';

const ASSET_LIST_URLS = {
    ALL_ASSETS_URL: `assets?page={page}`,
    REQ_ASSETS_URL: `assets?page={page}&requester_id={requesterId}&`,
    ASSET_TYPE_ASSETS_URL: `assets?page={page}&ci_type_id={ciTypeId}`
}

const SERVICE_DEFAULT_FIELDS = ['name', 'ci_type_name', 'agent_name', 'impact', 'group_name'];

const ASSET_TABLE_CONFIG = {
    module: 'asset-association',
    columnCustomizer: {
        skipHeaders: {}
    },
    perPage: 30,
    maxColSelection: 10
};

export {
    ASSET_LIST_URLS,
    ASSET_TABLE_CONFIG,
    DEFAULT_PER_PAGE,
    MIN_SEACH_LEN,
    FIRST_PAGE,
    ASSET_TYPE_FIELD_PER_PAGE,
    PAGINATION_ROUNDED_COUNT,
    MAX_ASSOCIATIONS,
    ASSET_ASSOCIATION_EVENT_NAMESPACE,
    ALL_ASSET_FILTER,
    SERVICE_DEFAULT_FIELDS
}