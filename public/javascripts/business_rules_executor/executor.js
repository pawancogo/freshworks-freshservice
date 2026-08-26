/**
 * MODULE : Business Rules executor on forms
 *
 * @author: Naga Manikanta <nagamanikanta.satyanarayana@freshworks.com>
 */

!(function ($) {
    // enable to this flag to get logs for debugging or add ?debug=true in URL
    var __DEV__ = Boolean(window.location.search.indexOf("debug=true") > -1);
    // clearing hidden field value will trigger change event...but don't run business rules again for progmatic change
    var CHANGE_TYPE_PROGMATIC = "CHANGE_TYPE_PROGMATIC";
    var CUSTOM_FIELD_TYPES = ["custom_date", "custom_checkbox", "custom_text", "custom_paragraph", "custom_number", "custom_decimal", "custom_dropdown", "nested_field", "custom_multi_select_dropdown", "custom_multi_lookup", "custom_lookup"];
    var DEPENDENT_DROPDOWN_TYPES = ["default_category", "nested_field"];
    var CURRENT_USER_EVALUATE_ON = 'current_user';

    // creates a completely new object reference
    var cloneDeep = function (object) {
        return jQuery.extend(true, {}, object);
    };

    // utility fo flattren nested object... serializeJSON() method return nested objects of form values
    var flattenObject = function (object) {
        var flattenedObj = {};
        for (var key in object) {
            if (!object.hasOwnProperty(key)) continue;
            var value = object[key];
            if (typeof value === 'object') {
                if(key.startsWith("msf_") && value instanceof Array) {
                    flattenedObj[key] = value.join(",");
                } else {
                    jQuery.extend(flattenedObj, flattenObject(value));
                }
            } else {
                flattenedObj[key] = value;
            }
        }
        return flattenedObj;
    };

    // utility to show toast/alert message
    var showToast = function (message) {
        if (typeof (toastr) != "undefined") {
            toastr.error(message);
        } else if (typeof (closeableFlash) != "undefined") {
            jQuery("#noticeajax").text(message).show();
            // toast is on top now
            jQuery('html, body').animate({scrollTop: 0});
            closeableFlash("#noticeajax");
        }
    };

    // remove the existing toast/alert messages
    var clearToast = function () {
        if (typeof (toastr) != "undefined") {
            toastr.clear();
        } else if (typeof (closeableFlash) != "undefined") {
            jQuery("#noticeajax").text("").hide();
        }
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

        var levelValues = jQuery.map(nestedValues || [], function(item){
            if(item.nested_options) parseNestedOptions(fieldName, fieldState, item.nested_options, level + 1, actionType);

            // if the property is removed, the item is considered removed only if there are no further nested options
            if( (actionType == "populate") || (actionType == "remove" && !item.nested_options) ) return item.display_id;
        });

        fieldState[key] = (fieldState[key] || []).concat(levelValues);
    };

    var parseOptions = function(requiredState, fieldName, fieldType, actionType) {
        var fieldState = requiredState[fieldName];
        if (_.include(DEPENDENT_DROPDOWN_TYPES, fieldType)) {
            var parsedState = {};
            var nestedValues = fieldState[actionType];
            parseNestedOptions(fieldName, parsedState, nestedValues, 1, actionType);
            requiredState[fieldName][actionType] = parsedState[fieldName];
            requiredState[fieldName + "_level_2"] = requiredState[fieldName + "_level_2"] || { field_type: "nested_child" };// { visible: true, mandatory: false, editable: true };
            requiredState[fieldName + "_level_2"][actionType] = parsedState[fieldName + "_level_2"];
            requiredState[fieldName + "_level_2"]["parent_field"] = fieldName;
            requiredState[fieldName + "_level_3"] = requiredState[fieldName + "_level_3"] || { field_type: "nested_child" }; //   { visible: true, mandatory: false, editable: true };
            requiredState[fieldName + "_level_3"][actionType] = parsedState[fieldName + "_level_3"];
            requiredState[fieldName + "_level_3"]["parent_field"] = fieldName + "_level_2";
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

    if (typeof handleMoveWorkspaceBR === 'undefined') {
        handleMoveWorkspaceBR = false;
    }

    window.BusinessRules = function (businessRules, options) {
        this.businessRules = businessRules;
        this.options = options || {};
        this.currentUserData = this.options["currentUserData"] || {};
        this.systemData = this.options["systemData"] || {};
        this.formSelector = this.options["formSelector"];
        this.submitSelector = this.options["submitSelector"];
        this.moduleName = this.options["moduleName"];
        this.fieldStates = cloneDeep(this.options["fieldStates"] || {});
        this.currentTicket = this.options["currentTicket"] || {};
        this.setOptions = {};
        this.formType = this.options["form_type"] || "";
        this.eventsNameSpace = ".BUSINESS_RULES";
        this.isFormValidationDisabled = false; //flag to check form validation is disabled
        this.isTicketEditPageInit = this.options["isTicketEditPageInit"] || false;
        this.system_actions_configured = {'add_service_item': false, 'edit_service_item': false, 'add_child_ticket': false};
        this.approval_status_configured = false;
        if (__DEV__) console.log('this.options', this.options);
    };


    BusinessRules.prototype = {

        /**
         * utilities to perform atomic actions
         * NOTE: we may needs to expose these methods outside for custom-implementation specific to page
         * */

        populateDropdownOptions: function(fieldName, populateOptionsList, removeOptionsList, fieldType, parentFieldName){

            var isCustomField = (fieldType == 'custom_dropdown');
            var isNestedField = (_.include(DEPENDENT_DROPDOWN_TYPES, fieldType) || (fieldType == "nested_child"));
            var isNestedChild = (fieldType == "nested_child");
            var isCustomOrNestedField = (isCustomField || isNestedField);
            var isLookupField = (fieldType == "custom_multi_lookup") || (fieldType == "custom_lookup_bigint") || (fieldType == "custom_lookup") ;
            var isPopulateEmpty = _.isEmpty(populateOptionsList);
            var isRemoveEmpty = _.isEmpty(removeOptionsList);
            if (isNestedChild){
                var parentPopulateOptionsList = this.fieldStates[parentFieldName]["populate"];
                var parentRemoveOptionsList = this.fieldStates[parentFieldName]["remove"];
                isPopulateEmpty = isPopulateEmpty && _.isEmpty(parentPopulateOptionsList);
                isRemoveEmpty = isRemoveEmpty && _.isEmpty(parentRemoveOptionsList)
            }

            // Return if not a dropdown field (OR) Global choices does not exist (i.e. component-ization/department search)
            var globalChoices = this.fieldStates[fieldName]["choices"];
            if (_.isEmpty(globalChoices) || fieldType == "default_ticket_type" || (typeof populateOptionsList == "undefined" && typeof removeOptionsList == "undefined")){
                // For nested childs we don't maintain their global states.
                if (isNestedChild){
                    if(isPopulateEmpty && isRemoveEmpty){
                        return;
                    }
                } else{
                    return;
                }
            }

            // special handling for location lookups
            if (isLookupField) {
                populateOptionsList = _.map(
                    populateOptionsList,
                    function (option) { return String(option); }
                );
                removeOptionsList = _.map(
                    removeOptionsList,
                    function (option) { return String(option); }
                );
            }

            // refers to the index of id for DEFAULT DROPDOWNS & index of display_id for CUSTOM DROPDOWNS of html_unescaped_choices
            var idOrDisplayIdIndex = 1;

            if(isNestedField){
                idOrDisplayIdIndex = 2;
            } else if (isCustomField){
              idOrDisplayIdIndex = 3;
            }

            // Refers to ID/DISPLAY-ID list of global choices.
            var globalChoiceIdsList = [];

            if (isCustomOrNestedField && !isNestedChild) {
                globalChoiceIdsList = _.map(globalChoices, function(item) { return item[idOrDisplayIdIndex]["data-display-id"]; });
            }
            else if(isLookupField){
                 globalChoiceIdsList = _.map( globalChoices, function(choice) { return choice['id'] ; });
            } else {
                globalChoiceIdsList = _.pluck(globalChoices, idOrDisplayIdIndex);
            }

            // load current available options in the dropdown
            var node = this.$form.find('[data-field-name="' + fieldName + '"]');
            if (!node.length && handleMoveWorkspaceBR) {
                node = jQuery('[data-field-name="' + this.moduleName + '[workspace_id]"]');
            }
            var options = node["children"]();
            var currentOptionList = _.map(options, function(option){
                if(isLookupField){
                    return option.value;
                }
                else{
                  return fetchOptionValue(option, option.value, fieldName, isCustomOrNestedField)
                }
            });

            // Filter for ignoring the first empty choice (..) for custom fields/category.
            currentOptionList = _.filter(currentOptionList, function(option) { 
                  return !(isNaN(option)|| option == undefined);

            });

            // Return if no populate or remove actions defined;
            if ((isPopulateEmpty && isRemoveEmpty && (globalChoiceIdsList.length == currentOptionList.length))){
                return;
            }

            // Change_type options can disabled from field manager, or from BR using populateOptions and populateOptionsList might have disabled options too.
            // [FS-133530] as part of this fix, the options listed in populateOptions that are disabled by field manager will be removed
            // Without the [FS-133530] fix, a continous loop is invoked between BR execution and handleTypeChange in _change_management_validation.html.erb causing maximum call stack error
            if (fieldName === 'change_type' && !isPopulateEmpty) {
                populateOptionsList = _.filter(populateOptionsList, function (item) {
                    return _.include(globalChoiceIdsList, item)
                });
            }

            // if set options exists, that becomes the global source of truth
            if(!isPopulateEmpty){
                globalChoiceIdsList = populateOptionsList;
            } else if (isNestedChild){
                globalChoiceIdsList = currentOptionList;
            }

            // Subtract remove options from global/set options
            if(removeOptionsList && removeOptionsList.length > 0){
                globalChoiceIdsList = _.filter(globalChoiceIdsList, function(item){return !_.include(removeOptionsList, item)});
            }

            var optionsToBeRemoved = [];
            var optionsToBeAdded = [], selectedOption, valueOfSelectedOption;

            optionsToBeRemoved = _.difference(currentOptionList, globalChoiceIdsList) || [];
            selectedOption = jQuery(node).find(":selected");
            valueOfSelectedOption = fetchOptionValue(selectedOption, selectedOption.val(), fieldName, isCustomOrNestedField);
            if(isNestedChild && removeOptionsList){
                optionsToBeRemoved = optionsToBeRemoved.concat(removeOptionsList);
            }

            if (optionsToBeRemoved.length > 0){
                for(var i = 0; i < options.length; i++){
                    var option = options[i];
                    if (!option.value) continue; // handle the blank option
                    if(isLookupField){
                        var optionIdValue = _.find(currentOptionList, function (choice) { return choice == option.value; });
                        if (!optionIdValue) continue;
                        if (_.include(optionsToBeRemoved, optionIdValue)) { 
                            option.remove();
                            currentOptionList = _.filter(currentOptionList, function(option) { return option != optionIdValue; });
                        }
                    }
                    else{
                        var optionValue = fetchOptionValue(option, option.value, fieldName, isCustomOrNestedField);
                        if(_.include(optionsToBeRemoved, optionValue)){
                            option.remove();
                        }
                   }
                }
                if (isNestedField && includesElement(optionsToBeRemoved, valueOfSelectedOption)) {
                    setTimeout(jQuery.proxy(function() {
                        this.setFieldVisibleStatus(fieldName + "_level_2", false, 'nested_child');
                        this.setFieldVisibleStatus(fieldName + "_level_3", false, 'nested_child');
                    }, this), 500);
                }
                else if(isNestedChild && _.isEqual(currentOptionList, optionsToBeRemoved)){
                    // hide the nested level childs upon no value to display
                    setTimeout(jQuery.proxy(function () {
                        this.setFieldVisibleStatus(fieldName, false, 'nested_child');
                    }, this), 500);
                }
            }

            selectedOption = jQuery(node).find(":selected");
            valueOfSelectedOption = fetchOptionValue(selectedOption, selectedOption.val(), fieldName, isCustomOrNestedField);

            // Add Missing Options
            if ((fieldType == "default_agent" && !_.isEmpty(jQuery('#helpdesk_ticket_group_id').val())) || isNestedChild){
                optionsToBeAdded = [];
            } else {
                if(fieldType === 'default_workspace') {
                    globalChoiceIdsList = _.filter(globalChoiceIdsList, function(item){return item !== ''});
                }
                optionsToBeAdded = _.difference(globalChoiceIdsList, currentOptionList);
            }
            if (optionsToBeAdded.length > 0){
                var valueOfPreviousOption = valueOfSelectedOption;
                var previousOption = selectedOption;
                for (var i = 0; i < optionsToBeAdded.length; i++){
                    var optionProperties = _.find(globalChoices, function(obj){
                        if (isCustomOrNestedField){
                            return obj[idOrDisplayIdIndex]["data-display-id"] == optionsToBeAdded[i];
                        }
                        else if(isLookupField){
                          return obj["id"] == optionsToBeAdded[i]; 
                      }
                        return obj[idOrDisplayIdIndex] == optionsToBeAdded[i];
                    });
                    if(_.isEmpty(optionProperties)){
                        continue;
                    }
                    if(!optionProperties) continue;
                    if(isLookupField){
                       this.addLocationDropdownOption(node, optionProperties, "id"); 
                    }
                    var valueOfCurrentOption = optionProperties[1];
                    var optObj = new Option(optionProperties[0], valueOfCurrentOption);
                    if(isCustomField){
                        if (optionProperties[idOrDisplayIdIndex-1]["data-id"]) {
                            optObj.setAttribute('data-id', optionProperties[idOrDisplayIdIndex-1]["data-id"]);
                        }
                        valueOfCurrentOption = optionProperties[idOrDisplayIdIndex]["data-display-id"];
                        optObj.setAttribute('data-display-id', valueOfCurrentOption);
                    }
                    else if (isNestedField){
                        valueOfCurrentOption = optionProperties[idOrDisplayIdIndex]["data-display-id"];
                        optObj.setAttribute('data-display-id', valueOfCurrentOption);
                    }
                    else if(fieldName === "workspace_id") {
                        var wsLogoData = optionProperties[idOrDisplayIdIndex+1];
                        optObj.setAttribute('data-logo-url', wsLogoData['data-logo-url']);
                        optObj.setAttribute('data-logo-id', wsLogoData['data-logo-id']);
                        optObj.setAttribute('data-logo-present', wsLogoData['data-logo-present']);
                    }

                    if (fieldType == "custom_multi_select_dropdown") {
                        node.append(optObj);
                    } else if(!isLookupField) {
                        if(previousOption.length === 0) {
                            node.append(optObj);
                        } else if (isNaN(valueOfPreviousOption) || valueOfCurrentOption > valueOfPreviousOption) {
                            previousOption.after(optObj);
                        } else {
                            previousOption.before(optObj);
                        }
                        valueOfPreviousOption = valueOfCurrentOption;
                        previousOption = optObj;
                    }
                }
            }

            if((optionsToBeRemoved.length > 0 || optionsToBeAdded.length > 0) && fieldName != "group_id" && !isNestedChild){
                if (__DEV__) console.log('Set or Remove options updated for ', fieldName );
                if (this.formType === "edit_form"){
                    var nodeSection = this.$form.find('[data-field-section="' + fieldName + '"]');
                    if (nodeSection.hasClass("ml_predicted") && (String(nodeSection.data("ml-prediction")) != node.val())){
                        nodeSection.removeClass('ml_predicted');
                    }
                }
                if(fieldName === "workspace_id") {
                    var refreshWorkspaceFields = jQuery(node).val() !== jQuery(node).select2('data').id;
                    if(refreshWorkspaceFields){
                        window.PortalUtil && PortalUtil.redefineWsSelect2('#helpdesk_ticket_workspace_id'); // portal v1 ticket form
                        window.PortalUtil && PortalUtil.redefineWsSelect2('#itil_change_workspace_id'); // portal change form
                        node.trigger("change", CHANGE_TYPE_PROGMATIC);
                    }
                }
                else{
                    node.trigger("change", CHANGE_TYPE_PROGMATIC);
                }
            }
        },

         addLocationDropdownOption: function (node, optionProperties, propKey) {
            var optionLabel = optionProperties["html_unescaped_value"];
            var optionValue = optionProperties[propKey];
            var optionChildren = optionProperties["children"];
            var optionParent = optionProperties["parent"];
            var optionDepthClass = "level" + optionProperties["depth"];

            var optObj = new Option(optionLabel, optionValue)
            optObj = jQuery(optObj).addClass(optionDepthClass);

            var selector = 'option[value="' + optionParent + '"]';
            var anchorElement = node.find(selector);

            if (anchorElement.length) return anchorElement.after(optObj);

            for(var i = 0; i < optionChildren.length; ++i) {
                anchorElement = node.find('option[value="' + optionChildren[i] + '"]');
                if (anchorElement.length) break;
            }
            anchorElement.length ? anchorElement.before(optObj) : node.append(optObj);
        },

        //  utility to perform mandating/un-mandating field
        setFieldMandatoryStatus: function (fieldName, isMandatory, fieldType) {
            var node = this.$form.find('[data-field-name="' + fieldName + '"]');
            var isMandateBefore = node.hasClass("required");

            if(!isMandatory && this.checkChangeLifeCycleConflict && this.checkChangeLifeCycleConflict(fieldName)) return;
            if(this.setNonFormFieldMandatoryStatus) node = this.setNonFormFieldMandatoryStatus(fieldName, isMandatory, fieldType) || node;
            if(this.setPlanningFieldMandatoryStatus) node = this.setPlanningFieldMandatoryStatus(fieldName, isMandatory, fieldType) || node;

            node[isMandatory ? "addClass" : "removeClass"]("required");
            // removes the error red color border for field
            if (!isMandatory) node.removeClass("error");
            // date time fields handling
            if (fieldType === "custom_date" || (fieldType && fieldType.indexOf("date") !== -1)) {
                var dateNode = this.$form.find('[data-field-name="' + fieldName + '_date"]');
                isMandateBefore = dateNode.hasClass("required");
                dateNode[isMandatory ? "addClass" : "removeClass"]("required");
                if (!isMandatory) dateNode.removeClass("error");

                var timeNode = this.$form.find('[data-field-name="' + fieldName + '_time"]');
                timeNode[isMandatory ? "addClass" : "removeClass"]("required");
                if (!isMandatory) timeNode.removeClass("error");
            }
            else if(fieldName == "description_html"){
                nodeSection = this.getFormSection(this.$form).find('[data-field-section="' + fieldName + '"]');
                nodeSection[isMandatory ? "addClass" : "removeClass"]("mandate-field-group");
                nodeSection.find('textarea')[isMandatory ? "addClass" : "removeClass"]('required required_redactor');
            }
            else if(fieldName == "attachment_ids"){
                nodeSection = this.getFormSection(this.$form).find('[data-field-section="' + fieldName + '"]');

                nodeSection[isMandatory ? "addClass" : "removeClass"]("mandate-attachment-section");
                nodeSection.find('input[type="file"]').eq(-1)[isMandatory ? "addClass" : "removeClass"]("mandate-attachment-input");
            }
            else if(fieldName == "config_item_ids"){
                nodeSection = this.getAssetSection(this.$form).find('[data-field-section="' + fieldName + '"]');
                nodeSection[isMandatory ? "addClass" : "removeClass"]("mandate-asset-section");
                nodeSection.find('input[type="hidden"]')[isMandatory ? "addClass" : "removeClass"]("mandate-asset-input")
                if(this.$form.attr("id") == "NewChildTicket" || jQuery("#assetModalTicket").is(':visible'))
                    nodeSection.find('[data-field-name="' + fieldName + '"]')[isMandatory ? "addClass" : "removeClass"]("mandate-asset-input");
                if(this.$form.attr("id") == "NewChange") {
                    this.$form.find('ul[class=multi_value_field]').find('li.search_field_item').find('input')[isMandatory ? "addClass" : "removeClass"]("required");
                    this.$form.find('ul.multi_value_field')[isMandatory ? "addClass" : "removeClass"]("required");
                }
            }

            if(fieldName == "description_html" || fieldName == "attachment_ids")
                var labelNode = this.getFormSection(this.$form).find('[data-field-label="' + fieldName + '"]');
            else
                var labelNode = this.$form.find('[data-field-label="' + fieldName + '"]');
            
            if (labelNode.length) {
                if (fieldType !== 'nested_child') labelNode[isMandatory ? "addClass" : "removeClass"]("required");

                var labelChildren = labelNode.children('span');
                var labelChildrenCount = labelChildren.length;

                // For attach file
                if(fieldName == "attachment_ids"){
                    labelChildrenCount = labelNode.children('span:not(.info)').length + 1;
                }

                if(fieldName == "config_item_ids" || fieldName == 'tags'){
                    labelChildrenCount = labelChildren.length + 1;
                }

                // NOTE: here assumption is if label has no child then consier it as support portal other wise handle according to agent portal
                if (labelChildrenCount === 1 && isMandatory) {
                    labelNode.append('<span class="required_star">*</span>')
                } else if (!isMandatory && (labelChildrenCount === 2 || (this.moduleName == 'itil_change' && fieldName == 'attachment_ids'))) {
                    labelNode.children('.required_star').remove();
                }
            }

            var nodeSection = this.$form.find('[data-field-section="' + fieldName + '"]');
            // removes the error red color message in the section
            if (nodeSection.length && isMandateBefore && !isMandatory) {
                // we should remove fields with only class=error otherwise select2 wrappers will be removed
                nodeSection.find("label[class=error]").remove();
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
            var node = this.$form.find('[data-field-name="' + fieldName + '"]');
            var reqItems, newChildTag;

            if(this.checkChangeLifeCycleConflict && this.checkChangeLifeCycleConflict(fieldName)) {
                isEditable = true;
                isDisabled = !isEditable;
            };
            if(this.setNonFormFieldEditableStatus) nodeSection = this.setNonFormFieldEditableStatus(fieldName, isEditable, fieldType) || nodeSection;

            if (nodeSection.hasClass('analysis_row')) {
              nodeSection[isEditable ? "removeClass" : "addClass"]("disabled-analysis-field");
              nodeSection.find('[contenteditable]').attr('contenteditable', isEditable);
            }

            nodeSection[isEditable ? "removeClass" : "addClass"]("disabled-field-group");
            if ((node[0] && node[0].tagName == "SELECT") || fieldType == 'custom_lookup' || fieldType == 'custom_multi_lookup'){
                nodeSection.find('.select2-container').select2(isEditable ? "enable" : "disable");
            }
            node.prop("readOnly", !isEditable);

            // date time fields handling
            if (fieldType === "custom_date" || (fieldType && fieldType.indexOf("date") !== -1)) {
                var dateNode = this.$form.find('[data-field-name="' + fieldName + '_date"]');
                //For date field we add a disabled class to prevent datepicker popup from opening.
                // Date fields' <input> element is in readonly state to avoid invalid dates being typed in irrespective of isDisabled flag
                isDisabled ? dateNode.attr("tabindex", -1) : dateNode.removeAttr('tabindex');

                var timeNode = this.$form.find('[data-field-name="' + fieldName + '_time"]');
                timeNode.prop("readOnly", isDisabled);
                isDisabled ? timeNode.attr("tabindex", -1) : timeNode.removeAttr('tabindex');

                var clearDateTimeElement = nodeSection.find(".date_time_box .clear_date_time");
                isDisabled ? clearDateTimeElement.addClass("disabled") : clearDateTimeElement.removeClass("disabled");
            } else if (fieldType === "custom_checkbox") {
                isDisabled ? node.attr("tabindex", -1) : node.removeAttr('tabindex');
                if (jQuery.browser.msie) {
                    // pointer events: none, fix for IE
                    isDisabled ? nodeSection.on("click" + this.eventsNameSpace, function () {
                        return false;
                    }) : nodeSection.off("click" + this.eventsNameSpace);
                }
            } else if (fieldName == 'config_item_ids'){
                var ciSection = this.getTicketTabs(this.$form).find('[data-ci-container="ci_request"]');
                if(ciSection.length){
                    ciSection[isEditable ? "removeClass" : "addClass"]("disable_ci_link");
                }
                
                var configItemFields = this.getFormSection(this.$form).find("[data-field-section='config_item_ids']");
                
                var changeAssetList;
                for (var i = 0; i < configItemFields.length; i++) {
                    if(configItemFields[i].id == 'ci') {
                        changeAssetList = jQuery(configItemFields[i]).find("#cmdb-request-container table.cmdb_requests");
                        changeAssetList[isEditable ? "removeClass" : "addClass"]("disabled");
                        // Adding 'disabled' class to parent element of 'add associate' button to show disabled state of icon
                        jQuery(configItemFields[i]).find(".ci-add-link")[isEditable ? "removeClass" : "addClass"]("disabled");
                    }
                    else {
                        jQuery(configItemFields[i])[isEditable ? "removeClass" : "addClass"]("disabled");
                    }                       
                }
                this.getFormSection(this.$form).find("#associate_ci_portal_btn")[isEditable ? "removeClass" : "addClass"]("disabled disabled-field-group");
            }
            else if(fieldName == "attachment_ids" || fieldName == "description_html"){
                nodeSection = this.getFormSection(this.$form).find('[data-field-section="' + fieldName + '"]');

                nodeSection[isEditable ? "removeClass" : "addClass"]("disabled-field-group");

                if(fieldName == "attachment_ids"){
                    nodeSection.find('.attach_file, input[type="file"], .btn, .dropdown')[isEditable ? "removeClass" : "addClass"]("disabled");
                    if(this.moduleName == 'itil_change')
                        nodeSection.find('.attachment_contents, .btn, .dropdown')[isEditable ? "removeClass" : "addClass"]("disabled");
                }else{
                    nodeSection.find('.redactor_editor').attr('contenteditable', isEditable);
                    nodeSection.find('textarea').prop("readOnly", isDisabled);
                }
            }
            else if (fieldName == 'tags'){
                node.select2('readonly', isDisabled);
            }else if(this.system_actions_configured[fieldName]){
                nodeSection = this.getFormSection().find('[data-field-section="' + fieldName + '"]');
                if(fieldName == 'add_service_item'){
                    reqItems = jQuery('#requested_items')
                    reqItems.find('.add-iteam-border').show();
                    nodeSection.toggleClass("disabled disabled_link", !isEditable);
                    nodeSection.toggleClass("lightgrey", isEditable);
                }else if(fieldName == 'edit_service_item'){
                    nodeSection.toggleClass("disabled", !isEditable);
                }else if(fieldName == 'add_child_ticket'){
                    newChildTag = nodeSection.find('a');
                    newChildTag.toggleClass("disabled disabled_link", !isEditable);
                    newChildTag.toggleClass("lightgrey", isEditable);
                }
            }
        },

        //  utility to perform hide/show the field
        setFieldVisibleStatus: function (fieldName, isVisible, fieldType) {
            if(!isVisible && this.checkChangeLifeCycleConflict && this.checkChangeLifeCycleConflict(fieldName)) return;

            var minorTicketView;
            if(fieldName == "attachment_ids" || fieldName == "description_html"){
                var nodeSection = this.getFormSection(jQuery(this.formSelector)).find('[data-field-section="' + fieldName + '"]');
                
                if(fieldName == "description_html" && nodeSection.find('.attach-wrapper').length){ // v1 portal both desc and attachments are inside one row
                    nodeSection = nodeSection.show().find('.description-label, .redactor_box');
                }
            }else if (fieldName == 'approval_request'){
                // for change module if the status is closed(6) and ticket module if the status is resolved(4) and closed(5).
                // we have to hide the approval by default.
                if((this.moduleName === "itil_change" && this.getFormJson().status === "6") || this.moduleName === "helpdesk_ticket" && _.include(["4", "5"], this.getFormJson().status)){
                    isVisible = false;
                }
                nodeSection = jQuery('[data-field-name="' + fieldName + '"]');
                var approvalTab = jQuery('[data-approval-container="' + fieldName + '"]');
                if (approvalTab.length){
                    approvalTab[isVisible ? "removeClass" : "addClass"]("hide_approval_link");
                }
            }else if(fieldName == 'config_item_ids'){
                var ciSection = this.getTicketTabs(jQuery(this.formSelector)).find('[data-ci-container="ci_request"]');
                if(ciSection.length){
                    ciSection[isVisible ? "removeClass" : "addClass"]("hide hide_ci_link");
                }
                var section = this.getFormSection(this.$form).find("[data-field-section='config_item_ids']");
                if (this.$form.attr('id') == 'portal_ticket_form'){
                    section = jQuery('.c-wrapper').find("[data-field-section='config_item_ids']");
                }
                if (section.length){
                  section[isVisible ? "removeClass" : "addClass"]("hide");
                }
                return true;
            }else if(this.system_actions_configured[fieldName]){
                nodeSection = this.getFormSection().find('[data-field-section="' + fieldName + '"]');
                if(fieldName == 'add_child_ticket'){
                    // to adjust UI once new child ticket filter is hidden
                    minorTicketView = jQuery('#related_tickets').find('#minor-ticket');
                    minorTicketView.find('#minor_incidents_list').toggleClass("br_hide_child_ticket", !isVisible)
                }
            }else{
                var nodeSection = jQuery(this.formSelector + ' [data-field-section="' + fieldName + '"]');
            }
            
            if(this.setNonFormFieldVisibleStatus) nodeSection = this.setNonFormFieldVisibleStatus(fieldName, isVisible, fieldType) || nodeSection;

            if (nodeSection.length) {
                nodeSection[isVisible ? "show" : "hide"]();
                nodeSection[isVisible ? "removeClass" : "addClass"]("hide");
            }
        },

        getFormSection: function($formObj){
            if(jQuery('#NewChange').is(':visible')) { // new change page - agent view
                return $formObj;
            }
            if(jQuery('#edit_sideBarForm').length && !jQuery('#NewChildTicket').is(':visible')  && !jQuery('#FreshcallerTicket').is(':visible')){ // edit ticket or change - agent view
                if (this.moduleName === 'itil_change')
                    return jQuery('#edit_sideBarForm, #itil_change_details');
                return jQuery('#edit_sideBarForm, #original_request');
            }
            else if(jQuery('.c-wrapper').length){ // new or edit ticket or change - old portal
                if(this.moduleName === 'itil_change')
                    return jQuery('.form-portal, #change-description');
                return jQuery('.form-portal, #ticket-description');
            }

            return $formObj; // new ticket - agent view
        },

        getAssetSection: function($formObj){
            if(jQuery('.itil_tabs_content').length && $formObj.attr("id") != "NewChildTicket"){
                return jQuery('.itil_tabs_content');
            }

            return $formObj;
        },

        getTicketTabs: function($formObj){
            if(jQuery('.itil_tabs').length && $formObj.attr("id") != "NewChildTicket"){
                return jQuery('.itil_tabs');
            }

            return $formObj;
        },

        // utility for re-set/set values to fields...reset only when value is present
        // for some case BR has to reset fields.
        // those cases event needs to be triggered. we need to prevent them.
        // can be reused for set and clear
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
                            node.select2("val", value);
                            if (!value) {
                                // hide the nested level childs on parent value reset
                                setTimeout(jQuery.proxy(function () {
                                    this.setFieldVisibleStatus(fieldName + "_level_2", false, 'nested_child');
                                    this.setFieldVisibleStatus(fieldName + "_level_3", false, 'nested_child');
                                }, this), 500);
                            }
                        }
                    }
                }
            }
        },

        setRules: function (businessRules) {
            this.businessRules = businessRules;
        },

        conditionEvaluationState: function(condition) {
            if((condition.evaluate_on === CURRENT_USER_EVALUATE_ON) && (condition.satisfied !== undefined)) {
                // If a logged-in user condition involves sensitive fields, it will be evaluated in the backend, and the result will be sent in the 'satisfied' property.
                if (__DEV__) console.log('Comparing values :', {
                    "Lhs": condition.value,
                    "Rhs": 'sensitive info - unable to display',
                    "Operator": condition.operator
                }, " Result : ", condition.satisfied);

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
                    node_value = currentTicket[name];
                    break;
                case "requester":
                    node_value = currentTicket["requester"][name];
                    break;
                case "ticket":
                case "change":
                    node_value = formJson[name];
                    break;
                case "system":
                    node_value = systemData[name];
                    break;
            }
            if(name == "approval_status"){
                node_value = jQuery('#approval_status').val();
                if(!node_value && typeof TICKET_DETAILS_DATA !== 'undefined'){
                    node_value = TICKET_DETAILS_DATA['approval_status'];
                }
            }
            value = value || "";
            node_value = node_value || "";
            if(field_type === "custom_multi_select_dropdown" || field_type === "custom_multi_lookup" || name == "approval_status"){
                node_value = node_value.split(",");
            }
            var valueString = String(value).toLowerCase();
            var nodeValueString = String(unescapeHtml(node_value)).toLowerCase();
            var valueNumber = Number(value);
            var nodeValueNumber = node_value === '' ? NaN : Number(node_value);
            var startDate, endDate, selectedDate, i = 0;
            try {
                selectedDate = moment(node_value);
                // TODO: we need user fields meta as well to get proper field_type. below condition won't work for logged in user date conditions except is_in_the_range
                if (field_type === "custom_date" || operator === "is_in_the_range" || (field_type && field_type.indexOf("date") !== -1)) {
                    if (Array.isArray(value)) {
                        startDate = moment(value[0]);
                        endDate = moment(value[1]);

                        if (selectedDate.isSame(startDate) ||
                            selectedDate.isAfter(startDate) && selectedDate.isBefore(endDate) ||
                            selectedDate.isSame(endDate)) {
                            is_condition_satisfied = true;
                        }
                    } else {
                        startDate = moment(value);
                        if (operator === "is" && startDate.isSame(selectedDate)) {
                            is_condition_satisfied = true;
                        } else if (operator === "is_not" && !startDate.isSame(selectedDate)) {
                            is_condition_satisfied = true;
                        } else if (operator === "greater_than_or_eql" && (selectedDate.isAfter(startDate) || selectedDate.isSame(startDate))) {
                            is_condition_satisfied = true;
                        } else if (operator === "less_than_or_eql" && (selectedDate.isBefore(startDate) || selectedDate.isSame(startDate))) {
                            is_condition_satisfied = true;
                        } else if (operator === "greater_than" && selectedDate.isAfter(startDate)) {
                            is_condition_satisfied = true;
                        } else if (operator === "less_than" && selectedDate.isBefore(startDate)) {
                            is_condition_satisfied = true;
                        } else if (operator === "is_empty" && !nodeValueString.trim()) {
                            is_condition_satisfied = true;
                        } else if (operator === "is_not_empty" && !!nodeValueString.trim()) {
                            is_condition_satisfied = true;
                        }
                    }
                } else if (operator === "not_selected" && nodeValueNumber !== 1) { // checkbox conditions not_selected , selected
                    is_condition_satisfied = true;
                } else if (operator === "selected" && nodeValueNumber === 1) {
                    is_condition_satisfied = true;
                } else if (operator === "is" && nodeValueString === valueString) {
                    is_condition_satisfied = true;
                } else if (operator === "is_not" && nodeValueString !== valueString) {
                    is_condition_satisfied = true;
                    // number based conditions
                } else if (operator === "greater_than_or_eql" && nodeValueNumber >= valueNumber) {
                    is_condition_satisfied = true;
                } else if (operator === "less_than_or_eql" && nodeValueNumber <= valueNumber) {
                    is_condition_satisfied = true;
                } else if (operator === "greater_than" && nodeValueNumber > valueNumber) {
                    is_condition_satisfied = true;
                } else if (operator === "less_than" && nodeValueNumber < valueNumber) {
                    is_condition_satisfied = true;
                } else if (operator === "starts_with" && nodeValueString.trim().startsWith(valueString)) {
                    is_condition_satisfied = true;
                } else if (operator === "ends_with" && nodeValueString.trim().endsWith(valueString)) {
                    is_condition_satisfied = true;
                } else if ((operator === "contains" || operator === "includes") && node_value) {
                    // three are 3 possible cases, string to array search, array to string search, array to array search
                    if (Array.isArray(value) && Array.isArray(node_value)) {
                        for (i = 0; i < value.length; i++) {
                            if (node_value.indexOf(value[i]) !== -1) {
                                is_condition_satisfied = true;
                                break;
                            }
                        }
                    } else if (typeof value === "string" && node_value.indexOf(value) !== -1) {
                        is_condition_satisfied = true;
                    } else if (Array.isArray(value) && value.indexOf(node_value) !== -1) {
                        is_condition_satisfied = true;
                    }
                } else if (operator === "does_not_contain" || operator === "does_not_include") {
                    if (Array.isArray(value) && Array.isArray(node_value)) {
                        is_condition_satisfied = true;
                        for (i = 0; i < value.length; i++) {
                            if (node_value.indexOf(value[i]) !== -1) {
                                is_condition_satisfied = false;
                                break;
                            }
                        }
                    } else if (typeof value === "string" && node_value.indexOf(value) === -1) {
                        is_condition_satisfied = true;
                    } else if (Array.isArray(value) && value.indexOf(node_value) === -1) {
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

        runValidationRules: function (rules, formJson) {
            if (__DEV__) {
                console.log("Executing validation Rules")
            }
            var hasExceptions = false;
            for (var i = 0; i < rules.length; i++) {
                var rule = rules[i];
                if (rule.validation) {
                    if (__DEV__) {
                        console.group("Executing Rule :", i + 1);
                    }
                    var condition = rule.condition,
                        actionData = rule.action.action;
                    var errorMsg = DOMPurify.sanitize(actionData[0]["name"]);
                    var isRuleConditionSatisfied = this.processConditions(condition, formJson);
                    if (isRuleConditionSatisfied) {
                        showToast(errorMsg);
                        hasExceptions = true;
                        break;
                    }
                    if (__DEV__) console.groupEnd();
                }
            }
            if(!hasExceptions && this.validateNonFormField) hasExceptions = this.validateNonFormField();
            if(!hasExceptions && this.validatePlanningFields) hasExceptions = this.validatePlanningFields(this.currentTicket);
            if (!hasExceptions) {
                // remove alerts if any business rules validation errors present before
                clearToast();
            }
            return hasExceptions;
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
                var populateOptionsList = parseOptions(requiredState, fieldName, fieldType, "populate");
                var removeOptionsList = parseOptions(requiredState, fieldName, fieldType, "remove");
                if (fieldType == 'nested_child' || (this.formType === "edit_form" && fieldName === 'workspace_id' && !handleMoveWorkspaceBR)){
                    continue;
                }
                /** hide/show based on the visibility */
                this.setFieldVisibleStatus(fieldName, isVisible, fieldType);
                // hidden field behind the scene should'nt trigger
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
                if (_.include(DEPENDENT_DROPDOWN_TYPES, fieldType)) {
                    this.setFieldEditableStatus(fieldName + "_level_2", isEditable, 'nested_child');
                    this.setFieldEditableStatus(fieldName + "_level_3", isEditable, 'nested_child');

                    this.setFieldMandatoryStatus(fieldName + "_level_2", isMandatory, 'nested_child');
                    this.setFieldMandatoryStatus(fieldName + "_level_3", isMandatory, 'nested_child')

                    this.populateDropdownOptions(fieldName + "_level_2", requiredState[fieldName + "_level_2"]["populate"], requiredState[fieldName + "_level_2"]["remove"], 'nested_child', fieldName);
                    this.populateDropdownOptions(fieldName + "_level_3", requiredState[fieldName + "_level_3"]["populate"], requiredState[fieldName + "_level_3"]["remove"], 'nested_child', fieldName + "_level_2");
                }
            }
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
                console.log("Actions :", actions);
            }
            for (var i = 0; i < actions.length; i++) {
                var action = actions[i];
                var actionName = action["property"], fieldNames = action["name"];
                for (var j = 0; j < fieldNames.length; j++) {
                    var fieldName = fieldNames[j];
                    var field = requiredState[fieldName];
                    if (!field) continue;
                    if (actionName === "hide") {
                        field["visible"] = false !== reversal;
                    } else if (actionName === "show") {
                        field["visible"] = true !== reversal;
                    } else if (actionName === "enable") {
                        field["editable"] = true !== reversal;
                    } else if (actionName === "disable") {
                        field["editable"] = false !== reversal;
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
                            field["remove"] = action["values"];
                        }
                    }
                }
            }
            if (__DEV__) {
                console.log('RequiredState >>>', cloneDeep(requiredState));
                console.groupEnd();
            }
        },

        /**
         * serializeJSON doesn't inclcude disabled fields in result
         *  Using this trick to add disabled form input element in result
         */
         getSerializeFormJSON: function() {
            var disabled = this.$form.find(":input:disabled").removeAttr("disabled");
            var formData = this.$form.serializeJSON();
            disabled.attr("disabled", true);
            return formData;
         },

        /** Return the flatten JSON of ticket fields and values..and combines the _date & _time in single key */
        getFormJson: function () {
            var FORM_DATE_FORMAT = getDateFormat("datetime_placeholder");
            var FILTER_DATE_FORMAT = getDateFormat("filter_format");
            var formData = this.getSerializeFormJSON();
            var formJson = flattenObject(formData[this.moduleName]);
            var nonFormFieldJson = this.getNonFormFieldValues ? this.getNonFormFieldValues() : {};
            Object.assign(formJson, nonFormFieldJson);
            // date fields are handled as two different fields in front-end...we have to combine as single field for mapping of field name
            for (var fieldName in this.fieldStates) {
                if (this.fieldStates[fieldName]["field_type"] === "custom_date" || (this.fieldStates[fieldName]["field_type"] && this.fieldStates[fieldName]["field_type"].indexOf("date") !== -1)) {
                    // TODO: seems there is no other way to do it...later get only date fields from options then merge it easily to avoid looping
                    var inputDateName = fieldName + "_date";
                    var inputDate = formJson[inputDateName];
                    var dateObj = moment(inputDate, FORM_DATE_FORMAT);
                    if (dateObj.isValid()) {
                        formJson[fieldName] = dateObj.format(FILTER_DATE_FORMAT);
                    } else {
                        formJson[fieldName] = ""
                    }
                }

                if (this.isTicketEditPageInit) {
                    var isDependentField = _.include(DEPENDENT_DROPDOWN_TYPES, this.fieldStates[fieldName]["field_type"]);
                    if (isDependentField) {
                        this.addDepFieldValToForm(fieldName, formJson);
                        this.addDepFieldValToForm(fieldName + "_level_2", formJson);
                        this.addDepFieldValToForm(fieldName + "_level_3", formJson);
                    }
                }
            }

            return formJson
        },

        addDepFieldValToForm: function(fieldName, formValues) {
            var element = this.$form.find('[data-field-name="' + fieldName + '"]');
            var isPaginated = (element.attr("data-pagination") == "true");
            var originalFieldName = element.attr("data-domhelper-name");
            var formValue = formValues[originalFieldName];

            if (isPaginated && !formValue) {
                var savedValue = element.attr("data-default-id") || "";
                formValues[originalFieldName] = savedValue;
            }
        },

        /** in on submit we have to run validation rules remaining are taken care by on-change validations actions */
        executeValidationRules: function () {
            var rules = this.businessRules;
            var formJson = this.getFormJson();
            return this.runValidationRules(rules, formJson);
        },

        executeBusinessRulesOnApprovalStatusChange: function () {
            if(this.approval_status_configured){
                this.executeBusinessRules();
            }
        },

        /** in on-load & on-change we have to run all non-validation rules and updates the DOM with actions */
        executeBusinessRules: function () {
            var rules = this.businessRules;
            var formJson = this.getFormJson();
            var requiredState = this.fieldStates; // use cloneDeep(this.fieldStates) for form fields coupled state approach
            for (var i = 0; i < rules.length; i++) {
                var rule = rules[i];
                // here only check non - validations rules and mutate the requiredState
                if (!rule.validation) {
                    var condition = rule.condition,
                        action = rule.action.action,
                        reverse = rule.reverse;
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
            if (__DEV__) console.log('Final requiredState : ', cloneDeep(requiredState));
            this.updateFieldStates(requiredState, formJson);
            // Remove planning section when all planning fields are hidden in the change form.
            this.ShowOrHidePlanningSection && this.ShowOrHidePlanningSection();
        },

        check_for_system_actions: function (){
            var rules = this.businessRules;
            for (var i = 0; i < rules.length; i++) {
                var rule = rules[i];
                if (!rule.validation) {
                    var condition_data  = rule.condition.all || rule.condition.any
                    if(condition_data){
                        for (var j = 0; j < condition_data.length; j++) {
                            if(condition_data[j].name == "approval_status"){
                                this.approval_status_configured = true;
                                break;
                            }
                        }
                    }
                    var action_data = rule.action.action;
                    for (var k = 0; k < action_data.length; k++) {
                        var action_entries = action_data[k].name;
                        for(var action_name in this.system_actions_configured){
                            if(_.include(action_entries, action_name)){
                                this.system_actions_configured[action_name] = true;
                            }
                        }
                    }
                }
            }
        },

        verifyRulesOnSubmit: function () {
            // TODO: if the selector invalid..handle that case
            // Preventing form submit till all the business rules are executed
            this.$submitBtn.on(
                "click" + this.eventsNameSpace, jQuery.proxy(function (event) {
                        this.removeRequiredMultiValueField && this.removeRequiredMultiValueField(); //remove required class from MultiValueField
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
                    }, this
                ))
        },

        cacheDOM: function () {
            this.$form = jQuery(this.formSelector);
            this.$submitBtn = jQuery(this.submitSelector);
        },

        addUpdatesListener: function () {
            // whenever ticket properties are updated successfully, update the current Ticket json
            jQuery(document).on('ticket_fields_updated' + this.eventsNameSpace, jQuery.proxy(function (event, data) {
                this.updateCurrentTicket(event, data)
            }, this));

            // whenever analysis/planning properties are updated successfully, update the current entity json
            jQuery(document).on('analysis_field_updated' + this.eventsNameSpace, jQuery.proxy(function (event, data) {
              this.updateCurrentTicket(event, data)
            }, this));

            // whenever requested items are updated( add / delete ) successfully, update the current Ticket json
            jQuery(document).on('ticket_requested_items_change' + this.eventsNameSpace, jQuery.proxy(function (event, data) {
                this.updateCurrentTicket(event, data)
            }, this));
        },

        init: function () {
            this.cacheDOM();
            // event listeners for form fields and submit button
            this.startValidator();
            this.verifyRulesOnSubmit();
            // event listeners for ticket fields update, requested items updates
            this.addUpdatesListener();
            // populate if the system actions and approval status is configured in business rules.
            this.check_for_system_actions();
            // execute the business rules on form-load initially
            this.executeBusinessRules();
            this.postInit();
        },

        reset: function () {
            this.stopValidator();
            this.businessRules = []
        },

        // field on change will be triggered
        applyRulesOnNode: function (node) {
            var dataSelector = node.data("field-name");
            if (!dataSelector) {
                if (__DEV__) console.log("it is not a valid node for business rules", node);
                return;
            }

            this.executeBusinessRules();
        },

        postInit: function() {
            this.isTicketEditPageInit = false;
        },

        // adding on change listeners to form elements
        startValidator: function () {
            var textAndTextAreaSelector = "input[type='text']:not(.select2, .select2-input), textarea";
            var textAndTextAreaSelector = "input[type='text']:not(.select2, .select2-input), textarea",
                remoteEventSelector = "input[type='text'].lookup-autocomplete-multiple, input[type='text'].lookup-autocomplete, input[type='text'][data-field-name='department_id']";
            var checkboxRadioSelectSelector =
                'select, .select2, input[type="checkbox"]';

            this.$form.on(
                "blur" + this.eventsNameSpace,
                textAndTextAreaSelector,
                $.proxy(function (event) {
                    var node = jQuery(event.target);
                    this.applyRulesOnNode(node);
                }, this)
            );
            
            // Change event for automcomplete fields(only department for now).
            this.$form.on(
                "change.select2" + this.eventsNameSpace,
                remoteEventSelector,
                $.proxy(function (event) {
                var node = jQuery(event.target);
                if(!node.data('field-name')){
                    node = jQuery(event.target).parents('li:last').find('input:last');
                }
                this.applyRulesOnNode(node);
              }, this)
            );

            // during reset,
            // CHANGE_TYPE_PROGMATIC is a custom param
            this.$form.on(
                "change" + this.eventsNameSpace,
                checkboxRadioSelectSelector,
                $.proxy(function (event, params) {
                    if (params && params === CHANGE_TYPE_PROGMATIC) {
                        if (__DEV__) console.log("ignoring progmatic change");
                        return;
                    }
                    var node = jQuery(event.target);
                    // set and clear --> set some custom attribute.
                    this.applyRulesOnNode(node);
                }, this)
            );
        },

        stopValidator: function () {
            this.isFormValidationDisabled = true;
            this.$form.off(this.eventsNameSpace);
            this.$submitBtn.off(this.eventsNameSpace);
            jQuery(document).off(this.eventsNameSpace);
        },

        updateCurrentTicket: function (event, data) {
            if (__DEV__) console.log("current entity Details : ", cloneDeep(this.currentTicket));
            var eventType = event.type;
            if((eventType === "ticket_fields_updated" || eventType === "analysis_field_updated") && this.moduleName == "itil_change" && this.formType == "edit_form") { //handling for change edit form update(data contains all property of change form)
                //covert all number value into string
                Object.keys(data).forEach(function(fieldName) {
                    if(_.isNumber(data[fieldName])) {
                        data[fieldName] = String(data[fieldName]);
                    }
                });
                jQuery.extend(this.currentTicket, data);

            }
            else if (eventType === "ticket_fields_updated") {
                for (var name in data) {
                    var fieldDetails = data[name];
                    if (__DEV__) console.log(" Updated data :", fieldDetails);
                    var field_name = fieldDetails.field_name, field_value = fieldDetails.value;
                    if (this.currentTicket.hasOwnProperty(field_name)) {
                        this.currentTicket[field_name] = field_value;
                        // when a service request is converted to Incident remove the catalog items from current ticket json
                        if (field_name === "ticket_type" && field_value === "Incident") {
                            this.currentTicket["requested_catalog_items"] = []
                        }
                    } else {
                        // default fields doesn't have account id suffix, custom fields will have
                        this.currentTicket[field_name + "_" + window.account_attributes.account_id] = field_value
                    }
                }
            } else if (eventType === "ticket_requested_items_change") {
                var itemId = String(data.item_id), action = data.action;
                var requestedItems = this.currentTicket["requested_catalog_items"];
                if (action === "add") {
                    requestedItems.push(itemId)
                } else if (action === "delete") {
                    this.currentTicket["requested_catalog_items"] = _.without(requestedItems, itemId);
                }
            }

            if (__DEV__) console.log("Updated current entity Details : ", this.currentTicket);
            this.executeBusinessRules()
        },

        setDebugger: function (status) {
            __DEV__ = status
        },

         applyPopulateRemoveOnAjaxResponse: function (fieldName, responseData) {
            if (!this.fieldStates[fieldName]) return responseData;

            var populatedChoices = this.fieldStates[fieldName]["populate"];
            var removedChoices = this.fieldStates[fieldName]["remove"];
            var filteredData = responseData;

            if (Array.isArray(populatedChoices) && !_.isEmpty(populatedChoices)) {
                filteredData = responseData.filter(choice =>
                    populatedChoices.some(id => String(id) === String(choice.id))
                );
            }

            if (Array.isArray(removedChoices) && !_.isEmpty(removedChoices)) {
                filteredData = filteredData.filter(choice =>
                    !removedChoices.some(id => String(id) === String(choice.id))
                );
            }

            return filteredData;
        }
    };
})(window.jQuery);
