import { A } from '@ember/array';
import { typeOf } from '@ember/utils';
import { isArray } from '@ember/array';
import window from 'ember-window-mock';
import { isEmpty, isPresent } from '@ember/utils';
import { jsonStringify, OBJECT_UTILS, deepCloneNestedObject } from 'freshservice/utils/common';
import { isLocationsLookupField, modifyIncomingValueForChangeLocationsLookupField, modifyOutgoingValueForChangeLocationsLookupField } from 'freshservice/utils/locations-lookup-utils';
import { getFieldNameAlias, MODULE_VIEW_VISIBILITY, CONDITION_HASH_FOR_DEFAULT_FIELDS, AUTOCOMPLETE_FIELDS, MODULES_WITH_WS_AUTOCOMPLETE, FORMSERV_DATE_FIELD, WATCHER_FILTER_FIELDS, DEPARTMENT_FIELD_NAMES, IS_PROVIDED_FIELDS, WORKSPACE_AUTOCOMPLETE_FIELDS, MODULES_WITH_MULTI_WORKSPACE } from 'freshservice/constants/module-view';
import { LOOKUP_DATA_SOURCE_MAP, WORKSPACE_PRIMARY_FILTER, WORKSPACE_GLOBAL_FILTER } from 'freshservice/constants/common/form-field-configs/default';
import { CUSTOM_DATE_OPERATORS } from 'freshservice/constants/filter-fields-options';
import { shouldIncludeDataSourceForField } from 'freshservice/utils/workspace';

import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { ADV_FILTER_DEFAULT_FIELDS } from 'freshservice/constants/advanced-view-query-form';
import { isEnhancedNestedField  } from 'freshservice/utils/advanced-view-query-form';

// common to all list pages
const getQueryParams = (storage, queryHashKey, pageParamsKey, advancedQueryHashKey) => {
	let params = {};

	if(isPresent(storage[queryHashKey])) {
		params.query_hash = typeof storage[queryHashKey] === 'string' ? storage[queryHashKey] : jsonStringify(storage[queryHashKey]);
	}

	if(isPresent(storage[advancedQueryHashKey])) {
		params.advanced_query_hash = typeof storage[advancedQueryHashKey] === 'string' ? storage[advancedQueryHashKey] : jsonStringify(storage[advancedQueryHashKey]);
	}

	if(Object.keys(storage[pageParamsKey] || {}).length > 0) {
		params = { ...params, ...storage[pageParamsKey] };
	}

	return { params, isPresent: Object.keys(params).length > 0 };
}

// common to all list pages
const updateQueryParams = (storage, queryHashKey, pageParamsKey, params, advancedQueryHashKey) => {
	let key;
	let allowedParams = ['page', 'per_page', 'order_by', 'order_type'];

	for(key in params) {
		if(allowedParams.includes(key) && isPresent(params[key])) {
			storage[pageParamsKey] = { ...storage[pageParamsKey], [key]: params[key] }
		}
	}

	if(isPresent(params.advanced_query_hash)) {
		storage[advancedQueryHashKey] = params.advanced_query_hash;
	} else if(isPresent(params.query_hash)) {
		storage[queryHashKey] = params.query_hash;
	}
}

const getUrlParams = () => {
	let urlSearchParams = new URLSearchParams(window.location.search);
	let params = Object.fromEntries(urlSearchParams.entries());
	return {
		params,
		isPresent: Object.keys(params).length > 0
	};
}

const isWorkspaceMultiSelect = (currentAccount, module) => {
	return module && (
		(MODULES_WITH_WS_AUTOCOMPLETE.includes(module) && currentAccount?.hasTempFeature('msp_ws_multi_select')) ||
		MODULES_WITH_MULTI_WORKSPACE.includes(module)
	);
}

const isAutoCompleteField = (fieldName, currentAccount) => {
	// Add location fields to autocomplete fields for MSP,
	// TODO: Need to remove this once location fields are added to autocomplete fields for ITSM
	const dynamicAutoCompleteFields = currentAccount.msp
		? [...AUTOCOMPLETE_FIELDS, 'requester_location_id', 'location_id']
		: AUTOCOMPLETE_FIELDS;
	if ((!dynamicAutoCompleteFields.includes(fieldName)) // check if field supports autocomplete
		   || (DEPARTMENT_FIELD_NAMES.includes(fieldName) && !currentAccount.hasFeature('department_search')) // feature check handling for department field
		   || (fieldName === 'created_by' && !currentAccount.hasTempFeature('created_by_field')) // feature check handling for created_by_field
			)
	{
		return false;
	}
	return true;
}

const isAlertAutoCompleteField = (fieldName) => {
	return ['integration_id', 'asset_id'].includes(fieldName);
}

