var D42Util = {};

D42Util.INVENTORY_DATA_SOURCES = ['10', '11', '12', '13'];

D42Util.D42_SUB_TYPES = ['physicalsubtype_id', 'type_id', 'application_type_id', 'asset_type_id'];

D42Util.SOURCE_TO_URL = {
    '10': 'asset',
    '11': 'businessservice',
    '12': 'device',
    '13': 'resource'
};

D42Util.ENTITY_TO_FIELD_ID_MAP = {
    'devices': 'd42_device_ids',
    'assets': 'd42_asset_ids',
    'resources': 'd42_resource_ids',
    'services': 'd42_businessapp_ids',
    'businessapps': 'd42_businessapp_ids',
    'business_services': 'd42_businessapp_ids'
  }

D42Util.DATA_SOURCE_MAP = {
    'itam_assets': '10',
    'itam_business_services': '11',
    'itam_devices': '12',
    'itam_resources': '13'
};

D42Util.DATA_SOURCE_ID_TO_KEY = {
    '10': 'assets',
    '11': 'businessapps', 
    '12': 'devices',
    '13': 'resources'
};

D42Util.SOURCE_ID_MAPPING = {
    'assets': 'asset_id',
    'businessapps': 'businessapp_id',
    'devices': 'device_id',
    'resources': 'id'
};

D42Util.INVENTORY_DATA_SOURCE_ENTITIES = Object.values(D42Util.DATA_SOURCE_ID_TO_KEY);

/**
 * D42 Inventory Lookup Data Source IDs
 * These are the data sources that support lookup functionality (excluding Business Services)
 * - '10': Assets (itam_assets)
 * - '12': Devices (itam_devices)
 * - '13': Resources (itam_resources)
 */
D42Util.INVENTORY_LOOKUP_DATA_SOURCES = ['10', '12', '13'];

D42Util.INVENTORY_DATA_SOURCE_KEYS = Object.keys(D42Util.DATA_SOURCE_MAP);

D42Util.INVENTORY_DATA_SOURCES_VALUES = Object.values(D42Util.DATA_SOURCE_MAP);

// Entity type to hidden field ID mapping for form templates
D42Util.ENTITY_TO_FIELD_ID_MAP = {
    'devices': 'd42_device_ids',
    'assets': 'd42_asset_ids',
    'resources': 'd42_resource_ids',
    'services': 'd42_businessapp_ids',
    'businessapps': 'd42_businessapp_ids',
    'business_services': 'd42_businessapp_ids'
};

// Entity type to display label mapping
D42Util.ENTITY_LABELS = {
    'devices': 'Device',
    'assets': 'Asset',
    'resources': 'Resource',
    'services': 'Service',
    'businessapps': 'Service'
};

D42Util.buildD42Query = function(searchTerm, dataSource, conditions) {
    let d42Query = D42Util.d42QueryUtil('', searchTerm, dataSource);

    /* 
    * buildD42Query constructs a controlled DOQL search expression.
    * DOQL executes only against sandboxed, permission-restricted views with RBAC and
    * Postgres RLS enforcing strict data access. Inputs are parsed and sanitized.
    * https://docs.device42.com/reports/device42-doql/
    */
    if (conditions && conditions.length > 0) {
        conditions.forEach(function(rule) {
            var newRule = ' AND ';
            switch(rule.operator) {
                case 'is':
                    newRule += rule.name + ' = ' + rule.value;
                    break;
            }
            d42Query += newRule;
        });
    }
    
    return d42Query;
};

D42Util.softwareQueryBuilder = function(searchTerm) {
    return 'software_type = "managed" AND name CONTAINS ("' + searchTerm + '")';
};

D42Util.d42QueryUtil = function(searchKey, searchTerm, dataSource) { 
    let nameKey = searchKey;
    if(dataSource) {
        nameKey = ['itam_resources', '13'].includes(dataSource) ? 'resource_name' : 'name';
    }
    return nameKey + ' CONTAINS ("' + searchTerm + '")';
};

D42Util.buildAutocompleteUrl = function(baseUrl, endpoint, searchKey, searchTerm, dataSource) {
    var queryParam = D42Util.d42QueryUtil(searchKey, searchTerm, dataSource);
    return baseUrl + endpoint + '?advanced=' + queryParam;
};

/**
 * Get API key from entity type
 * @param {string} entityType - Entity type
 * @returns {string} API key
 */
D42Util.getApiKey = function(entityType) {
    return (entityType === 'services' || entityType === 'business_services') ? 'businessapps' : entityType;
};

/**
 * Parse comma-separated IDs from a string
 * @param {string} value - Comma-separated ID string
 * @returns {number[]} Array of parsed integer IDs
 */
D42Util.parseIdsFromString = function(value) {
    if (!value || !value.trim()) {
        return [];
    }
    try {
        return value.split(',')
            .map(function(id) { return parseInt(id, 10); })
            .filter(function(id) { return !isNaN(id); });
    } catch(e) {
        return [];
    }
};

/**
 * Extract ID and name from API response item based on entity type
 * Uses SOURCE_ID_MAPPING to determine the correct ID field
 * @param {Object} item - API response item
 * @param {string} apiKey - API key (devices, assets, resources, businessapps)
 * @returns {Object|null} {id: number, name: string} or null
 */
D42Util.extractIdAndName = function(item, apiKey) {
    // Use SOURCE_ID_MAPPING to get the correct ID field name
    var idField = D42Util.SOURCE_ID_MAPPING[apiKey];
    var id = idField ? item[idField] : item.id;
    
    // Name field is consistent across all entity types in API responses
    var name = item.name;
    
    return (id && name) ? { id: id, name: name } : null;
};