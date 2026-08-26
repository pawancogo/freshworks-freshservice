import ENV from 'freshservice/config/environment';

import { MODULE_TAG_NAMESPACE_MAP } from 'freshservice/constants/modules';
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID, TEMPLATE_TYPES, FILTER_FIELDS_TO_SHOW_WORKSPACE_NAME } from 'freshservice/constants/workspace/common';
import { WORKSPACE_STRATEGIES, SEARCH_QUERY } from 'freshservice/constants/workspace-strategies';
import { BUSINESS_AGENT_RESTRICTED_MODULES } from 'freshservice/constants/modules';
import { LOOKUP_DATA_SOURCE_MAP, LOOKUP_DATA_SOURCE_MAP_WITH_DEPARTMENTS } from 'freshservice/constants/common/form-field-configs/default';
import { withWorkspaceId, isWorkspaceMultiSelect } from 'freshservice/utils/module-view';
import { getFieldNameAlias, FILTER_VIEW_TYPE } from 'freshservice/constants/module-view';
import window from 'ember-window-mock';
import { set } from '@ember/object';

const getAutocompleteSearchUrl = ({ path, setHost, workspaceId, module, currentAccount, workspaceIds }) => {
	let hostURL = '';
	let workspacePath = '';
	let scopeInfoQuery = '';

	if (setHost && ENV.environment === 'development') {
		hostURL = ENV.APP.hostURL;
	}
	const searchStrategyForEntity =
		window.WorkspaceStrategiesUtils?.getsearchVisiblityStrategy({
			strategy: currentAccount?.mode,
			basePath: `${hostURL}/${path}`,
		});

	const getMultiWorkspaceUrl = () => {
		if (workspaceIds && workspaceIds.length > 0) {
			if (isWorkspaceMultiSelect(currentAccount, module)) {
				return updateUrlsWithWorkspaceIds(workspaceIds, { link: `${hostURL}/${path}` }, currentAccount, searchStrategyForEntity);
			}
		}
		return null;
	};

		if (searchStrategyForEntity === SEARCH_QUERY.BELONGS_TO) {
			const multiWsUrl = getMultiWorkspaceUrl();
			if (multiWsUrl) return multiWsUrl;

			const appendBelongsToParam = parseInt(workspaceId)=== GLOBAL_WORKSPACE_DISPLAY_ID ? '' : `&belongs_to_workspace_id=${workspaceId}`;
			return `${hostURL}/${path}&include_workspaces=true${appendBelongsToParam}`;
		} else if (searchStrategyForEntity === SEARCH_QUERY.WORKSPACE_AS_PARAM) {
			const multiWsUrl = getMultiWorkspaceUrl();
			if (multiWsUrl) return multiWsUrl;

			if (workspaceIds && workspaceIds.length > 0) {
				return `${hostURL}/${path}?workspace_ids=${workspaceIds.join(',')}`;
			}
			return workspaceId && parseInt(workspaceId) !== GLOBAL_WORKSPACE_DISPLAY_ID
				? `${hostURL}/${path}?workspace_id=${workspaceId}`
				: `${hostURL}/${path}`;
		} else if (searchStrategyForEntity === SEARCH_QUERY.GLOBAL) {
			return `${hostURL}/${path}`;
		}
	if (workspaceId) {
		const wsId = (!currentAccount?.mode || currentAccount.mode === WORKSPACE_STRATEGIES.ITSM) ? workspaceId : window.WorkspaceStrategiesUtils?.getClientIdFromStrategy({ clientId: workspaceId, module: path, strategy: currentAccount.mode });
		workspacePath = `${ENV.workspacePath}${wsId}`;
	}
	// Moving this outside to fix FS-123263, where taggable_Type is required to decide the flow
	scopeInfoQuery = `?taggable_type=${MODULE_TAG_NAMESPACE_MAP[module]}`;
		return `${hostURL}${workspacePath}/search/autocomplete/${path}${scopeInfoQuery}`;
};