const getCustomDateFields = fieldsHash => {
	let customDateFields = [];
	fieldsHash?.forEach((f) => {
		if (f.fieldType === 'custom_date' || (!f.default && FORMSERV_DATE_FIELD === f.type)) {
			customDateFields.push(f.fieldName ?? f.name);
		}
	});
	return customDateFields;
}

const modifyIncomingPayload = (queryHash, selectedView, currentAccount, customDateFields, { module, ...moduleConfigAttrs }) => {
	let newQueryHash = {};
	let dateAttributes = ['created_at', 'planned_start_date', 'planned_end_date'];
	let dropdownAttributes = ['responder_id', 'status', 'owner_id', 'agent_id'];
	if (moduleConfigAttrs.additionalDateRangeFields) {
		dateAttributes.push(...moduleConfigAttrs.additionalDateRangeFields);
	}

	// for task list page, due_date should be a single select
	if(module === 'task') {
		dateAttributes.push('due_date');
	}

	if(queryHash && queryHash.length) {
		queryHash.forEach((field) => {
			if(field.condition === 'tags' || (field.condition === 'resource' && module === 'alert')) {
				newQueryHash[field.condition] = field.value.map(value => (typeOf(value) === 'object' ? value : { value }));
			}  else if(isAutoCompleteField(field.condition, currentAccount) || (module === 'alert' &&  isAlertAutoCompleteField(field.condition))) {
				let meta = A(selectedView?.meta?.[field.condition]);
				newQueryHash[field.condition] = field.value.map(v => {
					// data is taken from meta after creating view
					if(typeOf(v) === 'string' || typeOf(v) === 'number') {
						let obj = meta.findBy('id', +v);
						const label = obj.name || obj.value || obj.text
						return { id: obj.id.toString(), value: label, text: label, name: label };
					}
					// data directly comes from form-serv
					else {
						const label = v.value || v.name || v.text;
						const result = {
							id: v.id,
							value: label,
							text: label,
							name: label,
						}
						if(v.workspace) {
							result.workspace = {
								id: v.workspace.id,
								name: v.workspace.name
							}
						}
						return result;
					}
				});
			} else if(dropdownAttributes.includes(field.condition) && module !== 'alert') { //TODO: remove `&& module !== 'alert'` condition once status value changed to number from string.
				newQueryHash[field.condition] = field.value.map(v => +v);
			} else if (customDateFields && customDateFields.includes(field.condition)) {
				let dateKey, from, to;
				if(typeof field.value === 'object') {
					//	Handle "Select Time Period"
					dateKey = field.condition + '_time_period';
					if(dateKey in field) {
						({ from, to } = field[dateKey]);
					} else {
						({ from, to } = field.value);
					}
					newQueryHash[dateKey] = { from, to };
				} else if(field.operator === CUSTOM_DATE_OPERATORS.last || field.operator === CUSTOM_DATE_OPERATORS.next) {
					//	Handle "In the last" / "In the next"
					dateKey = field.condition + '_' + field.operator;
					newQueryHash[dateKey] = field.value;
				}
				newQueryHash[field.condition] = dateKey ?? field.value;
			} else if(dateAttributes.includes(field.condition)) {
				let dateKey = field.condition + '_time_period';
				if(typeof field.value === 'object' || dateKey in field) {

					let from, to;
					if(dateKey in field) {
						({ from, to } = field[dateKey]);
					} else {
						({ from, to } = field.value);
					}

					newQueryHash[dateKey] = { from, to };
					newQueryHash[field.condition] = dateKey;
				} else {
					newQueryHash[field.condition] = field.value;
				}
			} else {
				if(module === 'change' && isLocationsLookupField(field)) {
					newQueryHash[field.condition] = modifyIncomingValueForChangeLocationsLookupField(field.value);
				} else {
					newQueryHash[field.condition] = field.value;
				}
			}
		});
	}
	return newQueryHash;
}
const modifyOutgoingValueForAlert = (query) => {
	if(isArray(query.value)) {
		return query.value.map(v => v.id || v.value || v);
	}
	return query.value;
}

