import { A } from '@ember/array';
import { D42_CATEGORY_TO_ATTR, D42_PAYLOAD_TO_ATTR_MAP, D42_API_ENDPOINTS } from 'freshservice/constants/d42';

// Category mapping for D42 CI types (matches Rails: item_type_name.to_s.singularize.humanize)
const D42_CATEGORY_MAP = Object.freeze({
	'assets': 'Asset',
	'devices': 'Device',
	'resources': 'Resource',
	'business_services': 'Business Service',
	'businessapps': 'Business Service'
});

// CI type mapping for API responses
const D42_CI_TYPE_MAPPING = Object.freeze([
	{ apiKey: 'assets', idField: 'asset_id', nameField: 'name' },
	{ apiKey: 'devices', idField: 'device_id', nameField: 'name' },
	{ apiKey: 'resources', idField: 'id', nameField: 'resource_name' },
	{ apiKey: 'businessapps', idField: 'businessapp_id', nameField: 'name' }
]);

/**
 * Transforms D42 API response to AssetCard format
 * Preserves all original API fields for later use
 * @param {Object} response - D42 API response
 * @returns {Array} Transformed assets with all original fields preserved
 */
export function transformD42Response(response) {
	const assets = A([]);
	
	D42_CI_TYPE_MAPPING.forEach(({ apiKey, idField, nameField }) => {
		const items = response[apiKey] || [];
		const category = D42_CATEGORY_MAP[apiKey];
		items.forEach(item => {
			const id = item[idField];
			const name = item[nameField];
			
			if (id && name) {
				assets.pushObject({
					...item, // Preserve all original fields
					id,
					asset_id: id,
					name,
					item_name: name,
					item_id: id,
					category,
					apiKey, // Preserve original API key for grouping
					item_department_name: item.department_name || null,
					item_location_name: item.location_name || null,
					item_user_name: item.user_name || item.user?.name || '',
					user: { name: item.user_name || item.user?.name || '' },
					used_by: item.user_name || item.user?.name || ''
				});
			}
		});
	});

	return assets;
}

/**
 * Merges new IDs with existing IDs (avoids duplicates)
 * Uses Set for O(n) performance instead of O(n²)
 * 
 * @param {Array} existingIds - Existing ID array
 * @param {Array} newIds - New IDs to merge
 * @returns {Array} Merged Ember Array without duplicates
 */
export function mergeD42Ids(existingIds = [], newIds = []) {
	const merged = [...new Set([...(existingIds || []), ...(newIds || [])])];
	return A(merged.filter(id => id != null));
}

/**
 * Transform associatedAssets to D42 selected records format
 * @param {Array} associatedAssets - Array of associated assets with category and id
 * @returns {Object} {devices: [], assets: [], resources: [], services: []}
 */
export function transformToD42SelectedRecords(associatedAssets) {
	// Build categoryToKeyMap from D42_CATEGORY_TO_ATTR
	// Map "Business Service" category to "services" key (not "businessapps")
	const categoryToKeyMap = Object.keys(D42_CATEGORY_TO_ATTR).reduce((map, category) => {
		const queryParam = D42_CATEGORY_TO_ATTR[category].queryParam;
		// Map businessapps to services for the selectedRecords format
		const key = queryParam === 'businessapps' ? 'services' : queryParam;
		map[category] = key;
		return map;
	}, {});

	return (associatedAssets || []).reduce((acc, asset) => {
		const key = categoryToKeyMap[asset.category];
		if (key && asset.id && acc[key]) {
			acc[key].push(asset.id);
		}
		return acc;
	}, {
		devices: [],
		assets: [],
		resources: [],
		services: []
	});
}

/**
 * Extract only IDs from associatedCisAndServicesIds object
 * Handles both cases: when items are already IDs or when they are objects with ID fields
 * @param {Object} associatedCisAndServicesIds - Object with arrays: {devices: [], assets: [], resources: [], services: []}
 * @returns {Object} {devices: [id1, id2], assets: [id3], resources: [id4], services: [id5]}
 */
export function extractIdsFromAssociatedCisAndServicesIds(associatedCisAndServicesIds) {
	if (!associatedCisAndServicesIds || typeof associatedCisAndServicesIds !== 'object') {
		return {
			devices: [],
			assets: [],
			resources: [],
			services: []
		};
	}

	const extractId = (item) => {
		// If already an ID (primitive), return it
		if (typeof item === 'string' || typeof item === 'number') {
			return item;
		}
		// If it's an object, extract ID from various possible fields
		return item.device_id || item.asset_id || item.businessapp_id || item.id || item.item_id || null;
	};

	return {
		devices: A((associatedCisAndServicesIds.devices || []).map(extractId).filter(Boolean)),
		assets: A((associatedCisAndServicesIds.assets || []).map(extractId).filter(Boolean)),
		resources: A((associatedCisAndServicesIds.resources || []).map(extractId).filter(Boolean)),
		services: A((associatedCisAndServicesIds.services || associatedCisAndServicesIds.business_services || []).map(extractId).filter(Boolean))
	};
}