const appendAutoCompleteQueryParams = ({
	basePath,
	workspaceId,
	currentAccount,
	baseCondition = true,
	includeAgents = false,
}) => {
	let querySeperator = basePath.includes('?') ? '&' : '?';
	let searchStrategyForEntity =
		window.WorkspaceStrategiesUtils?.getsearchVisiblityStrategy({
			strategy: currentAccount.mode,
			basePath,
		});

  // 'include_agents=true' is for MSP only. As per BE, this query param works only with belong_to_workspace_id query param. Hence no condition with mode.
	return searchStrategyForEntity === SEARCH_QUERY.BELONGS_TO && workspaceId && workspaceId !== GLOBAL_WORKSPACE_DISPLAY_ID && baseCondition
		? `${basePath}${querySeperator}include_workspaces=true&belongs_to_workspace_id=${workspaceId}${includeAgents ? '&include_agents=true' : ''}`
		: basePath;
};

const workspaceUrlPrefix = (withoutSlash) => {
	if(ENV.environment === 'test') return '';

	// workspace migration page uses only primary ws id, added this to overwrite checks used in config-sets components
	if(window.location.pathname.indexOf('workspaces/migrate') !== -1){
		return `ws/${PRIMARY_WORKSPACE_DISPLAY_ID}`;
	}

	let prefix = window.location.pathname.split(ENV.rootURL)[0].replace(/^\//, '');
	if (prefix !== '' && !withoutSlash) prefix = prefix + '/';
	return prefix;
};

// workspace specific modules - parent pathname
const WORKSPACE_SPECIFIC_MODULES = [
	'business_objects',
	'oncall-schedules',
	'alert-rules',
	'alert-integrations',
	'instance-management',
	'config-sets',
	'sync-history',
	'migrate'
];

// TODO: Remove this constant once the msp_ws_multi_select flag is removed
// This constant is used to show workspace name for specific fields without requiring the feature flag
const WORKSPACE_REQUIRED_FIELDS = [
	'requester_location_id',
	'requester_department_ids',
	'requester_requester_group_ids',
];

// handle transition from workspace specific path to non-workspace specific ember path
const handleNonWorkspaceRouteChange = (router) => {
	router.one('routeWillChange', transition => {
		const fromParentlocalName = transition.from?.parent?.localName;
		const toParentlocalName = transition.to?.parent?.localName;
		const urlOptions = () => {
			const _urlOptions = [transition.to.name]
			Object.keys(transition.to.params).length && _urlOptions.push(transition.to.params)
			Object.keys(transition.to.queryParams).length && _urlOptions.push({ queryParams: transition.to.queryParams })
			return _urlOptions;
		};

		if (WORKSPACE_SPECIFIC_MODULES.includes(fromParentlocalName) &&
			!WORKSPACE_SPECIFIC_MODULES.includes(toParentlocalName)) {
			transition.abort();
			window.location.href = router.urlFor.apply(router, urlOptions()).replace(/ws.*\d\//, '');
		}
	});
};

// validate workspace specific path & redirect if active workspace is set
const isInvalidWsPath = (currentAccount) => {
	const hasWorkspacePath = window.location.pathname.includes(ENV.workspacePath);
	if (!hasWorkspacePath) {
		if (!currentAccount.currentWorkspaceId) return true;
		window.location.href = window.location.href.replace(ENV.rootURL, `${ENV.workspacePath}${currentAccount.currentWorkspaceId}${ENV.rootURL}`);
	}
	return false;
};

// group options by workspace unless global workspace (individual option will have the workspace info to render logo at selected state)
const groupOptionsByWorkspace = (options, sortByWsId = false) => {
	const groups = {}, globalWsOptions = [];
	options.forEach(({ id, name, workspace }) => {
		if (workspace) {
			if (workspace.id === GLOBAL_WORKSPACE_DISPLAY_ID) {
				globalWsOptions.push({ id, name })
			} else {
				if (!groups[workspace.name]) {
					groups[workspace.name] = { groupName: workspace.name, workspace, options: [] };
				}
				groups[workspace.name].options.push({ id, name, workspace });
			}
		}
	});

	let groupedOptions = [ ...globalWsOptions, ...Object.values(groups) ];

	sortByWsId && (groupedOptions = groupedOptions.sort((ws1, ws2) => ws1.workspace.id - ws2.workspace.id));

	return groupedOptions;
};

const excludeBusinessAgents = (agents) => {
	return agents.filter(agent => !agent.businessAgent);
};

// return non business agents if IT workspace
const filterAgentsByWorkspaceFuntion = (agents, workspaceId, currentAccount, store, module) => {
	const isBusinessAgentRestrictedModule = module && BUSINESS_AGENT_RESTRICTED_MODULES.includes(module);
	let shouldAllowBusinessAgents;
	if(isBusinessAgentRestrictedModule) {
		shouldAllowBusinessAgents = false;
	} else if(Array.isArray(workspaceId)) {
		shouldAllowBusinessAgents = hasBusinessAgentsInWorkspaces(workspaceId, store);
	} else {
		shouldAllowBusinessAgents =  !workspaceId || store.peekRecord('workspace', workspaceId)?.businessWorkspace;
	}

	if (shouldAllowBusinessAgents) {
		return agents;
	}
	return excludeBusinessAgents(agents);
}

const hasBusinessAgentsInWorkspaces = (workspaceIds, store) => {
	return workspaceIds.some(workspaceId => store.peekRecord('workspace', workspaceId)?.businessWorkspace);
}

const isITWorkspaceType = (workspace = {}) => {
	return workspace.templateType === TEMPLATE_TYPES.blank_template ?
		workspace.preferences?.business_function === TEMPLATE_TYPES.it :
		workspace.templateType === TEMPLATE_TYPES.it;
}

/**
 * Retrieves the privileged workspace ID based on the provided workspace ID and list of privileged workspaces.
 * @param {string} workspaceId - The workspace ID to be checked for privilege.
 * @param {string[]} privilegedWorkspaces - An array of workspace IDs considered privileged.
 * @param {boolean} includeGlobal - Whether to include the global workspace to check in the list of privileged workspaces.
 * @returns {string} The privileged workspace ID. If no match is found, returns the primary workspace ID.
 */
const getPrivilegedWsId = (workspaceId, privilegedWorkspaces, includeGlobal = false) => {
    let ws_id;
		if (includeGlobal && workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) {
			return workspaceId;
		} else if (workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) {
        ws_id = privilegedWorkspaces.find(id => id !== GLOBAL_WORKSPACE_DISPLAY_ID);
    }
    else if (privilegedWorkspaces.some(id => (id === GLOBAL_WORKSPACE_DISPLAY_ID || id === workspaceId))) {
        ws_id = workspaceId;
    }
    // Return the privileged workspace ID if found, otherwise return the primary workspace ID
    return ws_id || PRIMARY_WORKSPACE_DISPLAY_ID;
}

/**
 * Sort the workspaces based on the sorted order Ids
 */
const sortWorkspaces = (workspaces, workspaceOrderIds) => {
	if(workspaces && workspaces.length > 0) {
		workspaces.sort((a, b) => {
			return workspaceOrderIds.indexOf(+a.id) - workspaceOrderIds.indexOf(+b.id);
		});
	}
}

/**
 * Filters an array of objects based on a list of values and a specified key.
 * @param {Object[]} sourceArray - The array of objects to filter.
 * @param {(string|number)[]} filterValues - The list of values to match against.
 * @param {string} keyToFilterBy - The key in each object to compare with filterValues.
 * @returns {Object[]} A new array with objects that have a matching keyToFilterBy value. Returns an empty array if sourceArray is not an array.
 */
const filterObjectsByKey = (sourceArray = [], filterValues = [], keyToFilterBy = 'id') => {
    if (!Array.isArray(sourceArray)) return [];
	return sourceArray.filter(object => {
		return (object[keyToFilterBy] != null || object[keyToFilterBy] != undefined) && filterValues.some(filterValue => filterValue == object[keyToFilterBy])
	});
};

/**
 * Filters an array of objects based on a list of values and a specified key.
 * @param {Object[]} businessRules - The array of objects to filter.
 * @param {(string|number)[]} fields - The list of values to match against.
 * @returns {Object[]} A new array with objects that have a matching field value. Returns an empty array if businessRules is not an array.
 */
const filterRulesByFields = (businessRules = [], fields = []) => {
	if (!Array.isArray(businessRules)) return [];

	return businessRules.filter(rule =>
	  rule.action_data.action.some(action =>
		action.name.some(field => fields.includes(field))
	  )
	);
  };

/**
 * Filters field values based on workspace visibility and updates model properties accordingly.
 * Iterates through field configurations, checks workspace permissions for each field,
 * and filters out values that don't belong to accessible workspaces.
 */
const resetFieldValuesByWorkspace = (workspaces, model, fields, currentAccount, onFieldChange = null) => {
	const workspaceIds = workspaces?.length ? workspaces.map(withWorkspaceId(id => +id)) : [GLOBAL_WORKSPACE_DISPLAY_ID];
	const fieldNameAlias = getFieldNameAlias();
	fields.forEach(fieldConfig => {
		const propertyName = fieldNameAlias?.[fieldConfig.fieldName] || fieldNameAlias?.[fieldConfig.name] || fieldConfig.fieldName || fieldConfig.name;
		if (!propertyName || propertyName === 'workspace_id') return;
		if (!FILTER_FIELDS_TO_SHOW_WORKSPACE_NAME.includes(fieldConfig.fieldType)) return;
		let value;
		try {
			value = model[propertyName];
		} catch (error) {
			console.warn(`Failed to access property '${propertyName}' on model:`, error);
			return;
		}
		if (!Array.isArray(value)) return;

		if ((fieldConfig.fieldType === 'custom_lookup' || fieldConfig.fieldType === 'custom_multi_lookup') &&
			fieldConfig.lookupConfig?.data_source) {
			const dataSource = fieldConfig.lookupConfig.data_source;
			if (!(dataSource in LOOKUP_DATA_SOURCE_MAP_WITH_DEPARTMENTS)) {
				return;
			}
		}
		const availableWorkspaces = window.WorkspaceStrategiesUtils.getWorkspacesOfField({
			strategy: currentAccount.mode,
			workspaceIds,
			fieldConfig,
		});
		const filteredValue = value?.filter(
			item => !(item && typeof item === 'object' && item.workspace?.id) ||
			availableWorkspaces.includes(item.workspace.id)
		);

		if (typeof model === 'object' && model !== null && (typeof propertyName === 'string' || typeof propertyName === 'symbol')) {
			try {
				const valueToSet = filteredValue.length && filteredValue || undefined;
				set(model, propertyName, valueToSet);
				if (onFieldChange && typeof onFieldChange === 'function') {
					onFieldChange(model, propertyName, valueToSet);
				}
			} catch (error) {
				console.warn(`Failed to set property '${propertyName}' on model:`, error);
			}
		} else {
			console.warn(`Invalid model or property name: model=${model}, propertyName=${propertyName}`);
		}
	});
};

/**
 * Updates a lookup URL with workspace IDs based on the lookup configuration and workspace strategy
 * @param {Array} workspaces - Array of workspace objects with `id` property or workspace IDs
 * @param {Object} lookupConfig - Lookup configuration object with `link` and optional `data_source` properties
 * @param {Object} currentAccount - Current account object containing mode and workspace strategy information
 * @param {number} [searchStrategyForEntity] - Optional search strategy for the entity (SEARCH_QUERY value)
 * @returns {string} Updated URL with workspace parameters. Returns:
 *   - Original link for global scope fields
 *   - URL with workspace parameters for local/global_and_local scope fields
 *   - Empty string if invalid input (non-array workspaces or missing link)
 */
const updateUrlsWithWorkspaceIds = (workspaces, lookupConfig, currentAccount, searchStrategyForEntity) => {
  const { data_source, link } = lookupConfig || {};
  const strategy = currentAccount?.mode;

  const urlConfig = window.WorkspaceStrategiesUtils.getWorkspaceUrlConfig({
    strategy,
    dataSource: data_source,
    searchStrategyForEntity: searchStrategyForEntity
  });

  const paramName = urlConfig?.paramName;

  // If no workspaces, remove the paramName from the URL and return the link
  if (!workspaces?.length) {
    if (!paramName || !link) return link;
    let updatedLink = link.replace(
      new RegExp(`[?&]${paramName}=[^&#]*`, "g"),
      ""
    ).replace(/[?&]$/, "");
    return updatedLink;
  }

  if (!urlConfig.shouldAddWorkspaceParams) return link;

  const workspaceIds = workspaces.map(ws => ws?.id ?? ws).join(",");
  let updatedLink = link.replace(
    new RegExp(`[?&]${paramName}=[^&#]*`, "g"),
    ""
  ).replace(/[?&]$/, "");
  const separator = updatedLink.includes("?") ? "&" : "?";

  return `${updatedLink}${separator}${paramName}=${workspaceIds}`;
};

/**
 * Determines whether the workspace should be shown for a given field
 * based on feature flags, required fields, and workspace visibility strategy.
 * @param {string} propertyName - The name/identifier of the field being evaluated
 * @param {string|null} dataSource - The data source for custom lookup fields (optional)
 * @param {Object} currentAccount - Current account object with mode and feature flags
 * @returns {boolean} True if workspace should be shown for this field, false otherwise
 */
const shouldShowWorkspaceForField = (propertyName, dataSource, currentAccount) => {
  const isRequiredField = WORKSPACE_REQUIRED_FIELDS.includes(propertyName);
  const hasMultiSelectFeature = currentAccount?.hasTempFeature?.('msp_ws_multi_select');

  const isFieldGlobalInStrategy = (fieldName, isCustomField = false, customDataSource = null) => {
    const strategy = currentAccount.mode;
    const strategyConfig = window.WORKSPACE_STRATEGIES?.[strategy];
    if (!strategyConfig) return false;

    let fieldVisibility = isCustomField && customDataSource
      ? Object.values(strategyConfig.module_fields_visibility)
          .find(field => field.data_source === customDataSource)
      : strategyConfig.module_fields_visibility[`default_${fieldName}`];

    if (!fieldVisibility) return false;

    const searchName = fieldVisibility.name;
    const searchStrategy = strategyConfig.search?.[searchName];
    return searchStrategy === SEARCH_QUERY.GLOBAL;
  };

  if (!currentAccount?.mode) return false;
  if (!(hasMultiSelectFeature || isRequiredField)) return false;

  const isCustomField = !!dataSource;

  return !isFieldGlobalInStrategy(propertyName, isCustomField, dataSource);
};

/**
 * Formats options by adding workspace information and display properties based on field type, data source, and feature flags.
 * For workspace-required fields or when multi-select feature is enabled, adds workspace information to options.
 * Sets display properties like hideWorkspaceInSelected for certain field types.
 * @param {string} propertyName - The field property name being formatted
 * @param {Array} options - Array of option objects to format
 * @param {Array} config - Field configuration array containing field metadata and lookup configurations
 * @param {Object} currentAccount - Current account object with mode and feature flags (hasTempFeature)
 * @returns {Array} Formatted options array with workspace information and display properties added
 */
const formatOptionsWithWorkspace = (propertyName, options, config, currentAccount) => {
	const getDisplayValue = (value) => {
    const angleIndex = value.indexOf('<');
    return angleIndex > 0 ? value.substring(0, angleIndex).trim() : value;
  };

  const fieldConfig = config?.find(f => f.fieldName === propertyName || f.name === propertyName);
  const dataSource = (fieldConfig?.fieldType === 'custom_lookup' || fieldConfig?.fieldType === 'custom_multi_lookup') ? (fieldConfig?.lookupConfig?.data_source || fieldConfig?.dataSource) : null;
  const shouldShowWorkspace = shouldShowWorkspaceForField(propertyName, dataSource, currentAccount);
	const usersLookUp = ['requesters', 'users', 'agents'].includes(LOOKUP_DATA_SOURCE_MAP[dataSource]);

	const canRemoveEmail = usersLookUp && (!currentAccount?.hasTempFeature('msp_ws_multi_select') || window.WorkspaceStrategiesUtils.canRemoveEmail({
		strategy: currentAccount.mode,
		dataSource,
	}));

  return options.map((option) => {
		const displayValue = canRemoveEmail ? option.value || option.name : getDisplayValue(option.value || option.name);
    if (!shouldShowWorkspace) {
      return {
        id: option.id,
        value: option.value || option.name,
				name: option.value || option.name,
				details: option.details,
				email: canRemoveEmail ? undefined : option.email,
				phone: option.phone,
      };
    }

  const workspace = option.workspace || option.workspaces?.[0] || option.belongs_to_workspaces?.[0];

	var filteredOption = {
		...option
	};
	if((!WORKSPACE_REQUIRED_FIELDS.includes(propertyName) && !currentAccount.hasTempFeature('msp_ws_multi_select')) ||!workspace || workspace?.id === GLOBAL_WORKSPACE_DISPLAY_ID) {
		delete filteredOption.workspace;
		filteredOption.value = option.value || option.name;
		filteredOption.email = canRemoveEmail ? undefined : option.email
	}
	else {
		filteredOption.workspace = workspace;
		filteredOption.value = displayValue;
	}
	return filteredOption;
  });
}

/**
 * Creates field actions for form fields that require workspace-specific filtering.
 *
 * This function builds an actions object that provides custom search result filtering
 * for specific field types that need to display workspace-specific results.
 *
 * The overrideSearchResults function:
 * - Filters search results to show only items relevant to the current workspace context
 * - Takes the property name, search options, field definitions, and current account
 * - Uses formatOptionsWithWorkspace utility to format options with workspace information
 * - Ensures users only see search results that are accessible in their workspace scope
 *
 * @param {Array} fields - Array of field configurations
 * @param {Object} fieldNameAlias - Object mapping field names to their aliases
 * @param {Object} currentAccount - Current account object
 * @param {boolean} restrictFieldNameAlias - Whether to restrict field name alias usage
 * @returns {Object} actions - Object mapping field property names to their action handlers
 * @returns {Function} actions[propertyName].overrideSearchResults - Custom search filter function
 */
const createFieldActions = (fields, fieldNameAlias, currentAccount, restrictFieldNameAlias = false) => {
	const actions = {};

	for (const fieldConfig of fields) {
		const { fieldType } = fieldConfig;
		const name = fieldConfig.name ?? fieldConfig.value ?? fieldConfig.fieldName;
		if (FILTER_FIELDS_TO_SHOW_WORKSPACE_NAME.includes(fieldType) && name) {
			const propertyName = restrictFieldNameAlias ? name : (fieldNameAlias?.[name] || name);
			actions[propertyName] = {
				overrideSearchResults: (propertyName, options) =>
				formatOptionsWithWorkspace(propertyName, options, fields, currentAccount)
			};
		}
	}

	return actions;
};

/**
 * Determines whether data source should be included for a field based on workspace strategy and module context.
 * This function centralizes the logic for when data source information should be included in API requests.
 *
 * @param {string|null} dataSource - The data source for custom lookup fields (optional)
 * @param {Object} currentAccount - Current account object with mode
 * @param {string} [module] - Optional module name for module-specific logic
 * @returns {boolean} True if data source should be included for this field, false otherwise
 */
const shouldIncludeDataSourceForField = (dataSource, currentAccount, module = null) => {
	if (!dataSource) return false;
	const strategy = currentAccount?.mode;
	const isLocationField = LOOKUP_DATA_SOURCE_MAP?.[dataSource] === 'locations';
	if (module === 'change' && isLocationField) return true;
	if (strategy === WORKSPACE_STRATEGIES.ITSM && isLocationField) return false;

	return true;
};

/**
 * Extracts workspace IDs from a selected view's queryHash when workspace multiSelect is enabled
 * @param {Object} selectedView - The selected view object with queryHash
 * @param {string} selectedViewType - The type of selected view (queryHash or advancedQueryHash)
 * @returns {Array|null} - Array of workspace IDs or null if not applicable
 */
const getWorkspaceIdsFromSelectedView = (selectedView, selectedViewType) => {
	const queryHash = selectedViewType === FILTER_VIEW_TYPE.BASIC_FILTER ? selectedView.queryHash : selectedView.advancedQueryHash?.all;
	const workspaces = queryHash?.find(query => query.condition === 'workspace_id')?.value;
	return workspaces?.map(withWorkspaceId(id => +id));
};

/**
 * Extracts workspace ID from the current URL path
 * @returns {number|null} - Workspace ID from URL path or null if not found
 */
const getWorkspaceIdFromPath = () => {
	const match = window.location.pathname.match(/\/ws\/(\d+)/);
	return match ? Number(match[1]) : null;
};

export {
	getAutocompleteSearchUrl,
	appendAutoCompleteQueryParams,
	workspaceUrlPrefix,
	handleNonWorkspaceRouteChange,
	isInvalidWsPath,
	WORKSPACE_SPECIFIC_MODULES,
	groupOptionsByWorkspace,
	excludeBusinessAgents,
	filterAgentsByWorkspaceFuntion,
	isITWorkspaceType,
	getPrivilegedWsId,
	sortWorkspaces,
	filterObjectsByKey,
	filterRulesByFields,
	resetFieldValuesByWorkspace,
	updateUrlsWithWorkspaceIds,
	formatOptionsWithWorkspace,
	shouldIncludeDataSourceForField,
	shouldShowWorkspaceForField,
	createFieldActions,
	getWorkspaceIdsFromSelectedView,
	getWorkspaceIdFromPath
};
