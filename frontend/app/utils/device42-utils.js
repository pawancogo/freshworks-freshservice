/**
 * Utility functions for Device42 API interactions
 */

import { D42_FULFILL_DEVICE_LIST_URL } from 'freshservice/constants/d42';
import { TOASTR_TIMEOUT } from 'freshservice/constants/common/details/tabs/assets';

/**
 * Fetches data from all three Device42 APIs with graceful error handling using Promise.allSettled
 * @param {Object} fetchService - The fetch service instance
 * @param {string} searchTerm - Optional search term for filtering results
 * @returns {Promise<Object>} Object containing hardwareModels, partModels, and software arrays
 */
export async function fetchAllDevice42Data(fetchService, searchTerm = '') {
	// Build URLs with optional search term
	const hardwareUrl = searchTerm 
		? `itam/hardware/autocomplete?advanced=name+CONTAINS+("${searchTerm}")&page=1&paginate_by=30`
		: 'itam/hardware/autocomplete?page=1&paginate_by=30';
		
	const partUrl = searchTerm
		? `itam/partmodel/autocomplete/?advanced=name+CONTAINS+("${searchTerm}")&page=1&paginate_by=30`
		: 'itam/partmodel/autocomplete?page=1&paginate_by=30';
		
	const softwareUrl = searchTerm
		? `itam/software/autocomplete?advanced=software_type+=+"managed"+AND+name+CONTAINS+("${searchTerm}")&page=1&paginate_by=30`
		: 'itam/software/autocomplete?page=1&paginate_by=30&software_type=managed';

	try {
		// Use Promise.allSettled for graceful failure handling
		const responses = await Promise.allSettled([
			fetchService.request(hardwareUrl),
			fetchService.request(partUrl),
			fetchService.request(softwareUrl)
		]);

		// Extract results with fallback to empty arrays for failed requests
		const hardwareResponse = responses[0].status === 'fulfilled' ? responses[0].value : { results: [] };
		const partResponse = responses[1].status === 'fulfilled' ? responses[1].value : { results: [] };
		const softwareResponse = responses[2].status === 'fulfilled' ? responses[2].value : { results: [] };

		// Log any failed requests for debugging
		responses.forEach((response, index) => {
			if (response.status === 'rejected') {
				const apiNames = ['Hardware', 'Part Model', 'Software'];
				console.warn(`Device42 ${apiNames[index]} API failed:`, response.reason);
			}
		});

		// Transform and return the results
		return {
			hardwareModels: transformResults(hardwareResponse.results),
			partModels: transformResults(partResponse.results),
			software: transformResults(softwareResponse.results)
		};

	} catch (error) {
		console.error('Error fetching Device42 data:', error);
		// Return empty arrays as fallback
		return {
			hardwareModels: [],
			partModels: [],
			software: []
		};
	}
}

/**
 * Transform API results to consistent format
 * @param {Array} results - Raw API results
 * @returns {Array} Transformed results
 */
export function transformResults(results) {
	return results ? results.map(item => ({
		id: item.id,
		value: item.text,
		description: item.text
	})) : [];
}

/**
 * Normalize Device42 response to match legacy Assets API format
 * This ensures the rest of the UI components work seamlessly with both APIs
 * 
 * Device42 API fields -> Legacy API fields:
 * - device_id -> id (used for selection, links, etc.)
 * - asset_no -> asset_tag (for display)
 * - Enriches department and location from provided maps
 * - All other Device42 fields are preserved as-is
 * 
 * @param {Object} device - The Device42 device object
 * @param {Object} departmentsMap - Map of department_id -> department object
 * @param {Object} locationsMap - Map of location_id -> location object
 * @returns {Object} Normalized device object matching legacy format
 */
export function normalizeDevice(device, departmentsMap = {}, locationsMap = {}) {
	return {
		...device,
		id: device.device_id || device.id,
		asset_tag: device.asset_no,
		department: departmentsMap[device.department_id] || device.department || {},
		location: locationsMap[device.location_id] || device.location || {},
	};
}

/**
 * Enriches and normalizes Device42 devices by fetching department and location data
 * Extracts unique IDs, fetches related data in parallel, and normalizes all devices
 * 
 * @param {Array} devices - Array of Device42 device objects
 * @param {Object} fetchService - The fetch service instance
 * @param {Object} flashMessages - Flash messages service (optional, for error handling)
 * @param {Object} intl - Internationalization service (optional, for error messages)
 * @returns {Promise<Array>} Array of normalized devices with enriched department/location data
 */
