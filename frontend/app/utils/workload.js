import moment from 'moment';
import ArrayProxy from '@ember/array/proxy';
import WorkloadAssignment from 'freshservice/Class/WorkloadAssignment';

import { isEmpty } from '@ember/utils'
import { A, isArray } from '@ember/array';
import { underscore } from '@ember/string';
import { ENTITY_TYPE } from 'freshservice/constants/workload';
import { DATE_CHOICES } from 'freshservice/constants/module-view';
import { ITIL_CHANGE_FILTERS } from 'freshservice/constants/work-calender';


const CHANGE_CUSTOM_FIELD_TABLE_PREFIX = 'itil_change_cust_fields';
const CHANGE_CUSTOM_ADDITIONAL_DATA_PREFIX = 'itil_change_additional_data';
const EMBER_CUSTOM_FIELD_PREFIX = 'cf_';
const CHANGE_WINDOW_KEYS = {
	plannedStartDate: 'start',
	plannedEndDate: 'end',
	title: 'subject'
}

/**
	 * method to transform response to a unified object WorkloadAssignment type
	 * @param {Array} datas - list of data to be transformed
	 * @param {String} entityName - name of entity for transforming
	 * @param {Object} mappingKeys - object of mapping keys for the workload-assignment
	 * @returns {Array} - list of transformed WorkloadAssignment type
	 */
const transformToWorkloadAssignment = (datas, entityName, mappingKeys = {}, storeData) => {
	const mapData = (data) => {
		const getKey = (key) => {
			const mappedKey = mappingKeys[key] || key;
			return storeData ? mappedKey : normalizeKey(mappedKey);
		};

		return new WorkloadAssignment({
			entityName,
			id: data[getKey('id')],
			title: data[getKey('title')],
			displayId: data[getKey('displayId')],
			isEditable: data[getKey('isEditable')],
			humanDisplayId: data[getKey('humanDisplayId')],
			plannedStartDate: data[getKey('plannedStartDate')],
			plannedEndDate: data[getKey('plannedEndDate')],
			plannedEffort: data[getKey('plannedEffort')],
			dueBy: data[getKey('dueBy')],
			workspaceId: data[getKey('workspaceId')],
		});
	};

	return datas.map(mapData);
};

/**
	 * method to normalize the key for object
	 * @param {string} key - key to be normalize
	 * @returns { string }
	 */
const normalizeKey = (key) => {
	return underscore(key);
}

/**
	 * method to resolve the respose as array proxy
	 * @param {object} response - api response
	 * @param {*} dataKey - key where the list data
	 * @returns { ArrayProxy }
	 */
const resolveResponseWithArrayProxy = (response, dataKey) => {
	let meta = {};
	if (isEmpty(response?.meta)) {
		Object.keys(response).forEach((key) => {
			if (key !== dataKey) {
				meta[key] = response[key]
			}
		});
	} else {
		meta = response.meta;
	}

	let arrayProxyHash = {
		content: A(response[dataKey]),
		meta
	}
	ITIL_CHANGE_FILTERS.forEach(changeModule => {
		if (changeModule in response) {
			arrayProxyHash[changeModule] = transformToWorkloadAssignment(response[changeModule], changeModule, CHANGE_WINDOW_KEYS);
		}
	})
	return ArrayProxy.create(arrayProxyHash);
}

const canAccessProjectsTask = (currentAccountService, currentUserService) => {
	return currentAccountService.hasFeature('fr_project') && (
		currentUserService.hasAbility('view_projects') ||
		currentUserService.hasAbility('manage_all_projects') ||
		currentUserService.hasAbility('work_on_projects') ||
		currentUserService.hasAbility('manage_own_projects'));
}

