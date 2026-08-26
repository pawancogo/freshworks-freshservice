import { COMPONENT_TYPES, SERVICE_STATUS_NAMES  } from 'freshservice/constants/admin/status-page/common';

/**
 * Returns Impacted Services Configuration State
 * @param { Array } impactedServices
 * @param { Array } statusServices -> statusServices of the impacted services
 * @param {Boolean} canConfigureStatusPage
 */

const getImpactedServiceState = (
	impactedServices,
	statusServices,
	canConfigureStatusPage,
	messageConfig
) => {
	if (!impactedServices.length) {
		return messageConfig.NO_IMPACTED_SERVICES;
	} else if (!statusServices.length) {
		if (canConfigureStatusPage) {
			return messageConfig.IMPACTED_SERVICES_NOT_CONFIGURED_WITH_SP_WITH_PERM;
		} else {
			return messageConfig.IMPACTED_SERVICES_NOT_CONFIGURED_WITH_SP_WITHOUT_PERM;
		}
	} else if (
		impactedServices.length === getTotalStatusServicesLength(statusServices)
	) {
		return messageConfig.NOT_DISPLAY_BANNER_FOR_SERVICES;
	} else {
		if (canConfigureStatusPage) {
			return messageConfig.IMPACTED_SERVICES_SOME_CONFIGURED_WITH_SP_WITH_PERM;
		} else {
			return messageConfig.IMPACTED_SERVICES_SOME_CONFIGURED_WITH_SP_WITHOUT_PERM;
		}
	}
};

const getTotalStatusServicesLength = (statusServices) => {
	let totalLength = 0;

	const updateLength = (service) => {
		if (service.typeId === COMPONENT_TYPES.SERVICE) {
			totalLength += 1;
		} else {
			service.impactedComponents?.forEach(updateLength);
		}
	};
	statusServices.forEach(updateLength);
	return totalLength;
};

/**
 * Maps major incident type to impacted Service status
 * @param {String} type - The major incident type
 * @returns {String} - The impacted Service status
 */
const mapMajorIncidentTypeToSPServiceStatus = (type) => {
	if (!type) return SERVICE_STATUS_NAMES.PARTIAL_OUTAGE;

	const normalized = type.toLowerCase().replace(/[\s\-_]+/g, '');
	
	const typeMap = {
		fulloutage: SERVICE_STATUS_NAMES.MAJOR_OUTAGE,
		partialoutage: SERVICE_STATUS_NAMES.PARTIAL_OUTAGE,
		performancedegradation: SERVICE_STATUS_NAMES.PERFORMANCE_DEGRADED,
	};

	// Direct match from our predefined map
	if (typeMap[normalized]) {
		return typeMap[normalized];
	}

	// Try matching against SERVICE_STATUS_NAMES keys (normalized)
	const matchedKey = Object.keys(SERVICE_STATUS_NAMES).find(
		key => key.toLowerCase().replace(/[\s\-_]+/g, '') === normalized
	);

	return matchedKey
		? SERVICE_STATUS_NAMES[matchedKey]
		: SERVICE_STATUS_NAMES.PARTIAL_OUTAGE;
};

export { getImpactedServiceState, mapMajorIncidentTypeToSPServiceStatus };