//TODO: Remove `isWorkspaceSingleSelect` after refactor for multi select workspace field check
const modifyOutgoingPayload = (queryHash, currentAccount, module, isWorkspaceSingleSelect = false) => {
	queryHash.forEach(query => {
		if(module === 'alert') {
			query.value = modifyOutgoingValueForAlert(query);
		} else if (module === 'change' && isLocationsLookupField(query)) {
			query.value = modifyOutgoingValueForChangeLocationsLookupField(query.value);
		} else if(query.type !== 'custom_field' && isAutoCompleteField(query.condition, currentAccount)) {
			query.value = query.value.map(v => ({ id: v.id, name: v.value || v.text || '' }));
		} else if (isEnhancedNestedField(query.condition)) {
			if (isAutoCompleteField(query.nested_fields[0].condition, currentAccount)) {
				query.nested_fields[0].value = query.nested_fields[0].value.map(v => ({ id: v.id, name: v.text }));
			} else if(isArray(query.nested_fields[0].value)) {
				query.nested_fields[0].value = query.nested_fields[0].value.map(v => v.toString());
			}
			query.value = [query.value];
		} else if(WORKSPACE_AUTOCOMPLETE_FIELDS.includes(query.condition) && !isWorkspaceSingleSelect && isWorkspaceMultiSelect(currentAccount, module)) {
			// TODO: Cleanup of the below code if BE is handling transform workspace_id
			query.value = Array.isArray(query.value) ? query.value : [query.value];
			query.value = query.value.map(withWorkspaceId(id => ({id})));
		} else if(isArray(query.value)) {
			query.value = query.value.map(v => (query.type === 'custom_field' && OBJECT_UTILS.isObject(v)) ? ({ id: v.id, name: v.value }) : v.toString());
		} else if(['is_in','is_not_in'].includes(query.operator) && !isArray(query.value)) {
			query.value = [query.value];
		} else if (IS_PROVIDED_FIELDS[module]?.includes(query.condition) && isPresent(query.value)) {
			query.operator = query.value
		}
	});
}

const modifyOutgoingAdvancedQueryHashPayload = (advancedQueryHash, currentAccount, module) => {
	['all', 'any'].forEach(key => {
		if (advancedQueryHash[key]) {
			const queryHash = advancedQueryHash[key];
			modifyOutgoingPayload(queryHash, currentAccount, module);
			// Replace the original array with the updated one
			advancedQueryHash[key] = queryHash;
		}
	});
}

const changeQueryModificationOnRedirection = (queryHash) => {
	return queryHash.map(query => {
		if (LOOKUP_DATA_SOURCE_MAP[query.datasource] === 'locations') {
			query['value'] = modifyOutgoingValueForChangeLocationsLookupField(query.value);
		}
		return query;
	});
}

//Rename and Generalize the util 'modifyChangePayloadOnRedirection' to extend for other modules if need be
const modifyChangePayloadOnRedirection = (payloadQueryHash, isAdvancedQueryHash) => {
	const clonedPayloadQueryHash = deepCloneNestedObject(payloadQueryHash);

	if (isAdvancedQueryHash) {
		['all', 'any'].forEach(key => {
			if (clonedPayloadQueryHash[key]) {
				clonedPayloadQueryHash[key] = changeQueryModificationOnRedirection(clonedPayloadQueryHash[key]);
			}
		});
	} else {
		return changeQueryModificationOnRedirection(clonedPayloadQueryHash);
	}

	return clonedPayloadQueryHash;
};

const getViewPayload = (json, record, modelParams, queryHash, hasAdvancedFiltersFeature = false, advancedQueryHash = null) => {
	const visibility = +record?.visibility;

	if(visibility === MODULE_VIEW_VISIBILITY.GROUP_AGENTS) {
		json.group_id = +record.groupId;
	} else {
		delete json.group_id;
	}

	json = Object.assign({
		...json,
		visibility,
		name: record?.name,
		query_hash: queryHash,
		order_by: modelParams?.order_by || record?.orderBy,
		order_type: modelParams?.order_type || record?.orderType,
	});

	if(hasAdvancedFiltersFeature) {
		json.advanced_query_hash = advancedQueryHash;
	}

	if(record.workspaceId){
		json.workspace_id = record.workspaceId;
	}

	return json;
}

const LOOKUP_FIELDS_DATA_SOURCE_MAP = {};



/**
 * Updates the lookup fields data source map with data source information
 * Only includes data source for fields based on workspace strategy and module context
 * @param {Array} fields - Array of field objects
 * @param {string} module - The module name
 * @param {Object} currentAccount - Current account object with mode
 */
const updateLookupFieldsDatasourceMap = (fields, module, currentAccount = null) => {
	fields.forEach(field => {
		const lookupConfig = field.lookupConfig;
		if (!lookupConfig?.data_source) return;

		if (shouldIncludeDataSourceForField(lookupConfig.data_source, currentAccount, module)) {
			LOOKUP_FIELDS_DATA_SOURCE_MAP[field.name] = lookupConfig.data_source;
		}
	});
}