const getEntityTypes = (currentAccountService, currentUserService, intlService) => {
	let allTypes = [{
		label: intlService.t('fs.modules.tasks'),
		value: ENTITY_TYPE.IT_TASK,
		hasAccess: true,
	},
	{
		label: intlService.t('fs.workload.entity_types.project_tasks'),
		value: ENTITY_TYPE.PROJECT_TASK,
		hasAccess: canAccessProjectsTask(currentAccountService, currentUserService),
	},
	{
		label: intlService.t('fs.modules.changes'),
		value: ENTITY_TYPE.CHANGE,
		hasAccess: currentAccountService.hasFeature('itil_modules') && currentUserService.hasAbility('view_changes'),
	},
	{
		label: intlService.t('fs.modules.problems'),
		value: ENTITY_TYPE.PROBLEM,
		hasAccess: currentAccountService.hasFeature('itil_modules') && currentUserService.hasAbility('view_problems'),
	},
	{
		label: intlService.t('fs.modules.releases'),
		value: ENTITY_TYPE.RELEASE,
		hasAccess: currentAccountService.hasFeature('itil_modules') && currentUserService.hasAbility('view_releases'),
	},
	{
		label: intlService.t('fs.modules.Tickets'),
		value: ENTITY_TYPE.TICKET,
		hasAccess: currentUserService.hasAbility('manage_tickets'),
	}];
	return allTypes.filter((type) => type.hasAccess);
}

const transformLegacyQueryHash = (legacyQueryHash, accountId, moment) => {
	legacyQueryHash = JSON.parse(legacyQueryHash);
	let permittedDateValues = DATE_CHOICES.map(data => data.id);
	legacyQueryHash = legacyQueryHash.map(query => {
		if (query.operator === 'is_in' && !isArray(query.value)) {
			query.value = query.value.split(',');
		}
		if (query.condition.includes(CHANGE_CUSTOM_FIELD_TABLE_PREFIX) || query.condition.includes(CHANGE_CUSTOM_ADDITIONAL_DATA_PREFIX)) {
			query.condition = EMBER_CUSTOM_FIELD_PREFIX + query.ff_name.replace(`_${accountId}`, '');
		}
		if (query.operator === 'is_greater_than' && !permittedDateValues.includes(query.value)) {
			let [from, to] = query.value.split('-');
			const convertDateToISO = (date) => {
				return moment.moment(date).toISOString();
			}
			query.value = { from: convertDateToISO(from), to: convertDateToISO(to) };
		}
		if (query.condition === 'owner_id') {
			query.condition = 'responder_id';
		}
		return query;
	})
	return legacyQueryHash;
}

const transformEmberQueryHash = (_emberQueryHash, moment, hasAdvancedFiltersFeature) => {
	let permittedDateValues = DATE_CHOICES.map((data) => data.id);
	const convertDateToISO = (date) => moment.moment(date).toISOString();
	let emberQueryHash = JSON.parse(_emberQueryHash);
	
	emberQueryHash = emberQueryHash.map((query) => {
		if (query.operator === 'is' && !isArray(query.value)) {
			query.value = [query.value];
		}
		if (query.operator === 'is_greater_than' && !permittedDateValues.includes(query.value)) {
			let {from, to} = query.value;
			query.value = { from: convertDateToISO(from), to: convertDateToISO(to) };
		}
		if (query.condition === 'agent_id' && !hasAdvancedFiltersFeature) {//new api(change list) works with agent_id itself
			query.condition = 'responder_id';
		}
		return query;
	});

	return emberQueryHash;
}

const transformEmberQueryHashWithAdvFilters = (_emberQueryHash, _emberAdvQueryHash, moment) => {
	if(_emberQueryHash) {
		return transformEmberQueryHash(_emberQueryHash, moment, true);
	} else {
		return JSON.parse(_emberAdvQueryHash);
	}
}

const generateUTCOffset = (timezone) => {
	let offset = moment().tz(timezone).format('Z z');
	offset = offset && offset.split(' ');
	[offset[0], offset[1]] = ['GMT', offset[0]];
	offset[1] = offset[1].replace('+', '+ ').replace('-', '- ');
	return offset.join(' ');
}

const constructBulkAssignmentPayload = (assignmentInfo) => {
	let { group, agent, ids } = assignmentInfo;
	let payloadHash = { ids };
	if (group && group.id) {
		payloadHash['group_id'] = +group.id;
	}
	payloadHash['owner_id'] = +agent.id;
	return payloadHash;
}

export {
	transformToWorkloadAssignment,
	resolveResponseWithArrayProxy,
	canAccessProjectsTask,
	getEntityTypes,
	transformLegacyQueryHash,
	generateUTCOffset,
	constructBulkAssignmentPayload,
	transformEmberQueryHashWithAdvFilters
};
