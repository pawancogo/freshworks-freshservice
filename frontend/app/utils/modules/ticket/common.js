import { isPresent } from '@ember/utils';
import { StringUtils, ARRAY_UTILS } from 'freshservice/utils/common';

function handleRequesterField(data) {
	if(StringUtils.isString(data)) {
		// for new requester allow added string
		return { details: data };
	} else if(isPresent(data?.id) && isPresent(data?.email)) {
		// for existing requester use email if present and ignore if phone/mobile present
		// user_id can be used to fetch department etc, but will be ignored by serializers or validators
		return { details: data.details, user_id: data.id };
	}

	return data;
}

// Used in frontend/app/components/module-tickets/common/delete/component.js
/**
 * Generates a request URL based on the provided parameters.
 * @param {boolean} isArchived - Indicates whether the ticket is archived.
 * @param {Array} displayIds - An array of display IDs.
 * @param {Object} params - Additional parameters for the request.
 * @param {boolean} includeParams - Indicates whether to include the parameters in the URL.
 * @returns {string} The generated request URL.
 */
function generateTktDeleteUrl(isArchived = false, displayIds = [], params = {}, includeParams = false) {
	const baseUrl = isArchived ? 'tickets/delete_forever' : `tickets/${displayIds[0]}`;
	const searchParamsObj = {};
	if(isArchived) {
		searchParamsObj.ids = displayIds[0];
		searchParamsObj.archived = true;
	}
	if (includeParams && params.isExcludeChildIncidents) {
		searchParamsObj.isExcludeChildIncidents = true;
	}
	const searchParams = new URLSearchParams(searchParamsObj);

	return searchParams.size ? `${baseUrl}?${searchParams.toString()}`: baseUrl;
}

function filterPrivilegedAgentsFromGroups(agents, privilegedWorkspaces) {
	return agents.filter(agent => {
		return Boolean(ARRAY_UTILS.intersection(agent.workspaceIds, Array.isArray(privilegedWorkspaces) ? privilegedWorkspaces : [privilegedWorkspaces]).length);
	});
}

export {
	handleRequesterField,
	generateTktDeleteUrl,
	filterPrivilegedAgentsFromGroups
}