const viewHashGenerator = (model, module, customDateFields, currentAccount = null, isWorkspaceSingleSelect = false) => {
	let key;
	let queryHash = [];
	let hash = CONDITION_HASH_FOR_DEFAULT_FIELDS[module];

	for (key in model) {
		let value = model[key];

		if (!isEmpty(value)) {
			if (key in hash) {
				/** for task list page, due_date should be a single select
				 * if user select date range, need to pass is_greater_than, other cases will be due_by_op
				 **/
				if(module === 'task' && key === 'due_date'){
					hash[key].operator = typeof model[key] !== 'string'? 'is_greater_than' : 'due_by_op';
				}

				// for `change_window_id` -> checking for the operator `is_in` and value is not array
				if (module === 'change' && hash[key].condition === 'change_window_id' && hash[key].operator === 'is_in' && !isArray(value)) {
					queryHash.push({ value: [value], ...hash[key] });
				} else if (WORKSPACE_AUTOCOMPLETE_FIELDS.includes(key) && !isWorkspaceSingleSelect && isWorkspaceMultiSelect(currentAccount, module)) {
					queryHash.push({ value, ...hash[key], operator: 'is_in' });
				} else {
					queryHash.push({ value, ...hash[key] });
				}
			} else if (customDateFields && customDateFields.includes(key)) {
				let { greater_than, last, next } = CUSTOM_DATE_OPERATORS,
					operator = greater_than;
				if (typeof value === 'string' && (value.startsWith(next) || value.startsWith(last))) {
					operator = value.startsWith(next)? next: last;
					value = value.replace(operator, '');
				}
				const query = {
					value,
					condition: key,
					type: 'custom_field',
					operator
				};
				if (value !== '-1') {
					//	Any is ignored
					queryHash.push(query);
				}
			} else {
				const query = {
					value,
					condition: key,
					type: 'custom_field',
					operator: Array.isArray(value) ? 'is_in' :  'is'
				};

				// Adding lookup 'datasource' key to query to avoid N+1 Querying at backend
				const datasource = LOOKUP_FIELDS_DATA_SOURCE_MAP[key];
				if (datasource) {
					query['datasource'] = datasource;
					if (module === 'change' && LOOKUP_DATA_SOURCE_MAP[query.datasource] === 'locations') {
						query['value'] = modifyOutgoingValueForChangeLocationsLookupField(value);
					}
				}
				queryHash.push(query);
			}
		}
	}

	return queryHash;
}

const viewAdvancedHashGenerator = (model, entityFilterSections, allOrAny = 'all', workspaceId, module, currentAccount = null) => {
	let queryHash = [];

	entityFilterSections.forEach(entity => {
		if (entity.entityFilter?.length) {
			entity.entityFilter.forEach(item => {
				const fieldType = ADV_FILTER_DEFAULT_FIELDS[entity.entity].includes(item.fieldName) ? 'default' : 'custom_field';
				let query = {};
				query['condition'] = item.fieldName;
				query['operator'] = item.conditionName;
				query['value'] = model[item.fieldName];
				query['type'] = fieldType;
				const dataSource = LOOKUP_FIELDS_DATA_SOURCE_MAP[item.fieldName];

				if (dataSource) {
					query['datasource'] = dataSource;
					if (module === 'change' && LOOKUP_DATA_SOURCE_MAP[query.datasource] === 'locations') {
						query['value'] = modifyOutgoingValueForChangeLocationsLookupField(query['value']);
					}
				}

				if(entity.entity !== module) {
					query['evaluate_on'] = entity.entity;
				}

				// Entry for nested_field_level_2 if it exists
				if (item.nested_field_level_2) {
					let nestedQuery2 = {};
					nestedQuery2['condition'] = item.nested_field_level_2.fieldName;
					nestedQuery2['operator'] = item.nested_field_level_2.conditionName;
					nestedQuery2['value'] = model[item.nested_field_level_2.fieldName];
					nestedQuery2['type'] = fieldType;

					query['nested_fields'] = [nestedQuery2];
				}

				// Entry for nested_field_level_3 if it exists
				if (item.nested_field_level_3) {
					let nestedQuery3 = {};
					nestedQuery3['condition'] = item.nested_field_level_3.fieldName;
					nestedQuery3['operator'] = item.nested_field_level_3.conditionName;
					nestedQuery3['value'] = model[item.nested_field_level_3.fieldName];
					nestedQuery3['type'] = fieldType;

					query['nested_fields'].push(nestedQuery3);
				}

				// Entry for the field query
				queryHash.push(query);
			});
		}
	});

	let advancedQueryHash = {};
	advancedQueryHash[allOrAny] = queryHash;

	if(workspaceId) {
		const isWorkspaceAutoComplete = currentAccount && isWorkspaceMultiSelect(currentAccount, module);
		let workspaceQuery = { condition: 'workspace_id', operator: isWorkspaceAutoComplete ? 'is_in' : 'is', value: workspaceId, type: 'default' };
		addQueryToAllQueryHash(advancedQueryHash, workspaceQuery);
	}

	WATCHER_FILTER_FIELDS.forEach(query => {
		if(model[query.name]) {
			let watcherQuery = {};
			watcherQuery['value'] = model[query.name];
			watcherQuery['condition'] = query.name;
			watcherQuery['operator'] = query.name == 'watcher_ids' ? 'is_in' : 'is';
			watcherQuery['type'] = 'default';
			addQueryToAllQueryHash(advancedQueryHash, watcherQuery);
		}
	});

	return advancedQueryHash;
};

