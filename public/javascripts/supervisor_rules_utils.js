var FIELDS_FOR_INCLUDE_WORKSPACE_DATA = ["from_email"];
var CLIENT_FIELDS = ["workspace_id"];
var FIELDS_FOR_INCLUDE_WORKSPACE_ID = ['locations', 'location', 'departments', 'department_id'];
var FIELDS_FOR_INCLUDE_MULTIPLE_WORKSPACE_DATA = ['from_email', 'all_users', 'requesters', 'agents'];
var CUSTOM_LOOKUP_FIELDTYPES = ['custom_lookup','custom_multi_lookup'];

// postProcess condition format result
/**
 * Formats the result object into an HTML string for display purposes.
 *
 * @param {Object} result - The result object to format.
 * @param {string} [result.name] - The name of the result.
 * @param {string} [result.value] - The value of the result if name is not provided.
 * @param {Object} [result.workspace] - The workspace object containing client information.
 * @param {string} [result.workspace.name] - The client name within the workspace.
 * @param {string} [result.email] - The email associated with the result.
 * @param {string} [result.phoneNumber] - The phone number associated with the result.
 * @returns {string} The formatted HTML string for display.
 */
var postProcessFormatResult = function(result) {
  var name = result.name || result.value;
  if (window.isMsp) {
    var display_result = "<b>"+ name + "</b>";
    var workspace = _.first(result.belongs_to_workspaces || result.workspaces || []) || result.workspace;
    var clientName = window.isGlobalWorkspace ? workspace && workspace.name : '';
    var additionalData = result.email || result.phoneNumber;
    display_result = `
      <b>${name}</b>
      ${window.isGlobalWorkspace && clientName ? '<span class="autosuggest-clientName">('+clientName+')</span>' : ''}
      ${additionalData ? '<div>'+additionalData+'</div>' : ''}
    `
    return display_result;
  }
  return `<span class="autosuggest-default-name">${name}</span>`;
}

var autoCompleteSelectFormatResult = postProcessFormatResult;

/**
 * Formats the selected result for the autocomplete dropdown.
 *
 * @param {Object} result - The selected result object.
 * @param {string} result.name - The name of the result.
 * @param {Object} [result.workspace] - The workspace object (optional).
 * @param {string} [result.workspace.name] - The client name in the workspace (optional).
 * @param {boolean} [result.workspace.isClientActive=true] - Indicates if the client is active (optional).
 * @returns {string} The formatted HTML string for the selected result.
 */
var autoCompleteSelectFormatSelected = function (result) {
  if (window.isMsp) {
    var workspace = _.first(result.belongs_to_workspaces || result.workspaces || []) || result.workspace;
    var clientName = window.isGlobalWorkspace ? workspace && workspace.name : '';
    var isClientInactive = window.isGlobalWorkspace && workspace ? (workspace.state === 'inactive'): false;
    var additionalData = result.email || result.phoneNumber;
    return `
      <div class="multiline-option-selected"> 
      <span>${result.name}</span>
      ${additionalData ? '&nbsp;<span>'+escapeHtml('<' + additionalData + '>')+'</span>': ''}
      ${window.isGlobalWorkspace && clientName && !additionalData ? '&nbsp;<span>('+clientName+')</span>' : ''}
      ${isClientInactive ? '<i class="tooltip multiline-option-error-icon ficon-warning-circle" title="'+ I18n.t("js_translations.client_deactivated") +'"></i>' : ''}
      </div>
    `
  }
  return result.name;
}


/**
 * Determines if the "Include Workspaces" option can be added based on the field type.
 *
 * @param {string} fieldType - The type of the field to check.
 * @returns {boolean} - Returns true if the "Include Workspaces" option can be added, otherwise false.
 */
var canAddIncludeWorkspaces = function(fieldName, fieldType) {
  return window.isMsp && window.isGlobalWorkspace && (
    _.include(FIELDS_FOR_INCLUDE_WORKSPACE_DATA, fieldName)
  );
}

/**
 * Determines if the "Include Workspace" option can be added based on the field type.
 *
 * @param {string} fieldType - The type of the field to check.
 * @returns {boolean} - Returns true if the "Include Workspace" option can be added, otherwise false.
 */
var canAddWorkspaceStatus = function(fieldName) {
  return window.isMsp && _.include(CLIENT_FIELDS, fieldName); 
}

/**
 * Determines if the "Include Workspace" option can be added based on the field type.
 *
 * @param {string} fieldType - The type of the field to check.
 * @returns {boolean} - Returns true if the "Include Workspace" option can be added, otherwise false.
 */
var canAddIncludeWorkspace = function(fieldName, fieldType) {
  return window.isMsp && window.isGlobalWorkspace && (
    _.include(CUSTOM_LOOKUP_FIELDTYPES, fieldType)
  )
}

