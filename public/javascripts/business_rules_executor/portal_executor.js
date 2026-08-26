/**
 * MODULE : Business Rules executor on forms on Portal V2
 *
 * @author: Aseem Aishwarya <aseem.aishwarya@freshworks.com>
 */

!(function ($) {
    // enable to this flag to get logs for debugging or add ?debug=true in URL
    var __DEV__ = Boolean(window.location.search.indexOf("debug=true") > -1);
    // clearing hidden field value will trigger change event...but don't run business rules again for progmatic change
    var CHANGE_TYPE_PROGMATIC = "CHANGE_TYPE_PROGMATIC";
    var CUSTOM_FIELD_TYPES = ["custom_date", "custom_checkbox", "custom_text", "custom_paragraph", "custom_number", "custom_decimal", "custom_dropdown", "nested_field"];   
    var executeRulesEvent;
    var CURRENT_USER_EVALUATE_ON = 'current_user';

    function businessRulesUtils(){
        var flattenObject = function (object) {
            var flattenedObj = {};
            for (var key in object) {
                if (!object.hasOwnProperty(key)) continue;
                var value = object[key];
                if (typeof value === 'object') {
                    jQuery.extend(flattenedObj, flattenObject(value));
                } else {
                    flattenedObj[key] = value;
                }
            }
            return flattenedObj;
        };
        var showToast = function (message) {
            this.toastr = new FSToastr({
                message: message, 
                type: "error"
            }, true);
        };
    
        // remove the existing toast/alert messages
        var clearToast = function () {
            this.toastr && this.toastr.destroy();
        };

        // utility for undefined/null/length empty check
        var isNull = function(item){
            return (typeof (item) == "undefined" || item == null);
        };

        var isEmpty = function(obj){
            return (isNull(obj) || Object.keys(obj).length == 0)
        };

        var isEqual = function(a, b){
            if (a == null || b == null || typeof a == "undefined" || typeof b == "undefined") return a === b;
            if (a.length != b.length){
                return false;
            }
            var size = a.length;
            for (var i = 0; i < a.length; i++) {
                var val = a[i];
                if (!b.includes(val)){
                    return false;
                }
            }
            return true;
        };

        /**
         * Recursively fetch level 2, level 3 field set/remove options and store it horizontally.
         * @param fieldName - Category or Custom Dependant Field Name.
         * @param fieldState - Empty Hash, this will have the output of level 1, level 2, and level 3 values.
         * @param nestedValues - nested configuration from business rules.
         * @param level - starts with 1, recursion breaking point 4.
         */
        var parseNestedOptions = function(fieldName, fieldState, nestedValues, level, actionType) {
            if(level == 4) return;

            var key = (level > 1) ? fieldName + "_level_" + level : fieldName;

            var levelValues = $.map(nestedValues || [], function(item){
                if(item.nested_options) parseNestedOptions(fieldName, fieldState, item.nested_options, level + 1, actionType);

                // if the property is removed, the item is considered removed only if there are no further nested options
                if( (actionType == "populate") || (actionType == "remove" && !item.nested_options) ) return item.display_id;
            });

            fieldState[key] = (fieldState[key] || []).concat(levelValues);
        };

        var parseOptions = function(requiredState, fieldName, fieldType, actionType) {
            var fieldState = requiredState[fieldName];
            if (fieldType == "nested_field" || fieldType == "default_category") {
                var parsedState = {};
                var nestedValues = fieldState[actionType];
                parseNestedOptions(fieldName, parsedState, nestedValues, 1, actionType);
                requiredState[fieldName][actionType] = parsedState[fieldName];
                requiredState[fieldName + "_level_2"] = requiredState[fieldName + "_level_2"] || { visible: requiredState[fieldName]["visible"], mandatory: requiredState[fieldName]["mandatory"], editable: requiredState[fieldName]["editable"], field_type: "nested_child" };
                requiredState[fieldName + "_level_2"][actionType] = parsedState[fieldName + "_level_2"];
                requiredState[fieldName + "_level_3"] = requiredState[fieldName + "_level_3"] || { visible: requiredState[fieldName]["visible"], mandatory: requiredState[fieldName]["mandatory"], editable: requiredState[fieldName]["editable"], field_type: "nested_child" };
                requiredState[fieldName + "_level_3"][actionType] = parsedState[fieldName + "_level_3"];
                return parsedState[fieldName];
            } else if (fieldState[actionType] === null){
                return null;
            } else {
                return fieldState[actionType];
            }
        };

        var fetchOptionValue = function(option, optionValue, fieldName, isCustomOrNestedField){
            if (isCustomOrNestedField){
                optionValue = jQuery(option).attr("data-display-id");
            }
            return parseInt(optionValue);
        };

        var isDefaultField = function(allFields, fieldName){
            var fieldData = allFields.find(function(field){
                return field.field_name===fieldName;
            })

            return fieldData && fieldData.default;
        }

        return {
            flattenObject: flattenObject,
            showToast: showToast,
            clearToast: clearToast,
            isNull: isNull,
            isEmpty: isEmpty,
            isEqual: isEqual,
            parseNestedOptions: parseNestedOptions,
            parseOptions: parseOptions,
            fetchOptionValue: fetchOptionValue,
            isDefaultField: isDefaultField
        }
    }

    window.BusinessRules = function (businessRules, fields, user_details, configs, workspace_details) {
        this.businessRules = businessRules;
        this.fields = fields;
        this.currentUserData = user_details || {};
        this.workspaceData = workspace_details || {};
        this.formSelector = configs["formSelector"];
        this.submitSelector = configs["submitSelector"];
        this.moduleName = configs["moduleName"];
        this.fieldStates = {};
        this.currentTicket = configs["current_ticket"] || {};
        this.systemData = configs["systemData"] || {};
        this.formType = configs["form_type"] || "";
        this.eventsNameSpace = ".BUSINESS_RULES";
        this.utils = businessRulesUtils();
        this.showOrHideBRConfigured;
        if (__DEV__) console.log('options', configs);
    };


    BusinessRules.prototype = {
        /**
         * utilities to perform atomic actions
         * NOTE: we may needs to expose these methods outside for custom-implementation specific to page
         * */

        init: function () {
            this.cacheDOM();
            this.createModuleObjects();
            // event listeners for form fields and submit button
            this.startValidator();
            this.verifyRulesOnSubmit();
            this.resetNestedFields()
            // execute the business rules on form-load initially
            this.executeBusinessRules();
        },

        cacheDOM: function () {
            this.$form = jQuery(this.formSelector);
            this.$submitBtn = jQuery(this.submitSelector);
        },

        addAssociationsDefaultState: function(){
            this.fieldStates["attachment_ids"] = {visible: true, editable: true, mandatory: false};
            this.fieldStates["config_item_ids"] = {visible: true, editable: true, mandatory: false};
            this.fieldStates["edit_service_item"] = {};
            this.fieldStates["search_requester"] = {editable: true};
            this.fieldStates["search_cc"] = {editable: true};
        },

        createModuleObjects: function(){
            var allFields = this.fields;
            var currentObj = this.utils.flattenObject(this.currentTicket);
            var currentField = {};
            for(var i=0; i<allFields.length; i++){
                currentField = allFields[i];
                this.currentTicket[currentField.field_name] = currentObj[currentField.field_name] || currentField.value;
                if(currentField.nested_ticket_fields && currentField.nested_ticket_fields.length){
                    for(var j=0; j<currentField.nested_ticket_fields.length; j++){
                        var currentChildField = currentField.nested_ticket_fields[j];
                        this.currentTicket[currentChildField.field_name] = currentObj[currentChildField.field_name] || currentChildField.value;
                    }
                }
                this.fieldStates[currentField.field_name] = {
                    field_type: currentField.field_type,
                    visible: this.visiblityOfField(currentField), 
                    editable: currentField.editable_in_portal, 
                    mandatory: currentField.required_in_portal,
                    choices: currentField.choices
                }
            }
            this.addAssociationsDefaultState();
        },

        // content fields will be visible in new page when only editable_in_portal is true and visible_in_portal is false in all cases.
        visiblityOfField: function(currentField){
         
          if(this.formType == "new_form"){
           return (currentField.field_type == "custom_content") ? currentField.editable_in_portal : (currentField.visible_in_portal && currentField.editable_in_portal)
          }
          else{
           return currentField.visible_in_portal;
           } 
        },

        // adding on change listeners to form elements
        startValidator: function () {
            this.startValidatorWithContainer(this.formSelector);
        },

        startValidatorWithContainer: function (selector) {
            // Event configurations for various input and select elements
            var eventsConfig = [
                { event : "blur", selector: selector + " input[type='text']:not(.search-select), textarea" },
                { event : "change", selector : selector + ' select, '+ selector +' input[type="checkbox"], ' + selector+ " input.hasDatePicker" },
                { event : "update", selector : selector + " .custom_lookup.autocomplete_dropdown div[data-power-select-id], .custom_multi_lookup.autocomplete_dropdown div[data-power-select-id], .default_department.autocomplete_dropdown div[data-power-select-id]" },
                { event : "update", selector : selector + " .default_department.autocomplete_dropdown button.lookup-field-clear, .custom_lookup.autocomplete_dropdown button.lookup-field-clear" }
            ]

            // Preserve the previous executeRulesEvent handler.
            var previousExecuteRulesEvent = executeRulesEvent;
             executeRulesEvent = this.triggerRules.bind(this);

            // Function to add or replace event listeners.
            function setEventListeners(elements, event, oldHandler, newHandler){
                for (var i = 0; i < elements.length; i++) {
                    // Remove the old event handler only if it's defined
                    if(oldHandler){
                        elements[i].removeEventListener(event,oldHandler);
                    }
                    elements[i].addEventListener(event, newHandler);
                }
            }

            // Iterate through the event configurations to replace listeners
            for(var i = 0; i < eventsConfig.length; i++) {
                var config = eventsConfig[i];
                setEventListeners(document.querySelectorAll(config.selector), config.event, previousExecuteRulesEvent, executeRulesEvent);
            }
        },

        triggerRules: function(event, params){
            if ((params && params === CHANGE_TYPE_PROGMATIC) || (event.detail === CHANGE_TYPE_PROGMATIC)) {
                if (__DEV__) console.log("ignoring progmatic change");
                return;
            }
            var node = jQuery(event.target);
            if(event.target.classList.contains('lookup-field-clear')){
                node = jQuery(event.target).siblings().eq(1);
            }
            if(node.data("field-name")){
                this.executeBusinessRules();
            }
        },

        verifyRulesOnSubmit: function () {
            // TODO: if the selector invalid..handle that case
            // Preventing form submit till all the business rules are executed
            this.$submitBtn.on("click" + this.eventsNameSpace, jQuery.proxy(function (event) {
                    var isValidForm = this.$form.valid();
                    if (__DEV__) console.log('isValidForm : ', isValidForm);
                    if (isValidForm) {
                        var hasExceptions = this.executeValidationRules();
                        if (__DEV__) console.log('hasExceptions : ', hasExceptions);
                        if (hasExceptions) {
                            // prevent the default form submit click
                            event.preventDefault();
                            event.stopPropagation();
                        }
                    }
                }, this)
            )
        },

        /** in on-load & on-change we have to run all non-validation rules and updates the DOM with actions */
        executeBusinessRules: function () {
            var rules = this.businessRules;
            var formJson = this.getFormJson();
            var requiredState = this.fieldStates; // use cloneDeep(this.fieldStates) for form fields coupled state approach
            for (var i = 0; i < rules.length; i++) {
                var rule = rules[i];
                // here only check non - validations rules and mutate the requiredState
                if (!rule.is_validation) {
                    var condition = rule.condition_data,
                        action = rule.action_data.action,
                        reverse = rule.is_reversible;
                    if (__DEV__) {
                        console.group("Executing Rule :", i + 1, " Reversible :", reverse);
                    }
                    if (this.processConditions(condition, formJson)) {
                        // process actions when condition satisfies
                        this.processActions(action, requiredState, false);
                    } else if (reverse) {
                        // do reverse_actions
                        this.processActions(action, requiredState, true);
                    }
                    if (__DEV__) console.groupEnd();
                }
            }
            // TODO: generate diff b/w earier states and current state...only update them to prevent DOM updations
            if (__DEV__) console.log('Final requiredState : ', requiredState);
            this.updateFieldStates(requiredState, formJson);
        },

        // process the conditions and tell if given conditions list is satisfied or not
        processConditions: function (condition, formJson) {
            if (__DEV__) console.log("Conditions :", condition);
            var is_conditions_satisfied = false;
            // currently only one condition will be there


            var any = condition.any;
            var all = condition.all;
            var j = 0;
            if (any) {
                for (j = 0; j < any.length; j++) {
                    var anyCondition = any[j];
                    if (this.isConditionSatisfied(anyCondition, formJson)) {
                        is_conditions_satisfied = true;
                        break;
                    }
                }
            } else if (all) {
                for (j = 0; j < all.length; j++) {
                    var allCondition = all[j];
                    is_conditions_satisfied = this.isConditionSatisfied(allCondition, formJson);
                    if (!is_conditions_satisfied) break;
                }
            } else {
                // allowing empty condition blocks rules, actions executions for on load/change
                is_conditions_satisfied = true;
            }

            if (__DEV__) console.log(
                "Conditions Satisfied : ",
                is_conditions_satisfied
            );
            return is_conditions_satisfied;
        },

        conditionEvaluationState: function(condition) {
            if((condition.evaluate_on === CURRENT_USER_EVALUATE_ON) && (condition.satisfied !== undefined)) {
                // If a logged-in user condition involves sensitive fields, it will be evaluated in the backend, and the result will be sent in the 'satisfied' property.
                if (__DEV__) {
                    console.log('Comparing values :', {
                        "Lhs": condition.value,
                        "Rhs": 'sensitive info - unable to display',
                        "Operator": condition.operator
                    }, " Result : ", condition.satisfied);
                }
                return condition.satisfied;
            }
        },

        // receives a individual block of condition
        isConditionSatisfied: function (condition, formJson) {
            var conditionEvaluationState = this.conditionEvaluationState(condition);
            if (conditionEvaluationState !== undefined) {
                return conditionEvaluationState;
            }
            var currentUserData = this.currentUserData, currentTicket = this.currentTicket;
            const workspaceData = Object.assign(
                {},
                (this.workspaceData &&
                  this.workspaceData.metadata &&
                  this.workspaceData.metadata.custom_fields) ||
                  {},
                {
                  email_domain:
                    (this.workspaceData &&
                      this.workspaceData.metadata &&
                      this.workspaceData.metadata.email_domains) ||
                    [],
                }
              );
            var systemData = this.systemData;
            var is_condition_satisfied = false;
            var name = condition.name,
                operator = condition.operator,
                value = condition.value,
                evaluate_on = condition.evaluate_on;
            var field_type = this.fieldStates[name] ? this.fieldStates[name]["field_type"] : '';
            var node_value;
            switch (evaluate_on) {
                case "current_user":
                    node_value = currentUserData[name];
                    break;
                case "current_entity":
                    node_value = field_type === "custom_date" ? Date.parse(new Date(currentTicket[name])).toString(getDateFormat('datetime_placeholder').toLowerCase().replace(/m/g, 'M')) : currentTicket[name];
                    break;
                case "requester":
                    node_value = currentTicket["requester"][name];
                    break;
                case "ticket":
                    node_value = formJson[name];
                    break;
                case "system":
                    node_value = systemData[name];
                    break;
                case "workspace":
                    // In case of workspace field, for custom fields we need to check for name with 'cf_' prefix
                    node_value = workspaceData[name] || workspaceData[name.replace('cf_', '')];
                    break;
            }
            value = value || "";
            node_value = node_value || "";
            if(name == "approval_status"){
                node_value = jQuery('#approval_status').val() || "";
                node_value = node_value.split(",");
            }
            var serviceRequestId;
            if(currentTicket.requested_catalog_items && currentTicket.requested_catalog_items.length){
                // The first item's service_request_id can be used to determine other items that belong to the current ticket.
                serviceRequestId = currentTicket.requested_catalog_items[0].service_request_id;
            }
            var valueString = String(value).toLowerCase();
            var nodeValueString = String(unescapeHtml(String(node_value))).toLowerCase();
            var valueNumber = Number(value);
            var nodeValueNumber = node_value === '' ? NaN : Number(node_value);
            var startDate, endDate, selectedDate, i = 0;
            try {
                // TODO: we need user fields meta as well to get proper field_type. below condition won't work for logged in user date conditions except is_in_the_range
                if (field_type === "custom_date" || operator === "is_in_the_range") {
                    selectedDate = node_value && Date.parseExact(node_value, DateUtils.DATE_PARSE_STRING).getTime();
                    if (Array.isArray(value)) {
                        startDate = new Date(value[0]).getTime();
                        endDate = new Date(value[1]).getTime();

                        if (selectedDate >= startDate  && selectedDate <= endDate) {
                            is_condition_satisfied = true;
                        }
                    } else {
                        startDate = new Date(value).getTime();
                        if (operator === "is" && startDate == selectedDate) {
                            is_condition_satisfied = true;
                        } else if (operator === "is_not" && startDate != selectedDate) {
                            is_condition_satisfied = true;
                        } else if (operator === "greater_than_or_eql" && selectedDate >= startDate) {
                            is_condition_satisfied = true;
                        } else if (operator === "less_than_or_eql" && selectedDate <= startDate) {
                            is_condition_satisfied = true;
                        } else if (operator === "greater_than" && selectedDate > startDate) {
                            is_condition_satisfied = true;
                        } else if (operator === "less_than" && selectedDate < startDate) {
                            is_condition_satisfied = true;
                        } else if (operator === "is_empty" && !nodeValueString.trim()) {
                            is_condition_satisfied = true;
                        } else if (operator === "is_not_empty" && !!nodeValueString.trim()) {
                            is_condition_satisfied = true;
                        }
                    }
                } else if (operator === "not_selected" && nodeValueNumber !== 1 &&  nodeValueString!=="on") { // checkbox conditions not_selected , selected
                    is_condition_satisfied = true;
                } else if (operator === "selected" && (nodeValueNumber === 1 || nodeValueString==="on")) {
                    is_condition_satisfied = true;
                } else if (operator === "is") {
                    if (Array.isArray(node_value) && typeof value === "string") {
                        // Array to string comparison - check if any element equals the value
                        is_condition_satisfied = node_value.find(function(node_val){ return String(node_val).toLowerCase() === valueString; }) !== undefined;
                    } else {
                        // Default string comparison
                        is_condition_satisfied = nodeValueString === valueString;
                    }
                } else if (operator === "is_not") {
                    if (Array.isArray(node_value) && typeof value === "string") {
                        // Array to string comparison - check if no element equals the value
                        is_condition_satisfied = node_value.find(function(node_val){ return String(node_val).toLowerCase() === valueString; }) === undefined;
                    } else {
                        // Default string comparison
                        is_condition_satisfied = nodeValueString !== valueString;
                    }
                    // number based conditions
                } else if (operator === "greater_than_or_eql" && nodeValueNumber >= valueNumber) {
                    is_condition_satisfied = true;
                } else if (operator === "less_than_or_eql" && nodeValueNumber <= valueNumber) {
                    is_condition_satisfied = true;
                } else if (operator === "greater_than" && nodeValueNumber > valueNumber) {
                    is_condition_satisfied = true;
                } else if (operator === "less_than" && nodeValueNumber < valueNumber) {
                    is_condition_satisfied = true;
                } else if (operator === "starts_with") {
                    if (Array.isArray(node_value)) {
                        // Array handling - check if any element starts with the value
                        is_condition_satisfied = node_value.find(function(node_val){ 
                            return String(node_val).toLowerCase().trim().indexOf(valueString) === 0; 
                        }) !== undefined;
                    } else {
                        // Default string handling
                        is_condition_satisfied = nodeValueString.trim().indexOf(valueString) === 0;
                    }
                } else if (operator === "ends_with") {
                    if (Array.isArray(node_value)) {
                        // Array handling - check if any element ends with the value
                        is_condition_satisfied = node_value.find(function(node_val){ 
                            return String(node_val).toLowerCase().trim().endsWith(valueString); 
                        }) !== undefined;
                    } else {
                        // Default string handling
                        is_condition_satisfied = nodeValueString.trim().endsWith(valueString);
                    }
                } else if ((operator === "contains" || operator === "includes") && node_value) {
                    // three are 3 possible cases, string to array search, array to string search, array to array search
                    if (Array.isArray(value) && Array.isArray(node_value)) {
                        for (i = 0; i < value.length; i++) {
                            if (node_value.indexOf(value[i]) !== -1 || node_value.indexOf(String(value[i])) !== -1 || node_value.indexOf(Number(value[i])) !== -1) {
                                is_condition_satisfied = true;
                                break;
                            }
                            if(name == "requested_catalog_items"){
                                for(j = 0; j < node_value.length; j++){
                                    /**
                                     * If a child item is created as a separate ticket, the business rule does not automatically check 
                                     * those items when we have "includes" or "does not include" conditions for the parent item. To address this,
                                     * we can identify the separately created child items by using the service-request-id. 
                                     * Parent and bundled items will have same id but separate child ticket will have different 
                                     * service-request-id
                                     */
                                    if((node_value[j]["item_id"] == value[i]) && (node_value[j]["service_request_id"] == serviceRequestId)){
                                        is_condition_satisfied = true;
                                        break;
                                    }
                                }
                            }
                        }
                    } else if (typeof value === "string") { 
                        if (Array.isArray(node_value) && node_value.find(function(node_val){ return node_val == value; })){
                            is_condition_satisfied = true;
                        } else if (node_value.indexOf(value) !== -1){
                            is_condition_satisfied = true;
                        }
                    } else if (Array.isArray(value) && value.find(function(val){return val == node_value; })) {
                        is_condition_satisfied = true;
                    }
                } else if (operator === "does_not_contain" || operator === "does_not_include") {
                    if (Array.isArray(value) && Array.isArray(node_value)) {
                        is_condition_satisfied = true;
                        for (i = 0; i < value.length; i++) {
                            if (node_value.indexOf(value[i]) !== -1 || node_value.indexOf(String(value[i])) !== -1 || node_value.indexOf(Number(value[i])) !== -1) {
                                is_condition_satisfied = false;
                                break;
                            }
                            if(name == "requested_catalog_items"){
                                for(j = 0; j < node_value.length; j++){
                                    //To ensure the catalog items belong to parent ticket
                                    if((node_value[j]["item_id"] != value[i]) && (node_value[j]["service_request_id"] == serviceRequestId)){
                                        is_condition_satisfied = false;
                                        break;
                                    }
                                }
                            }
                        }
                    } else if (typeof value === "string") {
                            if (Array.isArray(node_value) && !node_value.find(function(node_val){ return node_val == value; })){
                                is_condition_satisfied = true;
                            } else if (node_value.indexOf(value) === -1){
                                is_condition_satisfied = true;
                            }
                    } else if (Array.isArray(value) && !value.find(function(val){return val == node_value; })) {
                        is_condition_satisfied = true;
                    }
                } else if (operator === "is_empty" && !nodeValueString.trim()) {
                    is_condition_satisfied = true;
                } else if (operator === "is_not_empty" && !!nodeValueString.trim()) {
                    is_condition_satisfied = true;
                }
            } catch (e) {
                if (__DEV__) console.log('exceptions while condition evaluation', e, condition);
            }
            if (__DEV__) console.log('Comparing values :', {
                "Lhs": value,
                "Rhs": node_value,
                "Operator": operator
            }, " Result : ", is_condition_satisfied);
            return is_condition_satisfied;
        },

        /* Invoked after evaluation of business rule conditions.
         Reversal flag indicates, we need to perform the reversal operation. It will be true, when condition evaluates to false.
         Performs actions when a BusinessRule condition evaluate to true.
           Ex: Mandate action makes a field mandatory.
         Performs reversal when a BusinessRule condition evaluates to false.
           Ex: Mandate action reverses the field property to un-mandatory.
         An XOR operator is used to toggle the expected behaviour upon reversal. */
        processActions: function (actions, requiredState, reversal) {
            if (__DEV__) {
                console.group("Performing Actions");
                console.log("Actions :", actions);
            }
            for (var i = 0; i < actions.length; i++) {
                var action = actions[i];
                var actionName = action["property"], fieldNames = action["name"];
                for (var j = 0; j < fieldNames.length; j++) {
                    var fieldName = fieldNames[j];
                    var field = requiredState[fieldName];
                    if (!field) continue;
                    /**
                     * In requester - portal, if business rule configured as below,
                     * action: show/enable -> show the (clickable) button
                     * action: hide/disable -> hide the button 
                    */
                    var shouldEnableEditItem = (actionName === "enable" && fieldName == "edit_service_item");
                    var shouldDisableEditItem = (actionName === "disable" && fieldName == "edit_service_item");
                    var canEditSharedTicketFields = !TEMP_FLAGS.agent_ticket_sharing || this.currentTicket.is_accessible_without_share;
                    canEditSharedTicketFields = canEditSharedTicketFields === undefined ? true : canEditSharedTicketFields; // canEditSharedTicketFields is undefined for new ticket
										if (actionName === "hide" || shouldDisableEditItem) {
                        field["visible"] = false !== reversal;
                    } else if (actionName === "show" || shouldEnableEditItem) {
                        field["visible"] = true !== reversal;
                    // restrict BR enable on archived tickets
                    } else if (actionName === "enable" && !this.currentTicket.archived) {
                        field["editable"] = canEditSharedTicketFields && (true !== reversal);
                    } else if (actionName === "disable") {
                        field["editable"] = canEditSharedTicketFields && (false !== reversal);
                    } else if (actionName === "mandate" && field["visible"] && field["editable"]) {
                        field["mandatory"] = true !== reversal
                    } else if (actionName === "unmandate") {
                        field["mandatory"] = false !== reversal;
                    } else if (actionName === "populate") {
                        if (reversal) {
                            field["populate"] = null;
                        } else {
                            field["populate"] = action["values"];
                            field["remove"] = null;
                        }
                    } else if (actionName === "remove") {
                        if (reversal){
                            field["remove"] = null;
                        } else {
                            field["remove"] = (field["remove"] || []).concat(action["values"]);
                        }
                    }
                }
            }
            if (__DEV__) {
                console.log('RequiredState >>>', requiredState);
                console.groupEnd();
            }
        },

        populateDropdownOptions: function(fieldName, populateOptionsList, removeOptionsList, fieldType, parentFieldName){

            var isCustomField = (fieldType == 'custom_dropdown');
            var isNestedField = ((fieldType == 'default_category') || (fieldType == 'nested_field') || (fieldType == "nested_child"));
            var isNestedChild = (fieldType == "nested_child");
            var isCustomOrNestedField = (isCustomField || isNestedField);
            var isStatusField = (fieldType == "default_status");
            var isMultiSelect = (fieldType == 'custom_multi_select_dropdown');
            var isLookupField = (fieldType == "custom_multi_lookup") || (fieldType == "custom_lookup_bigint") || (fieldType == "custom_lookup") ;
            var isWorkspaceField = (fieldType == "default_workspace");
            var Utils = this.utils;
            var isPopulateEmpty = Utils.isEmpty(populateOptionsList);
            var isRemoveEmpty = Utils.isEmpty(removeOptionsList);
            if (isNestedChild){
                var parentPopulateOptionsList = this.fieldStates[parentFieldName]["populate"];
                var parentRemoveOptionsList = this.fieldStates[parentFieldName]["remove"];
                isPopulateEmpty = isPopulateEmpty && Utils.isEmpty(parentPopulateOptionsList);
                isRemoveEmpty = isRemoveEmpty && Utils.isEmpty(parentRemoveOptionsList)
            }

            // Return if not a dropdown field (OR) Global choices does not exist (i.e. component-ization/department search)
            var globalChoices = this.fieldStates[fieldName]["choices"];
            if (Utils.isEmpty(globalChoices) || (FEATURES.department_search && fieldType == 'default_department') || fieldType == "default_ticket_type" || (typeof populateOptionsList == "undefined" && typeof removeOptionsList == "undefined")) {
                if (isNestedChild) {
                    if(isPopulateEmpty && isRemoveEmpty){
                        return;
                    }
                } else {
                    return;
                }
            }

            // special handling for location lookups
             if (isLookupField) {
                populateOptionsList = jQuery.map(
                    populateOptionsList,
                    function(option) { return String(option); }
                );
                removeOptionsList = jQuery.map(
                    removeOptionsList,
                    function(option) { return String(option); }
                );
            }

            // refers to the index of id for DEFAULT DROPDOWNS & index of display_id for CUSTOM DROPDOWNS of html_unescaped_choices
            var idOrDisplayIdIndex = 1;
            if (isCustomOrNestedField) {
                idOrDisplayIdIndex = 3;
            } else if (isMultiSelect){
                idOrDisplayIdIndex = 0;
            }

            // Refers to ID/DISPLAY-ID list of global choices.
            var globalChoiceIdsList = $.map(globalChoices, function(item) {
                if (isStatusField) {
                    return item["status_id"];
                }
                else if(isLookupField || isWorkspaceField){
                     return item['id'];
                }
                return item[idOrDisplayIdIndex];
            }); // underscore js is not supported in v2 portal

            var node = this.$form.find('[data-field-name="' + fieldName + '"]');
            var options = node["children"]();
            var currentOptionList = $.map(options, function(option){
                if(isLookupField){
                   optionValue = option.value;
                }
                else{
                   optionValue = Utils.fetchOptionValue(option, option.value, fieldName, isCustomOrNestedField)
                }
                if (!isNaN(optionValue)) {
                    return optionValue;
                }
            });

            // Return if no populate or remove actions defined
            if (isPopulateEmpty && isRemoveEmpty && (globalChoiceIdsList.length == currentOptionList.length)) {
                return;
            }

            // for set options + remove options use case
            if (!isPopulateEmpty){
                globalChoiceIdsList = populateOptionsList;
            } else if (isNestedChild){
                globalChoiceIdsList = currentOptionList;
            }

            if (removeOptionsList && removeOptionsList.length > 0) {
                globalChoiceIdsList = globalChoiceIdsList.filter(function(item){return !removeOptionsList.includes(item)});
            }

            var optionsToBeRemoved = [];
            var optionsToBeAdded = [];
            var selectedOption = jQuery(node).find(":selected");
            var valueOfSelectedOption = Utils.fetchOptionValue(selectedOption, selectedOption.val(), fieldName, isCustomOrNestedField);

            optionsToBeRemoved = currentOptionList.filter(function(item){return !(globalChoiceIdsList && globalChoiceIdsList.includes(item))}) || [];
            if(isNestedChild && removeOptionsList){
                optionsToBeRemoved = optionsToBeRemoved.concat(removeOptionsList);
            }

            if (optionsToBeRemoved.length > 0) {
                for (var i = 0; i < options.length; i++) {
                    var option = options[i];
                     if (!option.value) continue; // handle the blank option
                    if(isLookupField){
                        var optionIdValue =  currentOptionList.find(function(choice) { return choice == option.value; });
                        if (!optionIdValue) continue;
                        if ((optionsToBeRemoved.indexOf(optionIdValue) !== -1)) { 
                            option.remove();
                            currentOptionList = currentOptionList.filter(function(option) { return option != optionIdValue; });
                        }
                    }
                    else{
                        // if dropdown value is not permitted, then remove it.
                        var optionValue = parseInt((isCustomOrNestedField ? jQuery(option).attr("data-display-id") : option.value));
                        if(optionsToBeRemoved.includes(optionValue)){
                            option.remove();
                        }
                   }
                }
                if (isNestedField && includesElement(optionsToBeRemoved, valueOfSelectedOption)) {
                    setTimeout(jQuery.proxy(function() {
                        var dependentFieldName = fieldName.includes("_level_2") ? parentFieldName + "_level_3" : fieldName + "_level_2";
                        this.setFieldVisibleStatus(dependentFieldName, false, 'nested_child');
                    }, this), 500);
                }
                else if(isNestedChild && Utils.isEqual(currentOptionList, optionsToBeRemoved)){
                    setTimeout(jQuery.proxy(function () {
                        this.setFieldVisibleStatus(fieldName, false, 'nested_child');
                        this.setFieldMandatoryStatus(fieldName, false, 'nested_child');
                    }, this), 500);
                }
            }

            // Add Missing Options
            if ((fieldType == "default_agent" && !Utils.isEmpty(jQuery('#helpdesk_ticket_group_id').val())) || isNestedChild){
                optionsToBeAdded = [];
            } else {
                if(isWorkspaceField) {
                    globalChoiceIdsList = globalChoiceIdsList.filter(function(item){return item !== ''});
                }
                optionsToBeAdded = globalChoiceIdsList.filter(function(item){return !currentOptionList.includes(item)});
            }
            if (optionsToBeAdded.length > 0){
                var valueOfPreviousOption = valueOfSelectedOption;
                var previousOption = selectedOption.closest('body').length ? selectedOption : null;;
                for (var i = 0; i < optionsToBeAdded.length; i++){
                    var optionProperties = $.grep(globalChoices, function(obj){
                        if(isStatusField){
                            return obj["status_id"] == optionsToBeAdded[i];
                        }
                        else if(isLookupField || isWorkspaceField){
                            return obj["id"] == optionsToBeAdded[i];
                        }
                        return obj[idOrDisplayIdIndex] == optionsToBeAdded[i]
                    })[0];

                    if(Utils.isEmpty(optionProperties)){
                        continue;
                    }
                    if(!optionProperties) continue;
                    if(isLookupField){
                       this.addLocationDropdownOption(node, optionProperties, "id"); 
                    }
                    /**
                     * Sample optionProperties Arr:
                     * optionProperties = ['First option', 'Translated value of "First option"']
                     * Note: If translation is not present for the option both the index 0 & 1 will be the same
                     * optionProperties = ['First option', 'First option'] (No translations found)
                     */
                    var valueOfCurrentOption = optionProperties[0];
                    var text = optionProperties[1];
                    if(isStatusField){
                        valueOfCurrentOption = optionProperties["status_id"];
                        text = optionProperties["customer_display_name"];
                    } else if (isMultiSelect){
                        text = optionProperties[1];
                        valueOfCurrentOption =  optionProperties[0];
                    }
                    else if (isWorkspaceField) {
                        text = optionProperties['name'];
                        valueOfCurrentOption =  optionProperties['id'];
                    }
                    else if (this.utils.isDefaultField(this.fields, fieldName)){
                        valueOfCurrentOption =  optionProperties[1];
                        text = optionProperties[0];
                    }

                    var optObj = new Option(unescapeHTMLEntities(text), valueOfCurrentOption);
                    if(isCustomField){
                        optObj.setAttribute('data-option-id', optionProperties[idOrDisplayIdIndex-1]);
                        optObj.setAttribute('data-display-id', optionProperties[idOrDisplayIdIndex]);
                    } else if (isNestedField){
                        optObj.setAttribute('data-display-id', optionProperties[idOrDisplayIdIndex]);
                    } else if (isMultiSelect){
                        optObj.setAttribute('data-option-id', valueOfCurrentOption);
                    }
                    else if(fieldName === "workspace_id") {
                        var wsLogoData = optionProperties.logo_attributes;
                        optObj.setAttribute('data-logo-url', wsLogoData['data-logo-url']);
                        optObj.setAttribute('data-logo-id', wsLogoData['data-logo-id']);
                        optObj.setAttribute('data-logo-present', wsLogoData['data-logo-present']);
                    }

                    if (isMultiSelect || !previousOption) {
                        node.append(optObj);
                    } else if(!isLookupField) {
                        if (isNaN(valueOfPreviousOption) || valueOfCurrentOption > valueOfPreviousOption){
                            previousOption.after(optObj);
                        } else {
                            previousOption.before(optObj);
                        }
                        valueOfPreviousOption = valueOfCurrentOption;
                        previousOption = optObj;
                    }
                }
            }

            if(optionsToBeRemoved.length > 0 || optionsToBeAdded.length > 0 && !isNestedChild){
                if (__DEV__) console.log('Set or Remove options updated for ', fieldName );
                
                if(isWorkspaceField) {
                    // if selected value is present, refresh powerselect and prevent fetching workspace fields
                    if(!valueOfSelectedOption || jQuery(node).find("option[value='"+valueOfSelectedOption+"']").length)
                        triggerEvent(node[0], 'change', CHANGE_TYPE_PROGMATIC);
                    else
                        triggerEvent(node[0], 'change'); // refresh and fetch workspace fields
                }
                else{
                    node.trigger("change", CHANGE_TYPE_PROGMATIC);
                }
            }
        },

        addLocationDropdownOption: function(node, optionProperties, propKey) {
            var optionLabel = optionProperties["text"];
            var optionValue = optionProperties[propKey];
            var optionChildren = optionProperties["children"];
            var optionParent = optionProperties["parent"];
            var optionDepthClass = optionProperties["depth"];

            var optObj = new Option(optionLabel, optionValue)
            optObj = jQuery(optObj).addClass(optionDepthClass);

            var selector = 'option[value="' + optionParent + '"]';
            var anchorElement = node.find(selector);

            if (anchorElement.length) return anchorElement.after(optObj);

            for (var i = 0; i < optionChildren.length; ++i) {
                anchorElement = node.find('option[value="' + optionChildren[i] + '"]');
                if (anchorElement.length) break;
            }
            anchorElement.length ? anchorElement.before(optObj) : node.append(optObj);
        },

        //  utility to perform mandating/un-mandating field
        setFieldMandatoryStatus: function (fieldName, isMandatory, fieldType) {
            var node = this.$form.find('[data-field-name="' + fieldName + '"]');
            var labelNode = this.$form.find('[data-field-label="' + fieldName + '"]');
            if(fieldType == 'custom_lookup' || fieldType == 'custom_multi_lookup'){
                var _node = jQuery(node).find("input.autocomplete-mask-element");
                // location lookup fields are having select > option markup; so, checking field existance
                if (_node.length) node = _node;
            }
            
            var isMandateBefore = node.hasClass("required");

            node[isMandatory ? "addClass" : "removeClass"]("required");
            isMandatory ? node.attr("aria-required",isMandatory) : node.removeAttr("aria-required required");
            // removes the error red color border for field
            if (!isMandatory) node.removeClass("error");

            // date time fields handling
            if (fieldType === "custom_date") {
                var dateNode = this.$form.find('[data-field-name="' + fieldName + '_date"]');
                labelNode = this.$form.find('[data-field-label="' + fieldName + '_date"]');
                isMandateBefore = dateNode.hasClass("required");
                dateNode[isMandatory ? "addClass" : "removeClass"]("required");
                if (!isMandatory) dateNode.removeClass("error");

                var timeNode = this.$form.find('[data-field-name="' + fieldName + '_time"]');
                timeNode[isMandatory ? "addClass" : "removeClass"]("required");
                if (!isMandatory) timeNode.removeClass("error");
            }

            if(fieldName === "attachment_ids"){
                var attachmentSection = jQuery('.description-card .attach-show-container, .ticket-field.attachment');
                
                attachmentSection[isMandatory ? "addClass" : "removeClass"]("mandate-attachment-section");
                attachmentSection.find('input[type="file"]')[isMandatory ? "addClass" : "removeClass"]("mandate-attachment-input");
                
                if(attachmentSection.find('.required-star').length == 0)
                    attachmentSection.find('.attachment-dropdown-container').append('<sup class="required-star hide">*</sup>');
            }

            if(fieldName === "config_item_ids"){
                var assetSection = this.$form.find('[data-field-section="' + fieldName + '"]');

                assetSection[isMandatory ? "addClass" : "removeClass"]("mandate-asset-section");
                assetSection.find('input[type="hidden"]')[isMandatory ? "addClass" : "removeClass"]("mandate-asset-input");

                if(assetSection.find('.required-star').length == 0)
                    assetSection.find('[data-field-label="config_item_ids"]').after('<sup class="required-star hide">*</sup>');
            }

            if(fieldName === "attachment_ids")
                labelNode = attachmentSection.find('.attachment-dropdown-container').find('.attachment-limit, .attach-btn');
            
            if (labelNode.length) {
                if (fieldType !== 'nested_child') labelNode[isMandatory ? "addClass" : "removeClass"]("required");

                var labelSibling = labelNode.siblings('.required-star');
                labelSibling.toggleClass("hide",!isMandatory);
            }

            var nodeSection = this.$form.find('[data-field-section="' + fieldName + '"]');
            // removes the error red color message in the section
            if (nodeSection.length && isMandateBefore && !isMandatory) {
                // we should remove fields with only class=error otherwise select2 wrappers will be removed
                nodeSection.find("div[class=error]").remove();
                nodeSection.removeClass('error-group');
            }

            // current checkbox behaviour is some what tricky..if not-mandate then hidden field with value zero 0 should be present.... when mandate default form validations will take care
            // jquery validator will prevent errors on value zero...so removing the hidden field name on mandating
            if (node.is(":checkbox")) {
                var hiddenInput = node.prev('input[type="hidden"]');
                if (isMandatory) {
                    hiddenInput.removeAttr("name");
                } else {
                    hiddenInput.attr("name", node.attr("name"));
                }
            }

        },

        //  utility to perform disable/enable the field
        setFieldEditableStatus: function (fieldName, isEditable, fieldType) {
            var isDisabled = !isEditable;
            var nodeSection = this.$form.find('[data-field-section="' + fieldName + '"]');
            var node = this.$form.find('[data-field-name="' + fieldName + '"]').attr("aria-disabled",isDisabled);
            
            switch(fieldName) {
                case "attachment_ids":
                    nodeSection = jQuery('#new-ticket-fields .fs-attachment, .description-card .attach-show-container');
                  break;
                case "search_requester":
                    nodeSection = this.$form.find('[data-field-section="requested_for"]');
                    node = this.$form.find('#helpdesk_ticket_email');
                  break;
                case "search_cc":
                    nodeSection = this.formType === 'edit_form' ? jQuery('#add-cc-popover-target') : this.$form.find('#cc-container');
                    node = this.$form.find('#ticket-add-cc');
                    node.attr("disabled", isDisabled);
                    node[isEditable ? "removeClass" : "addClass"]("disabled-button");
                break;
            }

            nodeSection[isEditable ? "removeClass" : "addClass"]("disabled-field-group");
            nodeSection.attr("aria-disabled",!isEditable);
           
            node.attr("readOnly", isDisabled);
            if(fieldName === "attachment_ids"){
                node = jQuery('#new-ticket-fields .attach-btn').attr("readOnly", isDisabled);
                if(isDisabled){
                    node.attr('tabindex', '-1');
                }
            }
            else if(fieldName == "description_html"){
                nodeSection.find('.fr-element').attr({'contenteditable': isEditable, 'aria-disabled': isDisabled });
                nodeSection.find('.fr-command').attr('aria-disabled', isDisabled);
            }
            else if(nodeSection.hasClass('custom_multi_select_dropdown') && isDisabled){
                nodeSection.find("a.remove-option").attr({ 'readOnly': isDisabled, 
                                                                'tabindex': '-1'});
            }
            else if (fieldName == 'config_item_ids'){
                nodeSection = jQuery('#new-ticket-form #ticket-new-asso-asset-btn');
                nodeSection[isEditable ? "removeClass" : "addClass"]("disabled");
                nodeSection.attr('aria-disabled', isDisabled);
                nodeSection.prop('disabled', isDisabled);
                nodeSection.parent()[isEditable ? "removeClass" : "addClass"]("disabled-field-group");
            } else if(fieldName == 'search_cc') {
                nodeSection[isEditable ? "removeClass" : "addClass"]("disabled-container");
                var dependentField = this.$form.find('#cc-emails');
                dependentField.prop("disabled", isDisabled);
                dependentField.prop("readOnly", isDisabled);
            } else if(fieldName == 'search_requester') {
                var dependentField = nodeSection.find('.req-search'); 
                dependentField[isEditable ? "removeClass" : "addClass"]("disabled-container");
            }
            // date time fields handling
            if (fieldType === "custom_date") {
                var dateNode = this.$form.find('[data-field-name="' + fieldName + '_date"]');
                dateNode.length && triggerEvent(dateNode.closest(".date-time-box")[0], isDisabled? "disable" : "enable");
            } else if (fieldType === "custom_checkbox") {
                // Fix for FS-188554 : Able to select disabled checkbox by its label.
                var controlLabel = node.closest("fieldset").find(".control-label");
                controlLabel.css("pointer-events",  isDisabled ? "none" : "");
                //To be checked for IE
                if (document.documentMode) {
                    // pointer events: none, fix for IE
                    isDisabled ? nodeSection.on("click" + this.eventsNameSpace, function () {
                        return false;
                    }) : nodeSection.off("click" + this.eventsNameSpace);
                }
            }
            else if (fieldType === "custom_text" || fieldType === "custom_paragraph"){
                node.prop("readOnly", isDisabled);
            }
            else if(node[0] && node[0].tagName == "SELECT" || fieldType === 'custom_lookup' || fieldType === 'custom_multi_lookup'){
                // added setTimeout, to fix 'on page load - power select element availability sync issue' [FS-91741]
                setTimeout(jQuery.proxy(function () {
                    node.powerselect(isDisabled?"disable":"enable");
                }, this), 500);
            }
        },

        //  utility to perform hide/show the field
        setFieldVisibleStatus: function (fieldName, isVisible, fieldType) {
            if(fieldName === "attachment_ids"){
                var nodeSection = jQuery('#new-ticket-fields .fs-attachment, .description-card .attach-show-container');
                this.showOrHideBRConfigured = isVisible;
            }
            else if(fieldName === "description_html" && jQuery('.description-card').length){
                var nodeSection = jQuery('.description-card .description'); // details page
            } else if (this.$form.attr("id") == 'ticket-update-form' && fieldName == 'config_item_ids'){
                var nodeSection = jQuery('.ticket-show-container').find('[data-field-section="' + fieldName + '"]');
            } else if(this.$form.attr("id") === 'ticket-update-form' && fieldName === "edit_service_item" && isVisible !== undefined){
                /**
                 * If parent and child items are present in the same SR ticket, the business rules should be applied for parent ticket's 
                 * catalog items. The parent and child SR items have different service request IDs.
                 */
                if(!this.currentTicket.requested_catalog_items[0]) {
                    return;
                }
                var srId = this.currentTicket.requested_catalog_items[0].service_request_id;
                var nodeHeader = $('#requested-items').find('.requested-item-header[data-service-request-id="' + srId + '"]');
                var allNodeSection = nodeHeader.find('.edit-sr-item-btn');
                allNodeSection.toggleClass("editable-sr-items", isVisible); //applied to all current ticket's items
                allNodeSection.addClass("has-business-rules"); // To intimate business rules are applied
                var nodeSection = nodeHeader.find('.edit-sr-item-btn')[0];
                
                /**
                 * hide class applied on the parent SR item and visibility of remaining items are governed with the help of these classes on click. 
                 * This is to match with the behaviour in portal_v2/base/ticket/service_request_update.js init function
                 */   
                nodeSection && nodeSection.classList.toggle("hide", !isVisible);
                return;     
            } else if (fieldName === "workspace_id") {
                // When there is only one workspace choice available, the workspace field is made hidden
                var nodeSection = jQuery(this.formSelector + ' [data-field-section="' + fieldName + '"]');
                if (nodeSection.length && nodeSection[0].classList.contains('hide-ws-field')) {
                    isVisible = false;
                }
            }
            else {
                var nodeSection = jQuery(this.formSelector + ' [data-field-section="' + fieldName + '"]');
            }
            
            if (nodeSection.length) {
                nodeSection[isVisible ? "show" : "hide"]();
                nodeSection[isVisible ? "removeClass" : "addClass"]("hide");
            }
        },

        // utility for re-set/set values to fields...reset only when value is present
        resetFieldValue: function setFieldValue(fieldName, fieldType, value) {
            value = value || "";
            if (fieldType === "custom_date") {
                var dateNode = this.$form.find('[data-field-name="' + fieldName + '_date"]');
                if (dateNode.val()) dateNode.val(value);

                var timeNode = this.$form.find('[data-field-name="' + fieldName + '_time"]');
                if (timeNode.val()) timeNode.val(value);
            } else {
                var node = this.$form.find('[data-field-name="' + fieldName + '"]');
                if (node.val()) {
                    // if (node.is("textarea") && node.data("redactor")) node.data("redactor").setCode(value);
                    if (node.is(":checkbox")) {
                        node.prop("checked", Boolean(value));
                    } else {
                        node.val(value).trigger("change", CHANGE_TYPE_PROGMATIC);
                        if (fieldType === "nested_field") {
                            node.powerselect && node.powerselect("value", value);
                            if (!value) {
                                // hide the nested level childs on parent value reset
                                setTimeout(jQuery.proxy(function () {
                                    var childFields = [fieldName + "_level_2", fieldName + "_level_3"];
                                    var self = this;
                                    //Hiding and resetting child fields
                                    childFields.forEach(function(fieldName) {
                                        self.setFieldVisibleStatus(fieldName, false, 'nested_child');
                                        self.resetFieldValue(fieldName, 'nested_child')
                                    });
                                }, this), 500);
                            }
                        }
                    }
                }
            }
        },

        /* *
         * for on-load & after on-change, update the UI according to computed field states
         * */
        updateFieldStates: function (requiredState, formJson) {
            for (var fieldName in requiredState) {
                var fieldStates = requiredState[fieldName];
                var fieldType = fieldStates["field_type"];
                var isVisible = fieldStates["visible"];
                var isEditable = fieldStates["editable"];
                var isMandatory = fieldStates["mandatory"] && isVisible && isEditable;
                var populateOptionsList = this.utils.parseOptions(requiredState, fieldName, fieldType, "populate");
                var removeOptionsList = this.utils.parseOptions(requiredState, fieldName, fieldType, "remove");
                if (fieldType == 'nested_child'){
                    continue;
                }

                /** hide/show based on the visibility */
                this.setFieldVisibleStatus(fieldName, isVisible, fieldType);
                if (!isVisible && this.formType === "new_form" && CUSTOM_FIELD_TYPES.indexOf(fieldType) !== -1) {
                    this.resetFieldValue(fieldName, fieldType)
                }
                /** disable/enable based on the editability */
                this.setFieldEditableStatus(fieldName, isEditable, fieldType);

                // mandate/un-mandate based on visibility and editable
                this.setFieldMandatoryStatus(fieldName, isMandatory, fieldType);

                // set dropdowns
                this.populateDropdownOptions(fieldName, populateOptionsList, removeOptionsList, fieldType, null);

                // nested fields handling
                if (fieldType === "nested_field" || fieldType === "default_category") {
                    this.setFieldEditableStatus(fieldName + "_level_2", isEditable, 'nested_child');
                    this.setFieldEditableStatus(fieldName + "_level_3", isEditable, 'nested_child');

                    this.setFieldMandatoryStatus(fieldName + "_level_2", isMandatory, 'nested_child');
                    this.setFieldMandatoryStatus(fieldName + "_level_3", isMandatory, 'nested_child');

                    this.populateDropdownOptions( fieldName + "_level_2", requiredState[fieldName + "_level_2"]["populate"], requiredState[fieldName + "_level_2"]["remove"], 'nested_child', fieldName);
                    this.populateDropdownOptions( fieldName + "_level_3", requiredState[fieldName + "_level_3"]["populate"], requiredState[fieldName + "_level_3"]["remove"], 'nested_child', fieldName + "_level_2");
                }
            }
        },

        /** Return the flatten JSON of ticket fields and values..and combines the _date & _time in single key */
        getFormJson: function () {
            var disabledFields = this.$form.find("[name]:disabled").removeAttr('disabled'); //Enabling disabled fields as serializeJSON() ignores disabled fields
            var formData = this.$form.find("[name]:not(select[multiple])").serializeJSON();
            disabledFields.attr('disabled', true); //Disabling them back
            var formJson = this.utils.flattenObject(formData[this.moduleName]);
            this.$form.find("select[multiple]").each(function(){
                var ms_field_name = jQuery(this).attr('data-field-name');
                var ms_field_val = jQuery(this).powerselect('value');
                formJson[ms_field_name] = ms_field_val;
            });
            
            // date fields are handled as two different fields in front-end...we have to combine as single field for mapping of field name
            for (var fieldName in this.fieldStates) {
                if (this.fieldStates[fieldName]["field_type"] === "custom_date") {
                    // TODO: seems there is no other way to do it...later get only date fields from options then merge it easily to avoid looping
                    var inputDateName = fieldName + "_date";
                    var inputDate = formJson[inputDateName];
                    formJson[fieldName] = inputDate;//getFormatedDate({datetime:inputDate, formatType:"fullDateTimeAt", showTime:false})
                }
            }

            return formJson
        },

        /** in on submit we have to run validation rules remaining are taken care by on-change validations actions */
        executeValidationRules: function () {
            var rules = this.businessRules;
            var formJson = this.getFormJson();
            return this.runValidationRules(rules, formJson);
        },

        runValidationRules: function (rules, formJson) {
            if (__DEV__) {
                console.log("Executing validation Rules")
            }
            var hasExceptions = false;
            for (var i = 0; i < rules.length; i++) {
                var rule = rules[i];
                if (rule.is_validation) {
                    if (__DEV__) {
                        console.group("Executing Rule :", i + 1);
                    }
                    var condition = rule.condition_data,
                        actionData = rule.action_data.action;
                    var errorMsg = DOMPurify.sanitize(actionData[0]["name"]);
                    var isRuleConditionSatisfied = this.processConditions(condition, formJson);
                    if (isRuleConditionSatisfied) {
                        this.utils.showToast(errorMsg);
                        hasExceptions = true;
                        break;
                    }
                    if (__DEV__) console.groupEnd();
                }
            }
            if (!hasExceptions) {
                // remove alerts if any business rules validation errors present before
                this.utils.clearToast();
            }
            return hasExceptions;
        },

        reset: function () {
            this.stopValidator();
            this.businessRules = []
        },

        stopValidator: function () {
            this.$form.off(this.eventsNameSpace);
            this.$submitBtn.off(this.eventsNameSpace);
            jQuery(document).off(this.eventsNameSpace);
        },

        setDebugger: function (status) {
            __DEV__ = status
        },

        applyPopulateRemoveOnAjaxResponse: function (fieldName, responseData) {
            if (!this.fieldStates[fieldName]) return responseData;

            var populatedChoices = this.fieldStates[fieldName]["populate"];
            var removedChoices = this.fieldStates[fieldName]["remove"];
            var filteredData = responseData;

            if (Array.isArray(populatedChoices) && !this.utils.isEmpty(populatedChoices)) {
                filteredData = responseData.filter(choice =>
                    populatedChoices.some(id => String(id) === String(choice.id))
                );
            }

            if (Array.isArray(removedChoices) && !this.utils.isEmpty(removedChoices)) {
                filteredData = filteredData.filter(choice =>
                    !removedChoices.some(id => String(id) === String(choice.id))
                );
            }

            return filteredData;
        },

        resetNestedFields: function() {
            for (var fieldName in this.fieldStates) {
                var fields = this.fieldStates[fieldName];

                if (["nested_field", "default_category"].includes(fields["field_type"])) {
                    var choices = fields["choices"];

                    for (var level = 0; level < 3; level++) {
                        var nodeName = level ? fieldName + "_level_" + (level + 1) : fieldName;
                        var node = this.$form.find('[data-field-name="' + nodeName + '"]');
                        this.resetNestedChild(node, choices, nodeName);
                        choices = this.getChoices(choices, node.val());
                    }
                }
            }
        },

        resetNestedChild: function(node, choices, fieldName) {
            var options = node.children();
            var selectedOption = node.find(":selected");
            var valueOfPreviousOption = this.utils.fetchOptionValue(selectedOption, selectedOption.val(), fieldName, true);
            var previousOption =  selectedOption;
            var currentOptions = jQuery.map(options, function(option) {
                return this.utils.fetchOptionValue(option, option.value, fieldName, true);
            }.bind(this));

            var idDisplayIndex = fieldName.includes("_level_3") ? 2 : 3;

            var missingOptions = choices.filter(function(choice) {
                return !currentOptions.includes(choice[idDisplayIndex]);
            });
            if (missingOptions.length > 0) {
                missingOptions.forEach(function(option) {
                    var optObj = new Option(unescapeHTMLEntities(option[0]), option[1]);
                    optObj.setAttribute('data-display-id', option[idDisplayIndex]);
                    if (isNaN(valueOfPreviousOption) || option[idDisplayIndex] > valueOfPreviousOption) {
                        previousOption.after(optObj);
                    } else {
                        previousOption.before(optObj);
                    }
                    valueOfPreviousOption = option[idDisplayIndex];
                    previousOption = optObj;
                });
                node.trigger("change", CHANGE_TYPE_PROGMATIC);
            }
        },

        getChoices: function(choices, selectedValue) {
            for (var i = 0; i < choices.length; i++) {
                if (choices[i][0] === selectedValue) {
                    return choices[i][2];
                }
            }
            return [];
        }
    };
})(window.jQuery);