const addQueryToAllQueryHash = (queryHash, query) => {
	if(queryHash.all) {
		queryHash.all.push(query);
	} else {
		queryHash['all'] = [query];
	}
};

const handleAnyValueInPayload = (queryHash) => {
	// remove 'any' from queryhash
	let dateFields = ['created_at', 'planned_start_date', 'planned_end_date'];
	if(queryHash.length === 1 && dateFields.includes(queryHash[0].condition) && queryHash[0].value === '-1') {
		queryHash = [];
	} else {
		queryHash = queryHash.filter(query => {
			if(!dateFields.includes(query.condition) || (dateFields.includes(query.condition) && query.value !== '-1')) return query;
		});
	}
	return queryHash;
}

const workspaceViewOptions = (options) => {
	const { workspaceId, isMultiWorkspaceMode, moduleFieldsService, intl, selectedBoard, currentAccount, module } = options;
	let workspaceData;
	if (isMultiWorkspaceMode) {
		const selectedWorkspaces = selectedBoard?.queryHash?.find(hash => hash.condition === 'workspace_id')?.value;
		if(isWorkspaceMultiSelect(currentAccount, module) && selectedWorkspaces?.length > 1) {
			workspaceData = {
				type: 'multi_local',
				label: intl.t('fs.common.all_agents_in_selected_workspace')
			};
		} else if(workspaceId == GLOBAL_WORKSPACE_DISPLAY_ID){
			workspaceData = {
				type: 'global',
				label: intl.t('fs.common.all_agents_in_account')
			};
		}
		else{
			const workspaceChoices = moduleFieldsService.workspaceChoices;
			let workspace = workspaceChoices?.find((choice)=> choice.id == workspaceId);
			workspaceData = {
				type: 'local',
				label: intl.t('fs.common.all_agents_in_workspace', {name: workspace?.name })
			};
		}
	}
	return workspaceData;
}

const sendWorkspaceDataInView = (selectedView, currentAccount, workspaceId, customWsFilter, module) => {
	if (currentAccount.isMultiWorkspaceMode) {
		setWorkspaceInQueryHash(selectedView, currentAccount, customWsFilter || WORKSPACE_GLOBAL_FILTER, module);
		selectedView.workspaceId = workspaceId;
	}
	// send primary workspace details, as we dont get these from API
	else if(currentAccount.isSingleWsMode){
		setWorkspaceInQueryHash(selectedView, currentAccount, customWsFilter || WORKSPACE_PRIMARY_FILTER, module);
		selectedView.workspaceId = +customWsFilter?.value || PRIMARY_WORKSPACE_DISPLAY_ID;
	}
}

const setWorkspaceInQueryHash = (selectedView, currentAccount, workspaceHash, module) => {
	if (MODULES_WITH_WS_AUTOCOMPLETE.includes(module) && currentAccount.hasTempFeature('msp_ws_multi_select')) {
		normalizeWorkspaceQuery(workspaceHash);
		workspaceHash.value = workspaceHash.value.map(withWorkspaceId(id => ({id})));
	}

	if(selectedView.advancedQueryHash) {
		const hasWorkspace = selectedView.advancedQueryHash?.all?.find(obj => obj['condition'] === 'workspace_id');
		if(!hasWorkspace){
			selectedView.advancedQueryHash['all'].push(workspaceHash);
		}
	} else if(selectedView.queryHash) {
		const hasWorkspace = selectedView.queryHash?.find(obj => obj['condition'] === 'workspace_id');
		if(!hasWorkspace){
			selectedView.queryHash.push(workspaceHash);
		}
	}
}

/**
	updateDefaultQueryHash function will be called in module filter show model hook, to check default_query param value is 1,
	if default_query -> 1, it will combine both view and default query hash for dashboard redirection
 */
