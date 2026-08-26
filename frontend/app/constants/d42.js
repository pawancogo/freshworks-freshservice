import { DATA_SOURCE_IDS } from 'freshservice/constants/d42-constants';

/**
 * D42 API Constants
 */

// D42 API Endpoints
export const D42_API_ENDPOINTS = Object.freeze({
  CONFIG_ITEMS: 'itam/internal/config-items'
});

export const ENTITY_TYPE_MAP = Object.freeze({
  'devices': 'device_ids',
  'assets': 'asset_ids',
  'resources': 'resource_ids',
  'services': 'businessapp_ids'
});

// Category to model attribute mapping
export const D42_CATEGORY_TO_ATTR = Object.freeze({
	'Device': { attr: 'deviceIds', queryParam: 'devices' },
	'Asset': { attr: 'assetIds', queryParam: 'assets' },
	'Resource': { attr: 'resourceIds', queryParam: 'resources' },
	'Business Service': { attr: 'businessappIds', queryParam: 'businessapps' }
});

// Payload key to model attribute mapping (for form submissions)
export const D42_PAYLOAD_TO_ATTR_MAP = Object.freeze([
	{ payloadKey: 'device_ids', attrName: 'deviceIds' },
	{ payloadKey: 'asset_ids', attrName: 'assetIds' },
	{ payloadKey: 'resource_ids', attrName: 'resourceIds' },
	{ payloadKey: 'businessapp_ids', attrName: 'businessappIds' }
]);

export const getD42VendorAutocompleteUrl = (searchTerm) => {
  const baseUrl = 'itam/vendor/autocomplete';
  // Build the advanced query string
  let advancedQuery = 'is_vendor="yes"';
  if (searchTerm) {
    // URL-encode the search term to handle = signs properly
    const encodedSearchTerm = encodeURIComponent(`"${searchTerm}"`);
    advancedQuery += `+AND+name+CONTAINS+(${encodedSearchTerm})`;
  }
  const pagination = 'page=1&paginate_by=30';

  return `${baseUrl}?advanced=${advancedQuery}&${pagination}`;
  
};

// D42 Software Search
export const D42_SOFTWARE_SEARCH_URL = '{host}/itam/software/autocomplete?software_type=managed';

// D42 Device List API
export const D42_FULFILL_DEVICE_LIST_URL = 'itam/2.0/devices';

// D42 Device URL
export const getD42DeviceUrl = (deviceId) => `/itam/core/device/${deviceId}`;

// ITILDesk fulfillment endpoints (not D42 APIs, but used for D42 fulfillment)
export const D42_FULFILL_SOFTWARE_URL = 'tickets/fulfill-software';
export const D42_FULFILL_DEVICE_URL = 'tickets/fulfill-device';

export const buildD42Query = (searchTerm, dataSource, conditions) => {
  let nameKey = dataSource === DATA_SOURCE_IDS.RESOURCES ? 'resource_name' : 'name';
  let d42Query = `${nameKey} CONTAINS ("${searchTerm}")`;
  conditions.forEach(rule => {
    var newRule = ' AND ';
    switch(rule.operator) {
      case 'is':
        newRule += `${rule.name} = ${rule.value}`;
        break;
    }
    d42Query += newRule;
  });

  return d42Query;
}

export const HARDCODED_ASSET_STATES = {
  states: [
    { id: 1, name: "in_use", need_translation: true },
    { id: 2, name: "missing", need_translation: true },
    { id: 3, name: "in_transit", need_translation: true },
    { id: 4, name: "in_stock", need_translation: true },
    { id: 5, name: "retired", need_translation: true },
    { id: 6, name: "reserved", need_translation: true }
  ]
};