/**
 * Transform assets array to parent model format (for modelSchema.associatedCisAndServicesIds)
 * Groups assets by their apiKey and converts businessapps to business_services
 * @param {Array} assets - Array of assets from transformD42Response (with apiKey field)
 * @returns {Object} {devices: [{...}], assets: [{...}], resources: [{...}], business_services: [{...}]}
 */
export function transformAssetsToModelFormat(assets) {
	if (!assets || !Array.isArray(assets)) {
		return {
			devices: [],
			assets: [],
			resources: [],
			business_services: []
		};
	}

	// Group assets by apiKey
	const grouped = assets.reduce((acc, asset) => {
		const apiKey = asset.apiKey;
		if (!apiKey) return acc;
		
		// Map businessapps to business_services for model format
		const key = apiKey === 'businessapps' ? 'business_services' : apiKey;
		
		if (!acc[key]) {
			acc[key] = [];
		}
		acc[key].push(asset);
		return acc;
	}, {});

	return {
		devices: A(grouped.devices || []),
		assets: A(grouped.assets || []),
		resources: A(grouped.resources || []),
		business_services: A(grouped.business_services || [])
	};
}

/**
 * Transform associatedAssets to parent model format with full objects (for modelSchema.associatedCisAndServicesIds)
 * Uses business_services instead of services to match backend/API format
 * Returns full asset objects with all properties
 * @param {Array} associatedAssets - Array of associated assets with category and id
 * @returns {Object} {devices: [{...}], assets: [{...}], resources: [{...}], business_services: [{...}]}
 */
export function transformToD42ModelFormatWithObjects(associatedAssets) {
	// Build categoryToKeyMap from D42_CATEGORY_TO_ATTR
	// Map "Business Service" category to "business_services" key (for parent model)
	const categoryToKeyMap = Object.keys(D42_CATEGORY_TO_ATTR).reduce((map, category) => {
		const queryParam = D42_CATEGORY_TO_ATTR[category].queryParam;
		// Map businessapps to business_services for the model format
		const key = queryParam === 'businessapps' ? 'business_services' : queryParam;
		map[category] = key;
		return map;
	}, {});

	return (associatedAssets || []).reduce((acc, asset) => {
		const key = categoryToKeyMap[asset.category];
		if (key && asset.id && acc[key]) {
			// Push the full asset object instead of just the ID
			acc[key].push(asset);
		}
		return acc;
	}, {
		devices: [],
		assets: [],
		resources: [],
		business_services: []
	});
}

/**
 * Builds query parameters from params object for D42 config items API
 * @param {Object} params - Object containing CI IDs (can be in multiple formats:
 *   - {device_ids: [], asset_ids: [], ...} (snake_case arrays)
 *   - {deviceIds: [], assetIds: [], ...} (camelCase arrays)
 *   - {associated_cis_and_services_ids: {devices: [], assets: [], ...}} (grouped format)
 * @returns {Array<string>} Array of query parameter strings
 */
function buildD42QueryParams(params) {
	// Handle associated_cis_and_services_ids format (from API/templates)
	if (params.associated_cis_and_services_ids || params.associatedCisAndServicesIds) {
		const cisIds = params.associated_cis_and_services_ids || params.associatedCisAndServicesIds;
		const idsOnly = extractIdsFromAssociatedCisAndServicesIds(cisIds);
		params = {
			device_ids: idsOnly.devices.toArray(),
			asset_ids: idsOnly.assets.toArray(),
			resource_ids: idsOnly.resources.toArray(),
			businessapp_ids: idsOnly.services.toArray()
		};
	}
	
	// Build query param mapping from D42_CATEGORY_TO_ATTR
	// Maps attribute names to their query params
	const attrToQueryParam = {};
	Object.values(D42_CATEGORY_TO_ATTR).forEach(({ attr, queryParam }) => {
		attrToQueryParam[attr] = queryParam;
	});
	
	return D42_PAYLOAD_TO_ATTR_MAP
		.map(({ payloadKey, attrName }) => {
			// Try payload key first, then attribute name
			const ids = params[payloadKey] || params[attrName];
			// Get query param from D42_CATEGORY_TO_ATTR using attribute name
			const queryParam = attrToQueryParam[attrName];
			
			return (ids?.length && queryParam) ? `${queryParam}=${ids.join(',')}` : null;
		})
		.filter(Boolean); // Remove null entries
}

/**
 * Fetches D42 configuration item details
 * @param {Object} fetchService - Ember fetch service instance
 * @param {Object} params - Object containing CI IDs (device_ids, asset_ids, resource_ids, businessapp_ids)
 * @returns {Promise<Object|null>} Raw API response or null if no params
 */
export async function fetchD42ConfigItems(fetchService, params) {
	const queryParams = buildD42QueryParams(params);
	
	if (!queryParams.length) {
		return null;
	}

	const apiUrl = `${D42_API_ENDPOINTS.CONFIG_ITEMS}?${queryParams.join('&')}`;
	return fetchService.request(apiUrl);
}