const updateDefaultQueryHash = (params, view, moduleService, module, hasAdvancedFiltersFeature, currentAccount = null) => {
	if (!isEmpty(params.query_hash) && +params.default_query === 1) {

		// this is added in case if already view queryHash is dirty we have to
		// revert previous queryHash and apply new queryHash from dashboard
		if (view.hasDirtyAttributes) {
			view.rollbackAttributes();
		}

		const MODULE_FIELD_NAME_ALIAS = getFieldNameAlias(module);

		let fieldNameKeys = Object.keys(MODULE_FIELD_NAME_ALIAS);
		let queryHash = JSON.parse(params.query_hash);
		let viewQueryHash = view.queryHash || [];
		let viewAdvancedQueryHash = view.advancedQueryHash;

		if(module === 'change') {//Generalize the util 'modifyChangePayloadOnRedirection' to extend for other modules if need be
			if(hasAdvancedFiltersFeature && viewAdvancedQueryHash) {
				viewAdvancedQueryHash = modifyChangePayloadOnRedirection(viewAdvancedQueryHash, true);
			} else if (!isEmpty(viewQueryHash)) {
				viewQueryHash = modifyChangePayloadOnRedirection(viewQueryHash, false);
			}
		}

		let savedAllQueryHash = (hasAdvancedFiltersFeature && viewAdvancedQueryHash) ? viewAdvancedQueryHash.all : viewQueryHash;
		let condition, index, defaultFieldMap;

		queryHash.forEach(function (queryElement) {
			if (fieldNameKeys.includes(queryElement.condition)) {
				condition = MODULE_FIELD_NAME_ALIAS[queryElement.condition];
			} else {
				condition = queryElement.condition;
			}

			// Handle operator assignment for default and custom fields
			defaultFieldMap = CONDITION_HASH_FOR_DEFAULT_FIELDS[module][condition];
			if (defaultFieldMap) {
				const isWorkspaceAutoComplete = currentAccount && isWorkspaceMultiSelect(currentAccount, module);
				queryElement.operator = isWorkspaceAutoComplete ? 'is_in' : defaultFieldMap.operator;
				if (defaultFieldMap.operator === 'is_in') {
					queryElement.value = Array.isArray(queryElement.value) ? queryElement.value : [queryElement.value];
				}
			}
			queryElement.condition = condition;

			//If index matches, update default query hash with incoming query hash
			index = savedAllQueryHash?.findIndex(query => query.condition === condition);
			if (index !== -1 && index !== undefined) {
				savedAllQueryHash[index] = queryElement;
			} else {
				savedAllQueryHash.push(queryElement);
			}
		});

		if(hasAdvancedFiltersFeature && viewAdvancedQueryHash) {
			moduleService.viewAdvancedQueryHash = jsonStringify(viewAdvancedQueryHash);
			moduleService.viewQueryHash = null;
		} else {
			moduleService.viewQueryHash = jsonStringify(viewQueryHash);
			if(hasAdvancedFiltersFeature) {
				moduleService.viewAdvancedQueryHash = null;
			}
		}
	}
}

/**
	handleDepartmentSearch function will be called in module filter show after model hook.
	It handle from no search to search enabled, if temp filter was present with certain department selected, there is no possibility of finding
	the labels in UI. So removing them to prevent postProcessing issue. get data from meta attribute for auto complete fields
*/
const handleDepartmentSearch = (currentAccount, moduleService, hasAdvancedFiltersFeature, isAdvancedFilter=false) => {
	let updatedQueryHash,updatedAdvancedQueryHash;
	if (currentAccount.hasFeature('department_search')) {
		if(hasAdvancedFiltersFeature && isAdvancedFilter) {
			updatedAdvancedQueryHash = {};

			Object.keys(moduleService.viewAdvancedQueryHash).forEach(key => {
					updatedAdvancedQueryHash[key] = moduleService.viewAdvancedQueryHash[key].map(query => {
							if (query.condition === 'department' && query.value.length && typeof query.value[0] === 'string') {
									query.value = [];
							}
							return query;
					});
			});


		} else {
			updatedQueryHash = moduleService.viewQueryHash?.map(query => {
				if (query.condition === 'department_id' && query.value.length && (typeof query.value[0] === 'string')) {
					query.value = [];
				}
				return query;
			});
		}
	}

	if (isPresent(updatedQueryHash)) {
		moduleService.viewQueryHash = jsonStringify(updatedQueryHash);
		if(hasAdvancedFiltersFeature) {
			moduleService.viewAdvancedQueryHash = null;
		}
	}
	if (isPresent(updatedAdvancedQueryHash)) {
		moduleService.viewAdvancedQueryHash = jsonStringify(updatedAdvancedQueryHash);
		moduleService.viewQueryHash = null;
	}
}