/**
 * Determines if the "Belongs to Workspace" option can be added based on the field type.
 *
 * @param {string} fieldType - The type of the field to check.
 * @returns {boolean} - Returns true if the "Include Workspace" option can be added, otherwise false.
 */
var canAddBelongsToMultipleWorkspace = function(fieldType) {
  return window.isMsp && !window.isGlobalWorkspace && _.include(FIELDS_FOR_INCLUDE_MULTIPLE_WORKSPACE_DATA, fieldType)
}

/**
 * Determines if the "Workspace id" option can be added.
 *
 * @param {string} fieldType - The type of the field to check.
 * @returns {boolean} - Returns true if the "Include Workspace" option can be added, otherwise false.
 */
var canAddWorkspaceId = function(fieldType) {
  return (window.isMsp && !window.isGlobalWorkspace && _.include(FIELDS_FOR_INCLUDE_WORKSPACE_ID, fieldType)) || (!window.isMsp && fieldType !== 'department_id');
}

/**
 * Creates a URL builder function for auto-suggest queries based on the provided filter.
 *
 * @param {Object} filter - The filter object containing field type, module name, field name, and data URL.
 * @param {string} filter.field_type - The type of the field (e.g., 'custom_lookup', 'custom_multi_lookup').
 * @param {string} filter.module_name - The name of the module (used for custom lookups).
 * @param {string} filter.field_name - The name of the field (used for custom lookups).
 * @param {string} filter.data_url - The base URL for the data source.
 * @returns {Function} A function that takes a search term and returns a URL with the appropriate query parameters.
 */
var autoSuggestUrlBuilder = function(filter) {
  return function (term) {
    var queryString = `q=${term}`;
    if(window.currentWorkspace.id) {
      var includeWorkspaces = canAddIncludeWorkspaces(filter.data_source || filter.name, filter.field_type);
      var includeWorkspace = canAddIncludeWorkspace(filter.data_source || filter.name, filter.field_type);
      var belongsToMultipleWorkspace = canAddBelongsToMultipleWorkspace(filter.data_source || filter.name);
      var addWorkspaceId = canAddWorkspaceId(filter.data_source || filter.name);
      if (includeWorkspaces) queryString += '&include_workspaces=true';
      else if (includeWorkspace) queryString += '&include_workspace=true';
      var addWorkspaceStatus = canAddWorkspaceStatus(filter.data_source || filter.name);
      if (addWorkspaceStatus) queryString += '&state=active';
      if (belongsToMultipleWorkspace) queryString += `&belongs_to_workspace_id=${window.currentWorkspace.id}`;
      else if (addWorkspaceId) queryString += `&workspace_id=${window.currentWorkspace.id}`;
    }
    if (_.include(CUSTOM_LOOKUP_FIELDTYPES, filter.field_type)){
      queryString += `&module=${filter.module_name}&field_name=${filter.field_name}`
    }
    return filter.data_url + "?" + queryString
  }
}

/**
 * Builds a query object for autocomplete functionality based on the provided filter and search term.
 *
 * @param {Object} filter - The filter object containing field type and other relevant information.
 * @param {string} filter.field_type - The type of the field being filtered.
 * @param {string} filter.module_name - The name of the module (used for custom lookups).
 * @param {string} filter.field_name - The name of the field (used for custom lookups).
 * @param {string} term - The search term for the autocomplete query.
 * @returns {Object} The query object to be used for the autocomplete request.
 */
var autoCompleteQueryBuilder = function(filter, term) {
  let data = { 'q': term }  
  if(window.currentWorkspace.id) {
    var includeWorkspaces = canAddIncludeWorkspaces(filter.data_source || filter.name, filter.field_type);
    var includeWorkspace = canAddIncludeWorkspace(filter.data_source || filter.name, filter.field_type);
    var belongsToMultipleWorkspace = canAddBelongsToMultipleWorkspace(filter.data_source || filter.name);
    var addWorkspaceId = canAddWorkspaceId(filter.data_source || filter.name);
    if (includeWorkspaces) data['include_workspaces'] = true;
    else if (includeWorkspace) data['include_workspace'] = true;
    var addWorkspaceStatus = canAddWorkspaceStatus(filter.data_source || filter.name);
    if (addWorkspaceStatus) data['state'] = 'active';
    if (belongsToMultipleWorkspace) data['belongs_to_workspace_id'] = window.currentWorkspace.id;
    else if (addWorkspaceId) data['workspace_id'] = window.currentWorkspace.id;
  }
  if (_.include(CUSTOM_LOOKUP_FIELDTYPES, filter.field_type)){
    data.module = filter.module_name;
    data.field_name = filter.field_name;
  }
  return data
}

self.CONDITION_FILTER_ADDITIONAL_OPTIONS = {
  postProcessFormatResult,
  autoCompleteSelectFormatResult,
  autoCompleteSelectFormatSelected,
  autoSuggestUrlBuilder,
  autoCompleteQueryBuilder,
}