export async function enrichAndNormalizeDevices(devices, fetchService, flashMessages = null, intl = null) {
	if (!devices || devices.length === 0) {
		return [];
	}

	// Extract unique department and location IDs
	const unique = (arr, key) =>
		[...new Set(arr.flatMap(x => x[key] ?? []))];
	const departmentIds = unique(devices, "department_id");
	const locationIds = unique(devices, "location_id");

	// Fetch departments and locations in parallel
	let departmentsMap = {};
	let locationsMap = {};

	try {
		const [departmentsData, locationsData] = await Promise.all([
			departmentIds.length 
				? fetchService.request(`departments?ids=${departmentIds.join(',')}`)
				: Promise.resolve({ departments: [] }),
			locationIds.length
				? fetchService.request(`locations?ids=${locationIds.join(',')}`)
				: Promise.resolve({ locations: [] })
		]);

		// Create lookup maps for O(1) access
		departmentsMap = (departmentsData.departments || []).reduce((map, dept) => {
			map[dept.id] = dept;
			return map;
		}, {});

		locationsMap = (locationsData.locations || []).reduce((map, loc) => {
			map[loc.id] = loc;
			return map;
		}, {});
	} catch (error) {
		console.error('Error fetching departments or locations:', error);
		if (flashMessages && intl) {
			flashMessages.danger(intl.t('fs.errors.something_went_wrong'), { timeout: TOASTR_TIMEOUT });
		}
	}

	// Normalize devices with enriched department and location data
	return devices.map(device => 
		normalizeDevice(device, departmentsMap, locationsMap)
	);
}

const D42_FILTER_KEY_MAP = {
	physicalsubtype_id: 'physicalsubtype_id',
	device_type_id: 'type_id',
	hardware_model_id: 'hardware.id'
};

export function getD42Filter(requestedItem) {
	const pair = getD42FilterKeyAndValue(requestedItem);
	return pair ? `${pair.urlKey}=${pair.value}` : null;
}

/** API path segment per URL filter key for fetching category name */
const D42_FILTER_ENDPOINT_MAP = {
	physicalsubtype_id: 'physical_subtypes',
	device_type_id: 'device_types',
	'hardware.id': 'hardwares'
};

export function getD42FilterKeyAndValue(requestedItem) {
	for (const [requestedItemKey, urlKey] of Object.entries(D42_FILTER_KEY_MAP)) {
		const value = requestedItem[requestedItemKey];
		if (value != null && value !== '') {
			return { urlKey, value: String(value) };
		}
	}
	return null;
}

export async function fetchD42FilterCategoryName(requestedItem, fetchService, intl) {
	const pair = getD42FilterKeyAndValue(requestedItem);
	if (!pair) return null;
	if(pair.urlKey === 'type_id') {
		switch(Number(pair.value)) {
			case 1:
				return intl.t('fs.d42.ci_type.options.unknown');
			case 2:
				return intl.t('fs.d42.ci_type.options.physical');
			case 3:
				return intl.t('fs.d42.ci_type.options.virtual');
			case 4:
				return intl.t('fs.d42.ci_type.options.cluster');
		}
	}
	const segment = D42_FILTER_ENDPOINT_MAP[pair.urlKey];
	if (!segment) return null;
	const url = `itam/2.0/${segment}/${pair.value}`;
	try {
		const data = await fetchService.request(url);
		return data?.name ?? null;
	} catch {
		return null;
	}
}

/**
 * Build Device42 fulfillment URL with optional filter
 * 
 * @param {Object} requestedItem - The requested item object (optional, for filter)
 * @param {Object} ticketModel - The ticket model (optional, for excluding associated devices)
 * @returns {string} Complete Device42 URL with filter if applicable
 */
export function buildD42FulfillmentUrl(requestedItem, ticketModel = null, searchTerm = null) {
	let url = D42_FULFILL_DEVICE_LIST_URL;
	
	const filterParts = ['state = "In Stock"'];

	if(searchTerm && searchTerm.length > 0) {
		filterParts.push(`name CONTAINS ("${searchTerm}")`);
	}
	
	// Add exclusion filter for associated devices from ticket
	if (ticketModel?.associatedCisAndServicesIds?.devices?.length > 0) {
		const deviceIds = ticketModel.associatedCisAndServicesIds.devices;
		filterParts.push(`id NOT IN (${deviceIds.join(', ')})`);
	}
	
	// Add filter from requested item
	const requestedItemFilter = getD42Filter(requestedItem);
	if (requestedItemFilter) {
		// Extract key=value from the filter (e.g., "type_id=2")
		filterParts.push(requestedItemFilter);
	}
	
	// Combine all filter parts with AND and add as single filter parameter
	if (filterParts.length > 0) {
		const combinedFilter = filterParts.join(' AND ');
		url += `?filter=${encodeURIComponent(combinedFilter)}`;
	}
	
	return url;
}

/**
 * Fetches software details from Device42 API
 * 
 * @param {number} applicationId - The application/software ID
 * @param {Object} fetchService - The fetch service instance
 * @param {Object} flashMessages - Flash messages service (optional, for error handling)
 * @param {Object} intl - Internationalization service (optional, for error messages)
 * @returns {Promise<Object|null>} Software details or null if not found
 */
export async function fetchD42SoftwareDetails(applicationId, fetchService, flashMessages = null, intl = null) {
	const params = new URLSearchParams({
		advanced: `id in (${applicationId})`
	});
	const url = `itam/software/autocomplete?${params.toString()}`;
	
	try {
		const response = await fetchService.request(url);
		
		// Device42 API returns results in 'results' array
		if (response?.results?.length) {
			return response.results[0];
		}
		return null;
	} catch (error) {
		console.error('Error fetching software details from Device42:', error);
		if (flashMessages && intl) {
			flashMessages.danger(intl.t('fs.errors.something_went_wrong'), { timeout: TOASTR_TIMEOUT });
		}
		return null;
	}
}