const moduleListPageFeatures = (module, currentAccount) => {
	const moduleFeatureMap = {
		'ticket': {
			hasSearchPlatformSupport: true,
			hasSearchPlatformFallbackSupport: true,
			hasAdvancedFiltersFeature: true,
			showUnassignedInFilters: true,
			newUserFilterLimitEnabled: !!currentAccount.hasTempFeature('ticket_list_view_new_filters')
		},
		'change': {
			hasSearchPlatformSupport: true,
			hasSearchPlatformFallbackSupport: true,
			hasAdvancedFiltersFeature: true,
			showUnassignedInFilters: true,
			newUserFilterLimitEnabled: false
		},
		'release': {
			hasSearchPlatformSupport: true,
			hasSearchPlatformFallbackSupport: true,
			hasAdvancedFiltersFeature: false
		},
		'workspace': {
			hasSearchPlatformSupport: true,
			hasAdvancedFiltersFeature: false
		},
    'journey-request': {
      hasSearchPlatformSupport: true,
			hasAdvancedFiltersFeature: currentAccount.hasTempFeature('esm_jr_contextual_fields')
    },
		'journey-request-activity': {
			hasSearchPlatformSupport: true,
			hasAdvancedFiltersFeature: false
		}
	};
	return moduleFeatureMap[module] || {};
}

/**
 * Here workspace(autocomplete or dropdown) can be an object or a string
 * This function extracts workspace ID and applies to the callback
 * @param {function} callback
 * @returns {function}
 */
const withWorkspaceId = (callback) => {
	return function(workspace) {
		const id = typeof workspace === 'object' ? workspace.id : workspace;
		return callback.call(this, id);
	}
}

/**
 * workspace can be an array of objects if autocomplete field is enabled else it will be a number(id)
 * @param {number | object} workspace
 * @param {object} currentAccount
 * @param {string} module
 * @returns
 */
// TODO: Remove this after refactor for multi select workspace field check
const getProcessedWorkspaceId = (workspace, currentAccount, module, isWorkspaceSingleSelect = false) => {
	if(!isWorkspaceSingleSelect && isWorkspaceMultiSelect(currentAccount, module)) {
		// workspace[0] can be null if the selected workspace is deleted
		return workspace?.length === 1 && workspace[0] ? withWorkspaceId(id => id)(workspace[0]) : GLOBAL_WORKSPACE_DISPLAY_ID;
	}
	return workspace || GLOBAL_WORKSPACE_DISPLAY_ID;
}

const getMultiSelectWorkspaceFormSchema = (fieldConfig, currentAccount, intl) => {
	const inputType = window.WorkspaceStrategiesUtils.getMultiSelectWorkspaceInputType({
		strategy: currentAccount.mode
	});
	if(inputType === 'multi-select-dropdown-field') {
		return {
			...fieldConfig,
			inputType,
			label: intl.t('fs.common.workspaces'),
			fieldOptions: {
				...fieldConfig.fieldOptions,
				optionsComponent: 'ui-components/dropdown/with-workspace-name/select-option',
				selectedItemComponent: 'ui-components/dropdown/with-workspace-name/selected-option'
			},
		}
	} else {
		return {
			...fieldConfig,
			inputType,
			label: intl.t('fs.common.workspaces'),
			optionTargetPath: 'results',
			optionValuePath: undefined,
			placeholder: intl.t('fs.common.placeholders.workspace'),
			link: '/search/autocomplete/workspaces',
			fieldOptions: {
				...fieldConfig.fieldOptions,
				multiple: true,
				searchEnabled: true,
				optionsComponent: 'ui-components/dropdown/with-workspace-name/select-option',
				selectedItemComponent: 'ui-components/dropdown/with-workspace-name/selected-option'
			},
		}
	}
}

const normalizeWorkspaceQuery = (query) => {
	if (query.condition === 'workspace_id') {
		query.operator = query.operator === 'is' ? 'is_in' : query.operator;
		if (query.value == null) {
			query.value = [];
		} else if (!isArray(query.value)) {
			query.value = [query.value];
		}
		query.value = query.value.map(withWorkspaceId(id => id));
	}
};

const normalizeWorkspaceQueryHash = (filter, currentAccount, module) => {
	if (MODULES_WITH_WS_AUTOCOMPLETE.includes(module) && currentAccount.hasTempFeature('msp_ws_multi_select')) {

		if (filter.query_hash && isArray(filter.query_hash)) {
			filter.query_hash.forEach(normalizeWorkspaceQuery);
		}

		if (filter.advanced_query_hash) {
			['all', 'any'].forEach(key => {
				if (filter.advanced_query_hash[key]) {
					filter.advanced_query_hash[key].forEach(normalizeWorkspaceQuery);
				}
			});
		}
	}
}

/**
 *
 * @param {ModuleViewModel} selectedView
 * @param {number|string|Array<number|string|Object>|null|undefined} updatedWorkspaceId
 * @param {Object<advancedQueryHash>} isAdvancedView
 * @returns
 */
const canUpdateView = (selectedView, updatedWorkspaceId, isAdvancedView) => {
	// get workspace ids from changed attribuetes old value of advancedQueryHash or queryHash
	const changes = selectedView.changedAttributes();
	let oldWorkspaceId = null;
	// Selected view is Advanced
	if (isAdvancedView) {
		if (changes.advancedQueryHash) {
			// Case: Advanced query is modified without switch from Basic to Advanced
			if (changes.advancedQueryHash?.[0]) {
				oldWorkspaceId = changes.advancedQueryHash[0].all;
			}
			// Case: Advanced query is modified with switch from Basic to Advanced
			else {
				// Case: Basic is modified before switching to Advanced
				if (changes.queryHash?.[0]) {
					oldWorkspaceId = changes.queryHash[0];
				}
				// Case: Basic is not modified before switching to Advanced
				else {
					oldWorkspaceId = selectedView.queryHash;
				}
			}
		}
	}
	// Selected view is Basic
	else {
		if (changes.queryHash) {
			// Case: Basic is modified without switching from Advanced to Basic
			if (changes.queryHash?.[0]) {
				oldWorkspaceId = changes.queryHash[0];
			}
			// Case: Basic is modified with switching from Advanced to Basic
			else {
				// Case: Advanced is modified before switching to Basic
				if (changes.advancedQueryHash?.[0]) {
					oldWorkspaceId = changes.advancedQueryHash[0].all;
				}
				// Case: Advanced is not modified before switching to Basic
				else {
					oldWorkspaceId = selectedView.advancedQueryHash?.all;
				}
			}
		}
	}
	if(oldWorkspaceId) {
		oldWorkspaceId = oldWorkspaceId.find(
			(condition) => condition.condition === 'workspace_id'
		)?.value;
	}
	return (
		!selectedView.default &&
		areWorkspaceIdsEqual(oldWorkspaceId, updatedWorkspaceId)
	);
};

/**
		 * Order-insensitive equality between workspace id(s).
		 *
		 * Rules:
		 * - null/undefined only equal to null/undefined
		 * - Scalars are treated as single-item arrays
		 * - Order is ignored; multiplicity matters
		 * - Values are string-coerced (2 === '2')
		 *
		 * @param {number|string|Array<number|string|Object>|null|undefined} oldWorkspaceId
		 * @param {number|string|Array<number|string|Object>|null|undefined} updatedWorkspaceId
		 * @returns {boolean} true if equal per the rules
		 */
const areWorkspaceIdsEqual = (oldWorkspaceId, updatedWorkspaceId) => {
	if (oldWorkspaceId == null && updatedWorkspaceId == null) return true;
	if (oldWorkspaceId == null || updatedWorkspaceId == null) return false;

	const normalize = (v) => {
		const arr = Array.isArray(v) ? v : [v];
		return arr.filter(x => x != null).map(withWorkspaceId(id => +id)).sort((a, b) => a - b);
	};

	const oldWorkspaceIdNormalized = normalize(oldWorkspaceId);
	const updatedWorkspaceIdNormalized = normalize(updatedWorkspaceId);
	if (oldWorkspaceIdNormalized.length !== updatedWorkspaceIdNormalized.length) return false;
	for (let i = 0; i < oldWorkspaceIdNormalized.length; i++) {
		if (oldWorkspaceIdNormalized[i] !== updatedWorkspaceIdNormalized[i]) return false;
	}
	return true;
}

export {
	modifyIncomingPayload,
	modifyOutgoingPayload,
	modifyOutgoingAdvancedQueryHashPayload,
	getViewPayload,
	viewHashGenerator,
	viewAdvancedHashGenerator,
	handleAnyValueInPayload,
	getUrlParams,
	getQueryParams,
	updateQueryParams,
	updateLookupFieldsDatasourceMap,
	workspaceViewOptions,
	sendWorkspaceDataInView,
	setWorkspaceInQueryHash,
	getCustomDateFields,
	updateDefaultQueryHash,
	handleDepartmentSearch,
	moduleListPageFeatures,
	modifyChangePayloadOnRedirection,
	withWorkspaceId,
	getProcessedWorkspaceId,
	normalizeWorkspaceQueryHash,
  getMultiSelectWorkspaceFormSchema,
	isWorkspaceMultiSelect,
	areWorkspaceIdsEqual,
	canUpdateView,
	addQueryToAllQueryHash
}
