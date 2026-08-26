!(function ($) {
    var __DEV__ = Boolean(window.location.search.indexOf("debug=true") > -1);

    var CHANGE_TYPE_PROGMATIC = "CHANGE_TYPE_PROGMATIC";
    var SR_CHANGE_TYPE_PROGMATIC = "SR_CHANGE_TYPE_PROGMATIC";
    var CUSTOM_FIELD_TYPES = [
        "custom_date",
        "custom_checkbox",
        "custom_text",
        "custom_paragraph",
        "custom_number",
        "custom_decimal",
        "custom_dropdown",
        "nested_field",
        "custom_multi_select_dropdown",
        "custom_url",
        "custom_multi_lookup",
        "custom_lookup_bigint"
    ];
    var NON_ITEM_FIELDS = [
        "attachment_ids",
        "search_requester",
        "search_cc"
    ];
    var DROPDOWN_TYPE_FIELDS = [
        "custom_dropdown",
        "nested_field",
        "nested_child",
        "custom_multi_select_dropdown",
        "custom_multi_lookup",
        "custom_lookup_bigint"
    ]
    var CURRENT_USER_EVALUATE_ON = 'current_user';
    var PLACE_REQUEST_FIELDS = [
        "search_requester",
        "search_cc"
    ];

    var cloneDeep = function (object) {
        return jQuery.extend(true, {}, object);
    };

    var flattenObject = function (object) {
        var flattenedObj = {};

        for (var key in object) {
            if (!object.hasOwnProperty(key)) continue;

            var value = object[key];

            if (Array.isArray(value))
                flattenedObj[key] = value.join(',');
            else if (typeof value === 'object')
                jQuery.extend(flattenedObj, flattenObject(value));
            else
                flattenedObj[key] = value;
        }

        return flattenedObj;
    };

    var isNull = function(item) {
        return (typeof(item) == "undefined" || item == null);
    };

    var isEmpty = function(obj) {
        return (isNull(obj) || Object.keys(obj).length == 0)
    };

    var parseNestedOptions = function(fieldName, fieldState, nestedValues, level, actionType) {
        if (level == 4) return;

        var key = (level > 1) ? fieldName + "_level_" + level : fieldName;
        var levelValues = jQuery.map(nestedValues || [], function(item) {
            if (item.nested_options) parseNestedOptions(fieldName, fieldState, item.nested_options, level + 1, actionType);
            if ((actionType == "populate") || (actionType == "remove" && !item.nested_options)) return item.display_id;
        });

        fieldState[key] = nestedValues ? (fieldState[key] || []).concat(levelValues) : null;
    };

    var parseOptions = function(requiredState, fieldName, fieldType, actionType) {
        if (fieldType != "nested_field") return requiredState[fieldName][actionType] || null;

        var parsedState = {};
        parseNestedOptions(fieldName, parsedState, requiredState[fieldName][actionType], 1, actionType);

        // level 1
        requiredState[fieldName][actionType] = parsedState[fieldName] || null;

        // level 2
        var level2Name = fieldName + "_level_2";
        requiredState[level2Name] = requiredState[level2Name] || { field_type: "nested_child" };
        requiredState[level2Name]["parent_field"] = fieldName;
        requiredState[level2Name][actionType] = parsedState[level2Name] || null;

        // level 3
        var level3Name = fieldName + "_level_3";
        requiredState[level3Name] = requiredState[level3Name] || { field_type: "nested_child" };
        requiredState[level3Name]["parent_field"] = level2Name;
        requiredState[level3Name][actionType] = parsedState[level3Name] || null;

        return parsedState[fieldName] || null;
    };

    var fetchNestedChoices = function(field, nestedChoices, fieldState, level, fieldStateId) {
        if (field.fields.length) {
            nestedChoices.push(field.fields[0].choices);
            fieldState['level_' + (++level) + '_' + 'field_name'] = fieldStateId + '~' + field.fields[0].name;
            if (Array.isArray(field.fields[0].fields)) {
                fetchNestedChoices(field.fields[0], nestedChoices, fieldState, level, fieldStateId);
            }
        }
        return nestedChoices;
    }

    var setNestedChoices = function(choice, nestedChoices, level) {
        if (choice.dependent_ids) {
            if (!choice.nested_choices) {
                choice.nested_choices = [];
            }
            var dependentChoices = (choice.dependent_ids.choice || []), dependentChoice;
            for (var i = 0; i < dependentChoices.length; i++) {
                dependentChoice = nestedChoices[level].find(
                    function (choice) { return choice.id === dependentChoices[i] }
                );
                if (dependentChoice) {
                    choice.nested_choices.push(dependentChoice);
                    setNestedChoices(dependentChoice, nestedChoices, (level + 1));
                }
            };
        }
    }

    var verifyRules = function(event, executor) {
        var isValidForm = executor.$form.valid();

        executor.log('isValidForm : ', isValidForm);

        if (isValidForm) {
            var hasExceptions = executor.executeValidationRules();

            executor.log('hasExceptions : ', hasExceptions);

            if (hasExceptions) {
                event.preventDefault();
                event.stopPropagation();
            }
            return hasExceptions;
        }
    }

    window.ServiceRequestBusinessRules = function (businessRules, fields, user_details, configs) {
        this.businessRules = businessRules;
        this.fields = fields;        
        this.timeZone = configs["timeZone"] || "";
        this.currentUserData = user_details || {};
        this.formSelector = configs["formSelector"];
        this.submitSelector = configs["submitSelector"];
        this.placeRequestFormSelector = configs["placeRequestFormSelector"];
        this.moduleName = configs["moduleName"];
        this.fieldStates = {};
        this.placeReqFieldStates = null;
        this.currentTicket = configs["current_ticket"] || {};
        this.formType = configs["form_type"] || "";
        this.itemCosts = configs["itemCosts"] || {};
        this.displayIds = configs["displayIds"] || {};
        this.deliveryTimes = configs["deliveryTimes"] || {};
        this.eventsNameSpace = ".SR_BUSINESS_RULES";
        this.formItemId = configs["formItemId"]+"";
        this.isFormValidationDisabled = false;
        this.toastr = null;
        this.areAttachmentsMandatory = configs.areAttachmentsMandatory || {};
        this.isSrEditFeature = configs.isSrEditFeature || false;
        this.sensitiveBrConditionsState = configs.sensitiveBrConditionsState || { requester: {}, requested_for: {} };
        this.showOrHideBRConfigured = configs.showOrHideBRConfigured;
        this.isSREditForm = configs.isSREditForm || false;
        this.validateOnSubmit = configs.validateOnSubmit || false;
        this._originalFieldStates = null;
        this.log('options', configs, fields);
    };


    ServiceRequestBusinessRules.prototype = {

        setFieldMandatoryStatus: function (fieldName, isMandatory, fieldType, fieldElements,field_data_source) {
            var node = fieldElements["node"];
            var nodeLabel = fieldElements["nodeLabel"];
            var nodeSection = fieldElements["nodeSection"];

            var parsedName = fieldName.match(/bundleitem_[0-9]+/);
            if (parsedName)
                return this.mandateBundleItem(isMandatory, nodeSection);

            var isMandateBefore = node.hasClass("required");

            // Ignore time field when it is hidden and apply rule on date only
            if(fieldType === "custom_date_time" && !node.filter('.support-time').is(':visible')){
                 node = node.filter('.date');
            }
            else if(fieldType == 'custom_lookup_bigint' || fieldType == 'custom_multi_lookup'){
                if(field_data_source != 1)
                  node = jQuery(node).find("input[type='text']");
                // added this for location lookup as it is select option and doesnt have input tag element
            }

            node[isMandatory ? "addClass" : "removeClass"]("required");
            isMandatory ? node.attr("aria-required",isMandatory) : node.removeAttr("aria-required required");

            if (fieldType === "custom_date") {
                var dateNode = nodeSection.find('[data-field-name="' + fieldName + '_date"]');
                var timeNode = nodeSection.find('[data-field-name="' + fieldName + '_time"]');

                isMandateBefore = dateNode.hasClass("required");

                if (isMandatory) {
                    dateNode.addClass("required");
                    timeNode.addClass("required");
                } else {
                    dateNode.removeClass("required error");
                    timeNode.removeClass("required error");
                }
            }

            if (fieldType === "custom_rich_text") {
                isMandateBefore = node.hasClass("required_froala");
                node[isMandatory ? "addClass" : "removeClass"]("required_froala");
                isMandatory ? node.attr("aria-required",true) : node.removeAttr("aria-required");
            }
            
            if(fieldName.includes("attachment_ids")){
                isMandateBefore = nodeSection.hasClass("mandate-attachment-section");

                nodeSection[isMandatory ? "addClass" : "removeClass"]("mandate-attachment-section");
                nodeSection.find('input[type="file"]')[isMandatory ? "addClass" : "removeClass"]("validate_item_attachment mandate-attachment-input");

                nodeLabel = nodeSection.find('.attachment-dropdown-container');
            }
            else if(fieldType === "custom_attachment"){
                var attachmentInputDiv = nodeSection.find('.control-element.attachment-input');
                isMandateBefore = attachmentInputDiv.hasClass("required");

                attachmentInputDiv.toggleClass("required", isMandatory);
                if (isMandatory) {
                    attachmentInputDiv.attr("aria-required", true);
                } else {
                    attachmentInputDiv.removeAttr("aria-required");
                    attachmentInputDiv.removeClass("has-required-error");
                    attachmentInputDiv.find(".attachment-required-error").remove();
                }
            }
            
            if (nodeLabel.length) {
                var labelChildren = nodeLabel.children('sup');
                var labelChildrenCount = labelChildren.length;

                if (labelChildrenCount === 0 && isMandatory) {
                    nodeLabel.append('<sup class="required_star">*</sup>');
                } else if (!isMandatory) {
                    nodeLabel.children('.required_star').remove();
                }
            }

            if (node.is(":checkbox")) {
                var hiddenInput = node.prev('input[type="hidden"]');
                if (isMandatory) {
                    hiddenInput.removeAttr("name");
                } else {
                    hiddenInput.attr("name", node.attr("name"));
                }
            }

            if (!isMandatory) node.removeClass("error");

            if (nodeSection.length && isMandateBefore && !isMandatory) {
                nodeSection.find("label[class=error]").remove();
                nodeSection.find("div[class=error]").remove();
                nodeSection.removeClass('error-group');
            }
        },

        mandateBundleItem: function (isMandatory, nodeSection) {
            var node = nodeSection.find('.bundle-item-check');

            if(!isMandatory && node.is(':disabled') && node.is(':checked')){
                node.prop('checked', false);
                nodeSection.find('.bundle-expand.expand').trigger('click');
            }
            if (!isMandatory && !nodeSection.hasClass("brMandatedBundleitem")) return;

            if (isMandatory && nodeSection.hasClass("brMandatedBundleitem")) return;

            if (isMandatory) {
                node.prop("disabled", true);
                node.prop("readOnly", true);
                node.attr("onclick", "return false");
                node.attr("tabindex", -1);
                node.css("pointer-events", "none");
                node.addClass("disabled");
                if(nodeSection.find('.bundle-expand').is(':visible')){
                    nodeSection.find('.bundle-expand:not(.expand)').trigger('click');
                }
                nodeSection.addClass("validation_mandatory brMandatedBundleitem");
            } else {
                node.prop("disabled", false);
                node.prop("readOnly", false);
                node.removeAttr("onclick");
                node.removeAttr("tabindex");
                node.css("pointer-events", "");
                node.removeClass("disabled");
                nodeSection.find('.bundle-expand.expand').trigger('click');
                nodeSection.removeClass("validation_mandatory brMandatedBundleitem");
            }

            node.prop("checked", isMandatory).trigger("change", CHANGE_TYPE_PROGMATIC);

            var fieldName = node.attr("data-field-name");
            var nameParts = fieldName.split("_");

            if (nameParts.length > 1) {
                this.log("Triggering rules for " + fieldName + " post item selection change");
                this.executeBusinessRules(nameParts[1]);
            }
        },

        setFieldEditableStatus: function (fieldName, isEditable, fieldType, fieldElements) {
            var isDisabled = !isEditable;

            var node = fieldElements["node"];
            var nodeSection = fieldElements["nodeSection"];
            var nodeLabel = fieldElements["nodeLabel"];

            var parsedName = fieldName.match(/bundleitem_[0-9]+/);
            if (parsedName)
                return this.disableBundleItem(isEditable, nodeSection);

            nodeSection[isEditable ? "removeClass" : "addClass"]("disabled-field-group noParentChildAutofill");
            nodeSection.attr("aria-disabled",!isEditable);            

            // special handling for specific field types
            switch (fieldType) {
                case "custom_date":
                case "custom_date_time":
                    var dateNode = nodeSection.find('.date[data-field-name="' + fieldName +'"]');
                    isDisabled ? dateNode.attr("tabindex", -1) : dateNode.removeAttr('tabindex');
                    dateNode.prop("readOnly", isDisabled);

                    var timeNode = nodeSection.find('.support-time[data-field-name="' + fieldName +'"]');
                    timeNode.prop("readOnly", isDisabled);
                    isDisabled ? timeNode.attr("tabindex", -1) : timeNode.removeAttr('tabindex');
                    break;
                case "custom_checkbox":
                    nodeSection.css( 'pointer-events', (isEditable ? '' : 'none') );
                    isDisabled ? node.attr("tabindex", -1) : node.removeAttr('tabindex');
                    nodeSection.off("click" + this.eventsNameSpace);
                    break;
                case "attachment_ids":
                    nodeSection.find('.attach_file, input[type="file"], .btn, .dropdown')[isEditable ? "removeClass" : "addClass"]("disabled");
                    break;
                case "custom_attachment":
                    nodeSection.find('input[type="file"]').prop("disabled", isDisabled);
                    nodeSection.find('.attachment-input-wrapper .link-btn, .remove-all, .attachment-remove-btn').attr("tabindex", isEditable ? "0" : "-1");
                    break;
                case "custom_rich_text":
                    var frBox = nodeSection.find('.fr-box');
                    if (frBox.length) {
                        var frElement = frBox.find('.fr-element[role="textbox"]');
                        frElement.attr("contenteditable", isEditable);
                        frElement.attr("aria-disabled", !isEditable);
                        // contenteditable=false and aria-disabled only make the editor non-editable and announce disabled state;
                        // they do not remove the element from the tab order, so keyboard users can still focus it. We use
                        // tabindex="-1" when disabled so the editor and toolbar are skipped when tabbing
                        if (!isEditable) {
                            frElement.attr("tabindex", "-1");
                            frBox.find('button, a.fr-command').attr("tabindex", "-1");
                        } else {//Remove the tabindex when the field is editable
                            frElement.removeAttr("tabindex");
                            frBox.find('button, a.fr-command').removeAttr("tabindex");
                        }
                    }
                    break;
                default:
                    if (DROPDOWN_TYPE_FIELDS.indexOf(fieldType) !== -1){
                        node.powerselect(isDisabled ? "disable" : "enable");
                    }
                    else
                        node.prop("readOnly", isDisabled);
            }

            if(nodeSection.hasClass('custom_multi_select_dropdown') && isDisabled){
                nodeSection.find("a.remove-option").attr({ 'readOnly': isDisabled, 
                                                                'tabindex': '-1'});
            }
        },

        disableBundleItem: function (isEditable, nodeSection) {
            var node = nodeSection.find('.bundle-item-check');
            var checkedState = node.is(":checked");
            var nodeName = node.attr("name");
            var nodeId = node.attr("id");

            if (checkedState) {
                node.prop("checked", true);
            } else {
                node.prop("checked", false);
            }

            if (isEditable) {
                node.prop("disabled", false);
                node.prop("readOnly", false);
                node.removeAttr("onclick");
                node.removeAttr("tabindex");
                node.css("pointer-events", "");
                node.removeClass("disabled");
            } else {
                node.prop("disabled", true);
                node.prop("readOnly", true);
                node.attr("onclick", "return false");
                node.attr("tabindex", -1);
                node.css("pointer-events", "none");
                node.addClass("disabled");
            }
        },

        setFieldVisibleStatus: function (fieldName, isVisible, fieldType, fieldElements) {
            var nodeSection = fieldElements["nodeSection"];
            var nodeLabel = fieldElements["nodeLabel"];

            if (nodeSection.length) {
                nodeSection[isVisible ? "show" : "hide"]();
                nodeSection[isVisible ? "removeClass" : "addClass"]("hide noParentChildAutofill");
            }

            // hide the heading text in additional items section if all items are hidden
            var parsedName = fieldName.match(/bundleitem_[0-9]+/);
            if (parsedName){
                this.hideHeadingText();
                if(!isVisible){
                    this.removeBundleItem(fieldElements);
                }
            }
            if(typeof this.showOrHideBRConfigured === 'boolean' && jQuery(nodeSection).hasClass('attach-show-container')) {
                nodeSection[this.showOrHideBRConfigured ? "show" : "hide"]();
                nodeSection[this.showOrHideBRConfigured ? "removeClass" : "addClass"]("hide noParentChildAutofill");
            }
        },

        removeBundleItem: function (fieldElements) {
            var node = fieldElements["node"];
            node.prop("checked", false).trigger("change", CHANGE_TYPE_PROGMATIC);
        },

        hideHeadingText: function () {
            var additionalItemsSection = this.$form.find(".bundle-container");
            var visibleItems = additionalItemsSection.find(".bundle-items-container .bundle-section").not(".hide");
            var headingTextElements = additionalItemsSection.find(".bundle-header");

            (visibleItems.length === 0) ? headingTextElements.addClass("hide") : headingTextElements.removeClass("hide");
        },

        resetFieldValue: function (fieldName, fieldType, fieldElements, value) {
            value = value || "";

            var node = fieldElements["node"];
            var nodeSection = fieldElements["nodeSection"];

            var parsedName = fieldName.match(/bundleitem_[0-9]+/);
            if (parsedName)
                return this.resetBundleItem(node, nodeSection);

            if (fieldType === "custom_date") {
                var dateNode = nodeSection.find('[data-field-name="' + fieldName + '_date"]');
                if (dateNode.val()) dateNode.val(value);

                var timeNode = nodeSection.find('[data-field-name="' + fieldName + '_time"]');
                if (timeNode.val()) timeNode.val(value);
            } else {
                var node = nodeSection.find('[data-field-name="' + fieldName + '"]');

                if (node.val()) {
                    if (node.is(":checkbox")) {
                        node.prop("checked", Boolean(value));
                    } else {
                        node.val(value).trigger("change", CHANGE_TYPE_PROGMATIC);

                        if (DROPDOWN_TYPE_FIELDS.indexOf(fieldType) !== -1) {

                            node.powerselect("val", value);

                            if (!value && fieldType === "nested_field") {
                                // nested field options update by BR - max duration - approx .5s - [FS-44828]
                                setTimeout(jQuery.proxy(function () {
                                    var fieldMeta = fieldName.split("~");
                                    if (fieldMeta.length === 2) {
                                        var fieldState = this.fieldStates[fieldMeta[0]][fieldMeta[1]];
                                        var level2Name = fieldState["level_2_field_name"];
                                        var fieldElements = this.getFieldElements(level2Name);
                                        this.setFieldVisibleStatus(level2Name, false, 'nested_child', fieldElements);
                                        this.resetFieldValue(level2Name, 'nested_child', fieldElements)

                                        var level3Name = fieldState["level_3_field_name"];
                                        fieldElements = this.getFieldElements(level3Name);
                                        this.setFieldVisibleStatus(level3Name, false, 'nested_child', fieldElements);
                                        this.resetFieldValue(level3Name, 'nested_child', fieldElements)
                                    }
                                }, this), 500);
                            }
                        }
                    }
                }
            }
        },

        resetBundleItem: function(node, nodeSection) {
            if ( !(nodeSection.hasClass("brMandatedBundleitem")) ) return;

            node.prop("disabled", false);
            node.prop("readOnly", false);
            node.removeAttr("onclick");
            node.removeAttr("tabindex");
            node.css("pointer-events", "");
            node.removeClass("disabled");

            nodeSection.removeClass("validation_mandatory brMandatedBundleitem");

            node.prop("checked", false).trigger("change", CHANGE_TYPE_PROGMATIC);

            var fieldName = node.attr("data-field-name");
            var nameParts = fieldName.split("_");

            if (nameParts.length > 1) {
                this.log("Triggering rules for " + fieldName + " post item selection change");
                this.executeBusinessRules(nameParts[1]);
            }
        },

        getGlobalChoicesForField: function (itemId, fieldName, fieldType) {
            if (!this.fieldStates[itemId]) return [];
            if (!this.fieldStates[itemId][fieldName]) return [];
            if (fieldType != "nested_child") return this.fieldStates[itemId][fieldName]["choices"];
            return this.getGlobalChoicesForNestedChild(itemId, fieldName);
        },

        getGlobalChoicesForNestedChild: function (itemId, fieldName) {
            var nestedFieldName = fieldName.split("_level_")[0];
            var nestedFieldLevel = fieldName.split("_level_")[1];
            if (!this.fieldStates[itemId][nestedFieldName]) return [];

            var level1value = this.$form.find('[data-field-name="' + (itemId + "~" + nestedFieldName) + '"]').val();
            var level2value = this.$form.find('[data-field-name="' + this.fieldStates[itemId][nestedFieldName]["level_2_field_name"] + '"]').val();

            // get level 2 choices based on value of level 1
            var selectedChoice = this.fieldStates[itemId][nestedFieldName]["choices"].find(
                function (choice) { return choice.value == level1value; }
            );
            if (!selectedChoice) return [];
            if (nestedFieldLevel == "2") return selectedChoice.nested_choices;

            // get level 3 choices based on value of level 2
            selectedChoice = selectedChoice.nested_choices.find(
                function (choice) { return choice.value == level2value; }
            );
            if (!selectedChoice) return [];
            return selectedChoice.nested_choices;
        },

        // the possible values for populateOptionsList / removeOptionsList and their interpretations
        // null - no action will be taken
        // [] (explicit empty array) - will be treated reversal (reset options to origianl state)
        // [...] (non empty array) - options will be modified as per the content of the array

        populateDropdownOptions: function(itemId, fieldName, fieldType, dropdownOptions, fieldElements, isMandatory) {
            if (!this.fieldStates[itemId]) return this.log("Skip Populate/Remove; Item - " + itemId);
            if (!this.fieldStates[itemId][fieldName]) return this.log("Skip Populate/Remove; Item - " + itemId + "; field - " + fieldName);
            this.log("Dropdown options", dropdownOptions);

            var populateOptionsList = dropdownOptions.populateOptionsList;
            var removeOptionsList = dropdownOptions.removeOptionsList;
            var parentFieldName = dropdownOptions.parentFieldName;

            var isNestedChild = (fieldType == "nested_child");
            var isLookupField = (fieldType == "custom_multi_lookup") || (fieldType == "custom_lookup_bigint");
            var isMultiSelect = (fieldType == "custom_multi_select_dropdown");

            var isPopulateEmpty = isEmpty(populateOptionsList);
            var isRemoveEmpty = isEmpty(removeOptionsList);

            if (isNestedChild) {
                var parentPopulateOptions = this.fieldStates[itemId][parentFieldName]["populate"] || null;
                var parentRemoveOptions = this.fieldStates[itemId][parentFieldName]["remove"] || null;
                this.log("Parent dropdown options", { "populateOptionsList": parentPopulateOptions, "removeOptionsList": parentRemoveOptions });

                isPopulateEmpty = isPopulateEmpty && isEmpty(parentPopulateOptions);
                isRemoveEmpty = isRemoveEmpty && isEmpty(parentRemoveOptions);
            }

            var globalChoices = this.getGlobalChoicesForField(itemId, fieldName, fieldType);
            this.log("FieldState Choices", globalChoices);

            if (isEmpty(globalChoices) || (populateOptionsList === null && removeOptionsList === null))
                if (!isNestedChild || (parentPopulateOptions === null && parentRemoveOptions === null)) return;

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

            var globalChoiceIdsList = jQuery.map(
                globalChoices,
                function(choice) { return choice["id"]; }
            );

            var dropdownElement = fieldElements.node;
            var options = dropdownElement.children();
            var filteredChoices = [];
            var selectedMultiSelectChoices = [];
            if (isMultiSelect) selectedMultiSelectChoices = this.multiselectFieldValueAsArray(dropdownElement);

            // current options in DOM
            var currentOptionList = jQuery.map(
                options,
                function(option) { return option.value; }
            );

            // global choices reconciled with the options present in DOM
            filteredChoices = globalChoices.filter(function(globalChoice) {
                var filterKey = (isMultiSelect || isLookupField) ? "id" : "value";
                return (currentOptionList.indexOf(globalChoice[filterKey]) !== -1);
            });

            // current options with both id and value
            currentOptionList = jQuery.map(
                filteredChoices,
                function(choice) { return { "id": choice["id"], "value": choice["value"] }; }
            );

            // current options as id
            var currentOptionIdList = jQuery.map(
                filteredChoices,
                function(choice) { return choice["id"]; }
            );
            this.log("Current list of options", currentOptionIdList);

            if (!isPopulateEmpty) globalChoiceIdsList = populateOptionsList;
            else if (isNestedChild) globalChoiceIdsList = currentOptionIdList;

            // discard removed options from global list
            if (removeOptionsList && removeOptionsList.length > 0) {
                globalChoiceIdsList = globalChoiceIdsList.filter(function(choice) { return (removeOptionsList.indexOf(choice) === -1) });
            }
            this.log("Final list of options", globalChoiceIdsList);

            var optionsToBeRemoved = currentOptionIdList.filter(function(item) { return !(globalChoiceIdsList && globalChoiceIdsList.includes(item)) }) || [];
            this.log("Options removed", optionsToBeRemoved);

            if (isMandatory && isNestedChild && isEmpty(currentOptionIdList)) {
                    this.setFieldMandatoryStatus(itemId + "~" + fieldName, false, 'nested_child', fieldElements);
            }
            // remove options from DOM
            if (optionsToBeRemoved.length > 0) {
                for (var i = 0; i < options.length; i++) {
                    var option = options[i];
                    if (!option.value) continue; // handle the blank option
                    var optionIdValue = currentOptionList.find(
                        function(choice) {
                            var target = (isMultiSelect || isLookupField) ? choice.id : choice.value;
                            return target == option.value;
                        }
                    );
                    if (!optionIdValue) continue;
                    if ((optionsToBeRemoved.indexOf(optionIdValue.id) !== -1)) {
                        option.remove();
                        currentOptionList = currentOptionList.filter(function(option) { return option["id"] != optionIdValue["id"]; });
                        currentOptionIdList = currentOptionIdList.filter(function(option) { return option != optionIdValue["id"]; });
                    }
                }

                // hide nested child if all options are removed
                if (isNestedChild && isEmpty(currentOptionIdList)) {
                    // nested field options update by BR - max duration - approx .5s - [FS-44828]
                    setTimeout(jQuery.proxy(function() {
                        this.setFieldVisibleStatus(itemId + "~" + fieldName, false, 'nested_child', fieldElements);
                        this.setFieldMandatoryStatus(itemId + "~" + fieldName, false, 'nested_child', fieldElements);
                    }, this), 500);
                }
            }

            var optionsToBeAdded = [];
            if (!isNestedChild) optionsToBeAdded = globalChoiceIdsList.filter(function(item) { return !(currentOptionIdList && currentOptionIdList.includes(item)) }) || [];
            this.log("Options added", optionsToBeAdded);

            // add options to DOM
            if (optionsToBeAdded.length > 0) {
                var optionProperties;
                for (var i = 0; i < optionsToBeAdded.length; i++) {
                    optionProperties = globalChoices.find(
                        function(obj) { return obj["id"] == optionsToBeAdded[i]; }
                    );
                    if (!optionProperties) continue;
                    if (isLookupField) {
                        this.addLocationDropdownOption(dropdownElement, optionProperties, "id");
                    } else {
                        this.addNonLocationDropdownOption(dropdownElement, optionProperties, ((isMultiSelect) ? "id" : "value"));
                    }
                }
            }

            if (optionsToBeRemoved.length > 0 || optionsToBeAdded.length > 0) {
                dropdownElement.trigger("change", SR_CHANGE_TYPE_PROGMATIC);

                // reset multiselect field if selected choices were removed
                if (isMultiSelect) {
                    var selectedChoicesAfterRemove = selectedMultiSelectChoices.filter(function(item) { return !optionsToBeRemoved.includes(item) });
                    dropdownElement.val(selectedChoicesAfterRemove);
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

        addNonLocationDropdownOption: function(node, optionProperties, propKey) {
            var optionLabel = optionProperties["value"];
            var optionId = optionProperties["id"];
            var optionValue = optionProperties[propKey];
            var optObj = new Option(optionLabel, optionValue);
            optObj.setAttribute("data-id", optionId);
            node.append(optObj);
        },

        multiselectFieldValueAsArray: function (node) {
            var value = node.val();
            if (!value) return [];
            if (Array.isArray(value)) return value;
            return value.split();
        },

        setRules: function (businessRules) {
            this.businessRules = businessRules;
        },

        conditionEvaluationState: function(condition, ruleId, conditionIndex) {
            if (this.sensitiveBrConditionsState[condition.evaluate_on]) {
                var metaPointer = this.sensitiveBrConditionsState[condition.evaluate_on].current;
                var meta = this.sensitiveBrConditionsState[condition.evaluate_on][metaPointer];
                if (meta && meta[ruleId] && meta[ruleId][conditionIndex] !== null) {
                    this.logSensitiveComparison(condition, meta[ruleId][conditionIndex]);
                    return meta[ruleId][conditionIndex];
                }
            } else if((condition.evaluate_on === CURRENT_USER_EVALUATE_ON) && (condition.satisfied !== undefined)) {
                // If a logged-in user condition involves sensitive fields, it will be evaluated in the backend, and the result will be sent in the 'satisfied' property.
                this.logSensitiveComparison(condition, condition.satisfied);
                return condition.satisfied;
            }
        },

        logSensitiveComparison: function(condition, result) {
            this.log(
                'Comparing values :',
                {
                    "ConditionValue": condition.value,
                    "FormValue": 'sensitive info - unable to display',
                    "Operator": condition.operator
                }
            );
            this.log("Result : ", result);
        },

        isConditionSatisfied: function (condition, formData, itemId, ruleId, conditionIndex) {
            var conditionEvaluationState = this.conditionEvaluationState(condition, ruleId, conditionIndex);
            if (conditionEvaluationState !== undefined) {
                return conditionEvaluationState;
            }

            var name = condition.name,
                operator = condition.operator,
                value = condition.value,
                evaluate_on = condition.evaluate_on;

            // this block is to resolve date placeholders
            if (condition.placeholder && condition.placeholder === "true")
                value = this.datePlaceholderValue(formData, itemId, value);

            var nodeValue;
            switch (evaluate_on) {
                case "current_user":
                    nodeValue = this.currentUserData[name];
                    break;
                case "requester":
                    nodeValue = this.currentTicket["requester_email"][name];
                    break;
                case "requested_for":
                    nodeValue = this.currentTicket["requested_for"][name];
                    break;
                case "current_entity":
                case "service_request":
                    nodeValue = this.getFieldValue(condition, formData, itemId);
                    break;
            }

            value = value || "";
            nodeValue = nodeValue || "";

            var field_type = condition.field_type || "";

            if (field_type === "custom_multi_select_dropdown" ||
                field_type === "custom_multi_lookup") {
                nodeValue = nodeValue.split(",");
            }

            if ((this.formType === 'new_form' ||
                this.formType === 'edit_form') && 
                field_type === "custom_checkbox" &&
                nodeValue === "on") {
                nodeValue = "1";
            }

            // to handle decimal in costs
            if (field_type === "cost") {
                if (value)      value = String(Number(value));
                if (nodeValue)  nodeValue = String(Number(nodeValue));
            }
            else if (field_type === "quantity") {
                if (value)      value = String(Number(value));
                nodeValue = jQuery('#quantity-input-'+itemId).val() || "1";
            }

            var is_condition_satisfied = false;

            try {
                is_condition_satisfied = (field_type === "custom_date") ?
                    this.checkDateCondition(operator, value, nodeValue) :
                    this.checkCondition(operator, value, nodeValue);

            } catch (e) {
                this.log('exceptions while condition evaluation', e, condition);
            }

            this.log("Result : ", is_condition_satisfied);

            return is_condition_satisfied;
        },

        datePlaceholderValue: function (formData, itemId, value) {
            var displayId = this.displayIds[itemId];

            var valueSource = value.split('.')[0];
            var valueField = value.split('.')[1];
            var itemVals, resovedValue;

            switch (valueSource) {
                case "current_user":
                    resovedValue = this.currentUserData[valueField];
                    break;
                case "requester":
                    resovedValue = this.currentTicket["requester_email"][valueField];
                    break;
                case "requested_for":
                    resovedValue = this.currentTicket["requested_for"][valueField];
                    break;
                case "current_entity":
                    itemVals = this.currentTicket["requested_item_values"][displayId];

                    resovedValue = itemVals ? itemVals[valueField] : "";
                    break;
                case "service_request":
                    itemVals = formData["requested_item_values"][itemId];

                    if (itemVals && itemVals[valueField]) {
                        resovedValue = toISOString(itemVals[valueField]);
                    }
                    break;
                case "system":
                    if (valueField === 'current_date') {
                        var currentDate = new Date();
                        /**
                         * BR conditions involving dates check only dates (start of the day) and not time
                         * Set the current date's time as 00:00:00.000
                         * so that the BR conditions involving System.Current Date work fine
                         */
                        currentDate.setHours(0, 0, 0, 0);
                        resovedValue = currentDate;
                    }
                    break;
                default:
                    resovedValue = "";
            }

            return resovedValue;
        },

        checkCondition: function (operator, value, nodeValue) {
            var i;
            var valueString = String(value).toLowerCase().trim();
            var nodeValueString = String(Array.isArray(nodeValue) ? nodeValue : unescapeHtml(String(nodeValue))).toLowerCase().trim();

            var valueNumber = Number(value);
            var nodeValueNumber = nodeValue === '' ? NaN : Number(nodeValue);

            this.log(
                'Comparing values :',
                {
                    "ConditionValue": valueString,
                    "FormValue": nodeValueString,
                    "Operator": operator
                }
            );

            switch (operator) {
                case "not_selected":        return nodeValueNumber !== 1;
                case "selected":            return nodeValueNumber === 1;
                case "is":                  return nodeValueString === valueString;
                case "is_not":              return nodeValueString !== valueString;
                case "greater_than":        return nodeValueNumber > valueNumber;
                case "greater_than_or_eql": return nodeValueNumber >= valueNumber;
                case "less_than":           return nodeValueNumber < valueNumber;
                case "less_than_or_eql":    return nodeValueNumber <= valueNumber;
                case "is_empty":            return !nodeValueString;
                case "is_not_empty":        return !!nodeValueString;
                case "starts_with":         return nodeValueString.startsWith(valueString);
                case "ends_with":           return nodeValueString.endsWith(valueString);

                case "contains":
                case "includes":
                    if (!nodeValue) return false;

                    if (Array.isArray(value) && Array.isArray(nodeValue)) {
                        for (i = 0; i < value.length; i++) {
                            if ( nodeValue.indexOf(value[i] ) !== -1) return true;
                        }
                    }
                    
                    if (typeof value === "string")
                        return nodeValue.indexOf(value) !== -1;
                    
                    if (Array.isArray(value))
                        return value.indexOf(nodeValue) !== -1;

                    break;

                case "does_not_contain":
                case "does_not_include":
                    if (Array.isArray(value) && Array.isArray(nodeValue)) {
                        for (i = 0; i < value.length; i++) {
                            if ( nodeValue.indexOf(value[i] ) !== -1) return false;
                        }
                    }
                    
                    if (typeof value === "string")
                        return nodeValue.indexOf(value) === -1;
                    
                    if (Array.isArray(value))
                        return value.indexOf(nodeValue) === -1;

                    break;
            }

            return false;
        },

        checkDateCondition: function (operator, value, nodeValue) {
            var valueNumber = Number(value);
            var valueString = String(value).toLowerCase().trim();
            var nodeValueString = String(unescapeHtml(String(nodeValue))).toLowerCase().trim();

            this.log(
                'Comparing Date values :',
                {
                    "ConditionValue": valueString,
                    "FormValue": nodeValueString,
                    "Operator": operator
                }
            );

            var selectedDateObj = new Date(nodeValue);

            if (selectedDateObj.toString() === 'Invalid Date') {
                return operator === "is_empty";
            }

            var selectedDate = selectedDateObj.getTime();
            var conditionDate = new Date(value).getTime();

            if (operator === "is_in_the_range") {
                if (!Array.isArray(value)) {
                    value = value.split('-');
                }

                var startDate = new Date(value[0].trim().replace(/-/g, '/')).getTime();
                var endDate = new Date(value[1].trim().replace(/-/g, '/')).getTime();

                return (
                    (selectedDate === startDate) ||
                    (selectedDate > startDate) && (selectedDate < endDate) ||
                    (selectedDate === endDate)
                );
            }

            switch (operator) {
                case "is":                  return (selectedDate === conditionDate);
                case "is_not":              return (selectedDate !== conditionDate);
                case "greater_than":        return (selectedDate > conditionDate);
                case "greater_than_or_eql": return (selectedDate > conditionDate || (conditionDate === selectedDate));
                case "less_than":           return (selectedDate < conditionDate);
                case "less_than_or_eql":    return (selectedDate < conditionDate || (conditionDate === selectedDate));
                case "is_not_empty":        return !!nodeValueString;
                case "exactly_ago":         return this.getDaysDiff(selectedDate) === valueNumber;
                case "not_exactly_ago":     return this.getDaysDiff(selectedDate) !== valueNumber;
                case "exactly_away":        return this.getDaysDiff(selectedDate) === -valueNumber;
                case "not_exactly_away":    return this.getDaysDiff(selectedDate) !== -valueNumber;
                case "atleast_ago":         return valueNumber <= this.getDaysDiff(selectedDate);
                case "not_atleast_ago":     return !(valueNumber <= this.getDaysDiff(selectedDate));
                case "atleast_away":        return this.getDaysDiff(selectedDate) <= -valueNumber;
                case "not_atleast_away":    return !(this.getDaysDiff(selectedDate) <= -valueNumber);
            }

            return false;
        },

        getDaysDiff: function(selectedDate){
            var currentDate = new Date();
            var timeDiff = currentDate.getTime() - selectedDate;
             
            // To calculate the no. of days between two dates
            return Math.floor(timeDiff / (1000 * 3600 * 24));
        },

        processConditions: function (condition, formData, itemId, ruleId) {
            this.log("Conditions :", condition);
            var is_conditions_satisfied = false;

            var any = condition.any;
            var all = condition.all;
            var j = 0;
            if (any) {
                for (j = 0; j < any.length; j++) {
                    var anyCondition = any[j];
                    if (this.isConditionSatisfied(anyCondition, formData, itemId, ruleId, j)) {
                        is_conditions_satisfied = true;
                        break;
                    }
                }
            } else if (all) {
                for (j = 0; j < all.length; j++) {
                    var allCondition = all[j];
                    is_conditions_satisfied = this.isConditionSatisfied(allCondition, formData, itemId, ruleId, j);
                    if (!is_conditions_satisfied) break;
                }
            } else {
                is_conditions_satisfied = true;
            }

            this.log(
                "Conditions Satisfied : ",
                is_conditions_satisfied
            );
            return is_conditions_satisfied;
        },

        runValidationRules: function (rules, formData) {
            this.log("Executing validation Rules");

            var hasExceptions = false;
            for (var i = 0; i < rules.length; i++) {
                var rule = rules[i];
                if (rule.is_validation) {
                    this.logGroup("Executing Rule :", i + 1);

                    var condition = rule.condition_data,
                        actionData = rule.action_data.action,
                        itemId = this.displayIds[rule.item_id];

                    var errorMsg = DOMPurify.sanitize(actionData[0]["name"]);

                    var isRuleConditionSatisfied = this.processConditions(condition, formData, itemId, rule.id);

                    if (isRuleConditionSatisfied) {
                        var itemInput = this.$form.find('[name="requested_item_values[' + itemId + '][selected]"]');
                        //Business rules validation on edit should not skip if the form requested-item-edit-form is present and not hidden
                        var skipValidation = !this.validateOnSubmit;
                        if(this.$form.hasClass("requested-item-edit-form") && !this.$form.hasClass("hide")) {
                            skipValidation = false;
                        }
                        // if item is not default SR item (if it's bundle item - will be wrapped with 'bundle-items-container' instead 'service-item-details')
                        if (skipValidation && !itemInput.closest('.service-item-details').length) {
                            var bundleItemSelector = ".bundle-items-container #bundle-checkbox-" + itemId;
                            var itemElement = this.$form.find(bundleItemSelector);

                            if (!itemElement.length || !itemElement.is(":checked")) {
                                this.log("Item " + itemId + " not selected; Skipping validation");
                                continue;
                            }
                        }

                        this.showToast(errorMsg);
                        hasExceptions = true;
                        break;
                    }

                    this.logGroupEnd();
                }
            }
            if (!hasExceptions) {
                this.clearToast();
            }
            return hasExceptions;
        },

        updateFieldStates: function (itemRequiredState, formData, fieldItemId) {
            this.placeReqFieldStates = {};
            for(var itemId in itemRequiredState) {
                
                if (fieldItemId && fieldItemId !== itemId) {
                    this.log("Skipping UpdateFieldStates: Field Item ID - " + fieldItemId + " ; RequiredState Item ID - " + itemId);
                    continue;
                }

                var requiredState = itemRequiredState[itemId];
                for (var fieldName in requiredState) {
                    var fieldStates = requiredState[fieldName];

                    if (PLACE_REQUEST_FIELDS.includes(fieldName)) {
                        if (this.placeReqFieldStates[itemId]) {
                            this.placeReqFieldStates[itemId][fieldName] = cloneDeep(fieldStates);
                        } else {
                            this.placeReqFieldStates[itemId] = {[fieldName]: cloneDeep(fieldStates)};
                        }
                        continue;
                    }
                    
                    var isBundledItemAction = fieldName.match(/bundleitem_[0-9]+/);

                    var fieldType = fieldStates["field_type"];
                    var isVisible = fieldStates["visible"];
                    var isEditable = fieldStates["editable"];
                    var isMandatory = fieldStates["mandatory"] && isVisible && isEditable;
                    var field_data_source = fieldStates['data_source'];

                    if (isBundledItemAction) {
                        isMandatory = fieldStates["mandatory"] && isVisible;
                        if (isMandatory) isEditable = false;
                    }

                    if (fieldType == 'nested_child') continue;

                    var nodeFieldName = itemId + "~" + fieldName;

                    var fieldElements = this.getFieldElements(nodeFieldName);

                    this.setFieldVisibleStatus(nodeFieldName, isVisible, fieldType, fieldElements);

                    // Skip formula fields - they are computed read-only values, not user input
                    if (!isVisible && this.formType === "new_form" && CUSTOM_FIELD_TYPES.indexOf(fieldType) !== -1 && !this.isFormulaField(itemId, fieldName)) {
                        this.resetFieldValue(nodeFieldName, fieldType, fieldElements);
                    }

                    this.setFieldMandatoryStatus(nodeFieldName, isMandatory, fieldType, fieldElements,field_data_source);
                    this.setFieldEditableStatus(nodeFieldName, isEditable, fieldType, fieldElements);

                    if ((DROPDOWN_TYPE_FIELDS.indexOf(fieldType) !== -1)) {
                        var populateOptionsList = parseOptions(requiredState, fieldName, fieldType, "populate");
                        var removeOptionsList = parseOptions(requiredState, fieldName, fieldType, "remove");

                        var dropdownOptions = {
                            "populateOptionsList": populateOptionsList,
                            "removeOptionsList": removeOptionsList,
                            "parentFieldName": null
                        };
                        this.logGroup("Populate/Remove for field: " + fieldName + "; item: " + itemId);
                        this.populateDropdownOptions(itemId, fieldName, fieldType, dropdownOptions, fieldElements);
                        this.logGroupEnd();
                    }

                    if (fieldType === "nested_field") {
                        var level2Name = fieldStates["level_2_field_name"];
                        var level2NameWithoutItemId = fieldName + "_level_2";

                        if (!level2Name) continue;
                        fieldElements = this.getFieldElements(level2Name);
                        this.setFieldEditableStatus(level2Name, isEditable, 'nested_child', fieldElements);
                        this.setFieldMandatoryStatus(level2Name, isMandatory, 'nested_child', fieldElements,field_data_source);

                        dropdownOptions = {
                            "populateOptionsList": requiredState[level2NameWithoutItemId]["populate"] || null,
                            "removeOptionsList": requiredState[level2NameWithoutItemId]["remove"] || null,
                            "parentFieldName": fieldName
                        };
                        this.logGroup("Populate/Remove for field: " + level2NameWithoutItemId + "; item: " + itemId);
                        this.populateDropdownOptions(itemId, level2NameWithoutItemId, 'nested_child', dropdownOptions, fieldElements, isMandatory);
                        this.logGroupEnd();

                        var level3Name = fieldStates["level_3_field_name"];
                        var level3NameWithoutItemId = fieldName + "_level_3";

                        if (!level3Name) continue;
                        fieldElements = this.getFieldElements(level3Name);
                        this.setFieldEditableStatus(level3Name, isEditable, 'nested_child', fieldElements);
                        this.setFieldMandatoryStatus(level3Name, isMandatory, 'nested_child', fieldElements,field_data_source);

                        dropdownOptions = {
                            "populateOptionsList": requiredState[level3NameWithoutItemId]["populate"] || null,
                            "removeOptionsList": requiredState[level3NameWithoutItemId]["remove"] || null,
                            "parentFieldName": level2NameWithoutItemId
                        };
                        this.logGroup("Populate/Remove for field: " + level3NameWithoutItemId + "; item: " + itemId);
                        this.populateDropdownOptions(itemId, level3NameWithoutItemId, 'nested_child', dropdownOptions, fieldElements, isMandatory);
                        this.logGroupEnd();
                    }
                }
            }
        },

        getFieldElements: function (fieldName, formElement) {
            var fieldElements = {};

            if(!formElement)
                formElement = this.$form;

            fieldElements["node"] = formElement.find('[data-field-name="' + fieldName + '"]');
            fieldElements["nodeSection"] = formElement.find('[data-field-section="' + fieldName + '"]');
            fieldElements["nodeLabel"] = formElement.find('[data-field-label="' + fieldName + '"]');

            return fieldElements;
        },

        // Check if a field is a formula field by looking up its definition in this.fields
        isFormulaField: function (itemId, fieldName) {
            var field = this.getFieldConfig(itemId, fieldName);
            return field && field.field_options && field.field_options.formula === "true";
        },

        getFieldConfig: function (itemId, fieldName) {
            var itemFields = this.fields[itemId] || [];
            function findFieldByNameInTree(fields) {
                var matchingField = null;
                if (!Array.isArray(fields) || fields.length === 0) return matchingField;
                fields.forEach(function (fieldDef) {
                    if (fieldDef && fieldDef.name === fieldName) {
                        matchingField = fieldDef;
                    }
                    var dependentFields = fieldDef && fieldDef.fields;
                    if (Array.isArray(dependentFields) && dependentFields.length > 0 && !matchingField) {
                        var foundInChildren = findFieldByNameInTree(dependentFields);
                        if (foundInChildren) matchingField = foundInChildren;
                    }
                });
                return matchingField;
            }
            return findFieldByNameInTree(itemFields);
        },

        processActions: function (actions, requiredState, reversal) {
            this.log("Actions :", actions);

            for (var i = 0; i < actions.length; i++) {
                var action = actions[i];
                var actionName = action["property"], fieldNames = action["name"];

                for (var j = 0; j < fieldNames.length; j++) {
                    var fieldName = fieldNames[j];
                    var field = requiredState && requiredState[fieldName];

                    var feildCopy = cloneDeep(field);
                    var isBundledItemAction = fieldName.match(/bundleitem_[0-9]+/);

                    if (!field) {
                        this.log('Skipping process action iteration as ' + fieldName + ' is not available in RequiredState');
                        continue;
                    };

                    switch (actionName) {
                        case "hide":
                            field["visible"] = false !== reversal;
                            break;
                        case "show":
                            field["visible"] = true !== reversal;
                            break;
                        case "enable":
                            field["editable"] = true !== reversal;
                            break;
                        case "disable":
                            field["editable"] = false !== reversal;
                            break;
                        case "mandate":
                            // we can mandate disabled bundle items
                            if (field["visible"] && (isBundledItemAction || field["editable"]))
                                field["mandatory"] = true !== reversal;

                            // mandatory bundle items are disabled in UI
                            if (isBundledItemAction && field["mandatory"]) field["editable"] = false;

                            // if the field was previously mandated and unmandated now, make the field editable
                            if (feildCopy["mandatory"] && !field["mandatory"]) field["editable"] = true;
                            break;
                        case "unmandate":
                            field["mandatory"] = false !== reversal;

                            if (feildCopy["mandatory"] && !field["mandatory"]) field["editable"] = true;
                            break;
                        case "populate":
                            if (reversal)
                                field["populate"] = [];
                            else {
                                field["populate"] = action["values"];
                                field["remove"] = null;
                            }
                            break;
                        case "remove":
                            if (reversal)
                                field["remove"] = [];
                            else
                                field["remove"] = (field["remove"] || []).concat(action["values"]);
                            break;
                    }
                }
            }
            this.log('RequiredState >>>', cloneDeep(requiredState));
            this.logGroupEnd();
        },

        getSerializeFormJSON: function() {
            var self = this;
            var disabled = this.$form.find(":input:disabled").removeAttr("disabled");
            var formData = this.$form.serializeJSON();
            disabled.attr("disabled", true);

            this.$form.find('select[multiple]').each(function(){
                var field_name = jQuery(this).attr('data-field-name'),
                    name, item_id;
                if(field_name && field_name.indexOf('~') > 0){
                    item_id = field_name.split('~')[0];
                    name = field_name.split('~')[1];
                    if(item_id && name) {
                        if(self.formType === 'new_form' && formData.requested_item_values[item_id] &&
                            formData.requested_item_values[item_id].requested_item_value_attributes) {
                            formData.requested_item_values[item_id].requested_item_value_attributes[name] = jQuery(this).powerselect('value');
                        } else if(self.formType === 'edit_form' && formData.requested_item && formData.requested_item.custom_fields) {
                            formData.requested_item.custom_fields[name] = jQuery(this).powerselect('value');
                        }
                    }
                }
            });

            return formData;
        },

        processFormData: function (data) {
            var dataVals = data["requested_item_values"];

            var dataCopy = cloneDeep(data);
            var dataCopyVals = dataCopy["requested_item_values"];

            for(var displayId in dataVals)
                dataCopyVals[displayId] = flattenObject(dataVals[displayId]);

            return dataCopy;
        },

        processSREditFormData: function (data) {
            // there will be only one item in itemCosts for edit

            var itemId = Object.keys(this.itemCosts)[0];
            
            var displayId = this.displayIds[itemId];

            var dataCopy = cloneDeep(data);

            var reqItemVals = {}
            reqItemVals[displayId] = flattenObject(dataCopy['requested_item']);

            return { "requested_item_values": reqItemVals };
        },

        handleDatesInFormData: function (formData) {
            for (var itemId in this.fieldStates) {
                var itemFieldState = this.fieldStates[itemId];

                for (var fieldName in itemFieldState) {
                    var fieldType = itemFieldState[fieldName].field_type;
                    if (!(fieldType === 'custom_date' || fieldType === 'custom_date_time')) continue;

                    var itemFormVals = formData["requested_item_values"][itemId];

                    if (!itemFormVals) {
                        this.log("Data not found for item #" + itemId);
                        continue;
                    };

                    var inputDateName = fieldName + "_date";
                    var inputDate = itemFormVals[inputDateName];

                    itemFormVals[fieldName] = inputDate || "";
                }
            }

            return formData;
        },

        getFormData: function () {
            var data = this.getSerializeFormJSON();

            var formData;

            // SR ticket edit form data is handled differently from new SR form data and other(journey) SR forms
            if (this.isSREditForm) {
                formData = this.processSREditFormData(data);
            } else {
                formData = this.processFormData(data);
            }

            return this.handleDatesInFormData(formData);
        },

        getFieldValue: function (condition, itemData, itemId) {
            if (condition.evaluate_on !== "service_request" &&
                condition.evaluate_on !== "current_entity")
                return "";

            var value;
            var itemVals = itemData["requested_item_values"][itemId];
            var requestedItemId = Object.keys(this.displayIds)[0];
            if (!itemVals) {
                this.log("Data not found for item #" + itemId);
                return "";
            };

            switch (condition.field_type) {
                case "cost":
                    value = this.itemCosts[requestedItemId];
                    break;
                case "delivery_time":
                    value = this.deliveryTimes[requestedItemId];
                    break;
                case "custom_date":
                    value = itemVals[condition.name+'_date'] && toISOString(itemVals[condition.name+'_date']);
                    break;
                default:
                    value = itemVals[condition.name];
            }

            return value;
        },

        executeValidationRules: function () {
            var rules = this.businessRules;
            var formData = this.getFormData();
            return this.runValidationRules(rules, formData);
        },

        executeBusinessRules: function (fieldItemId) {
            var rules = this.businessRules;
            var formData = this.getFormData();

            var itemRequiredState = this.fieldStates;
            for (var i = 0; i < rules.length; i++) {
                var rule = rules[i];
                var itemId = this.displayIds[rule.item_id];
                var requiredState = itemRequiredState[itemId];
                
                if (fieldItemId && fieldItemId !== itemId) {
                    this.log("Skipping Rule: Field Item ID - " + fieldItemId + " ; Rule Item ID - " + itemId);
                    continue;
                }

                if (!requiredState) {
                    this.log("FieldStates does not have data for item #" + itemId);
                    continue;
                }

                if (!rule.validation) {
                    var condition = rule.condition_data,
                        action = rule.action_data.action,
                        reverse = rule.is_reversible;

                    this.logGroup("Executing Rule :", i + 1, " Reversible :", reverse);

                    if (this.processConditions(condition, formData, itemId, rule.id)) {
                        this.processActions(action, requiredState, false);
                    } else if (reverse) {
                        this.processActions(action, requiredState, true);
                    }

                    this.logGroupEnd();
                }
            }

            this.log('Final requiredState : ', cloneDeep(itemRequiredState));

            this.updateFieldStates(itemRequiredState, formData, fieldItemId);
        },

        updatePlaceRequesFieldStates : function () {
            this.$placeRequestForm = jQuery(this.placeRequestFormSelector);

            var disablePlaceReqFields = function(fieldStates, fieldName) {    
                var isDisabled = !fieldStates["editable"];
            
                var fieldElements = this.getFieldElements(fieldName, this.$placeRequestForm);
                var node = fieldElements["node"];
                var nodeSection = fieldElements["nodeSection"];
                if(fieldName == "requested_for"){
                    var requester_email = this.$placeRequestForm.find('#requester_email');    
                    if (requester_email.length > 0) {
                        requester_email.prop("readOnly", isDisabled);
                        requester_email.prop("disabled", isDisabled);
                    }
                }
                
                nodeSection[!isDisabled ? "removeClass" : "addClass"]("disabled-field-group noParentChildAutofill");
                nodeSection.attr("aria-disabled", isDisabled);            
                node.prop("readOnly", isDisabled);
                node.prop("disabled", isDisabled);
                
            }.bind(this);

            for(var itemId in this.placeReqFieldStates) {
                var requiredState = this.placeReqFieldStates[itemId];
                for (var fieldName in requiredState) {
                    var fieldStates = requiredState[fieldName];
                    switch(fieldName) {
                        case "search_requester":
                            disablePlaceReqFields(fieldStates, "requested_for");
                            disablePlaceReqFields(fieldStates, "requested_for_someone");
                          break;
                        case "search_cc":
                            disablePlaceReqFields(fieldStates, "add_cc");
                          break;
                        default:
                            disablePlaceReqFields(fieldStates, fieldName);
                    }
                }
            }
        },

        verifyRulesOnSubmit: function (event, executor) {
            if (event) {
                return verifyRules(event, executor);
            }

            this.$submitBtn.on(
                "click" + this.eventsNameSpace, jQuery.proxy(function (event) {
                        verifyRules(event, this);
                        setTimeout(this.updatePlaceRequesFieldStates.bind(this),500);
                    }, this
                ))
        },

        cacheDOM: function () {
            this.$form = jQuery(this.formSelector);
            this.$submitBtn = jQuery(this.submitSelector);
        },

        createModuleObjects: function(){
            var allFields = this.fields;
            var currentObj = flattenObject(this.currentTicket);
            var currentField;
            
            for(var item_id in allFields){
                if (this.fieldStates[item_id]) continue;
                var currentItemFields = allFields[item_id];
                var sectionChildFields = [];
                this.fieldStates[item_id] = {};
                for(var i = 0; i < currentItemFields.length; i++){
                    currentField = currentItemFields[i];
                    this.currentTicket[currentField.name] = currentObj[currentField.name] || currentField.value;

                    if (currentField.field_options && currentField.field_options.section_info) {
                        var sectionFieldsInfo = currentField.field_options.section_info || [];
                        for (k = 0; k < sectionFieldsInfo.length; k++) {
                            sectionChildFields = sectionChildFields.concat(sectionFieldsInfo[k].sectionFields);
                        }
                    }

                    this.setFieldStateValues(item_id, currentField);
                    if(currentField.fields && currentField.fields.length){
                        for(var j=0; j<currentField.fields.length; j++){
                            var currentChildField = currentField.fields[j];
                            this.currentTicket[currentChildField.name] = currentObj[currentChildField.name] || currentChildField.value;
                            // If the dependent field is not a field of the section, set the field type as 'nested_child'. (3rd param of setFieldStateValues)
                            this.setFieldStateValues(
                                item_id,
                                currentChildField,
                                sectionChildFields.indexOf(currentChildField.id) === -1 ? 'nested_child' : ''
                            );
                        }
                    }
                }
                this.fieldStates[item_id]["attachment_ids"] = {
                    visible: true,
                    editable: true,
                    mandatory: this.areAttachmentsMandatory[item_id]
                };

                // skip description field for bundle items
                if(FEATURES.service_request_description && this.formItemId === item_id){
                    this.fieldStates[item_id]["description_html"] = {
                        visible: true,
                        editable: true,
                        mandatory: false
                    };
                }
                this.fieldStates[item_id]["search_requester"] = {
                    editable: true
                };
                this.fieldStates[item_id]["search_cc"] = {
                    editable: true
                };
            }
            this._originalFieldStates = cloneDeep(this.fieldStates);
            this.currentTicket["requester_email"] = this.currentTicket["requester_email"] || this.currentUserData || {};
            this.currentTicket["requested_for"] = this.currentTicket["requested_for"] || {};
        },

        setFieldStateValues: function(item_id, currentField, nestedFieldType) {
            this.fieldStates[item_id][currentField.name] = {
                field_type: currentField.type,
                visible: this.visiblityOfField(currentField), 
                editable: currentField.editable, 
                mandatory: currentField.required,
                choices: currentField.choices
            }

            if(currentField.type == 'custom_lookup_bigint' || currentField.type == 'custom_multi_lookup'){
                this.fieldStates[item_id][currentField.name].data_source = currentField.field_options.data_source;
            }

            if (currentField.field_options && currentField.field_options.dependent === "true") {
                // update field_type from custom dropdown to nested_field; if has dependent choices (backend issue - to be fixed)
                if (currentField.type !== "nested_field") {
                    this.fieldStates[item_id][currentField.name].field_type = nestedFieldType || "nested_field";
                }

                // set nested_choices
                if (currentField.fields || [].length) {
                    this.setFieldNestedChoices(item_id, currentField);
                }
            }
        },

        setFieldNestedChoices: function(item_id, currentField){
            var fieldState = this.fieldStates[item_id][currentField.name],
                nestedChoices = fetchNestedChoices(currentField, [], fieldState, 1, item_id);

            for (var i = 0; i < currentField.choices.length; i++) {
                // set nested choices if not present
                if (!fieldState.choices[i].nested_choices) {
                    setNestedChoices(fieldState.choices[i], nestedChoices, 0);
                }
            }
        },

        // content fields will be visible in new page when only editable_in_portal is true and visible_in_portal is false in all cases.
        visiblityOfField: function(currentField){
          var isFormulaField = currentField.field_options && currentField.field_options.formula === 'true';
          if(this.formType == "new_form"){
           if (currentField.type == 'custom_content') return currentField.editable;
           if (isFormulaField) return currentField.field_options.displayed_to_requester !== 'false';
           return this.isSrEditFeature ? (currentField.field_options.requester_can_edit === 'true') : (currentField.field_options.visible_in_portal && currentField.editable);
          }
          else{
           if (isFormulaField) return currentField.field_options.displayed_to_requester !== 'false';
           return this.isSrEditFeature
                    ? (currentField.field_options.displayed_to_requester === 'true')
                    : currentField.field_options.visible_in_portal;
           } 
        },

        init: function () {
            this.cacheDOM();
            this.createModuleObjects();
            this.startValidator();
            this.verifyRulesOnSubmit();
            this.executeBusinessRules();
        },

        reset: function () {
            this.stopValidator();
            this.businessRules = []
        },

        applyRulesOnNode: function (node) {
            var dataSelector = node.data("field-name");
            
            // try to look for the closest lookup field section and find the node using the section as reference.
            if (!dataSelector) {
                var section = node.closest("[data-field-section]");

                if (section.hasClass("custom_multi_lookup") ||
                        section.hasClass("custom_lookup_bigint") ||
                        section.hasClass("autocomplete_dropdown") ||
                        section.hasClass("custom_date_time"))
                    dataSelector = section.find("[data-field-name]").data("field-name");
            }

            if (!dataSelector) {
                this.log("it is not a valid node for business rules", node);
                return;
            }

            var itemId = dataSelector.split("~")[0];
            // when dataselector doesn't have item id (attachments)
            if (itemId === dataSelector) itemId = "";

            this.executeBusinessRules(itemId);
        },

        startValidator: function () {
            // SECTION_TRIGGER_SR_BUSINESS_RULES event will be triggered when the section fields are become visible
            jQuery(document)
                .off("SECTION_TRIGGER_SR_BUSINESS_RULES")
                .on("SECTION_TRIGGER_SR_BUSINESS_RULES", {brValidatorContext: this}, function(event, fieldName) {
                    var brContext = event.data && event.data.brValidatorContext;
                    if (brContext){
                        var node = brContext.$form.find('[data-field-name="' + fieldName + '"]');
                        brContext.applyRulesOnNode(node);
                    }
                });

            this.startValidatorWithContainer(this.formSelector);
        },

        startValidatorWithContainer: function (selector) {
            var blurEventSelector = selector + " input[type='text']:not(.autocomplete_field), textarea";
            var changeEventSelector = selector + ' select:not(.monthSelector, .yearSelector), '+ selector +' input[type="checkbox"], ' + selector+ " input.hasDatePicker";
            var remoteSelectEventSelector = selector + " .custom_lookup_bigint.autocomplete_dropdown div[data-power-select-id], .custom_multi_lookup.autocomplete_dropdown div[data-power-select-id]",
                clearEventSelect = selector + " .custom_lookup_bigint.autocomplete_dropdown button.lookup-field-clear," + selector + " .date-time-picker .btn-clear";
            var executeRulesEvent = this.triggerRules.bind(this);
            //Blur event for Datepicker, Select
            for(var ele of document.querySelectorAll(blurEventSelector)){
                ele.addEventListener("blur", executeRulesEvent);
            }
            
            //Change event for Datepicker, Select
            for(var ele of document.querySelectorAll(changeEventSelector)){
                ele.addEventListener("change", executeRulesEvent);
            }
            
            // Update event for autocomplete fields.
            for(var ele of document.querySelectorAll(remoteSelectEventSelector)){
                ele.addEventListener("update", executeRulesEvent);
            }

            // Click event for clear of automcomplete fields.
            for(var ele of document.querySelectorAll(clearEventSelect)){
                ele.addEventListener("click", executeRulesEvent);
            }
        },

        triggerRules: function(event, params){
            if (params && (params === CHANGE_TYPE_PROGMATIC || params === SR_CHANGE_TYPE_PROGMATIC)) {
                this.log("ignoring progmatic change");
                return;
            }
            var node = jQuery(event.target);
            if(event.target.classList.contains('lookup-field-clear')){
                node = jQuery(event.target).parent();
            }
            this.applyRulesOnNode(node);
        },

        stopValidator: function () {
            this.isFormValidationDisabled = true;
            this.$form.off(this.eventsNameSpace);
            this.$submitBtn.off(this.eventsNameSpace);
            jQuery(document).off(this.eventsNameSpace);
        },

        setDebugger: function (status) {
            status ? setLoggers() : resetLoggers();
        },

        showToast: function (message) {
            this.toastr = new FSToastr({
                message: message, 
                type: "error"
            }, true);
        },

        clearToast: function () {
            this.toastr && this.toastr.destroy();
        },

        applyPopulateRemoveOnAjaxResponse: function (itemId, fieldName, responseData) {
            if (!this.fieldStates[itemId]) return responseData;
            if (!this.fieldStates[itemId][fieldName]) return responseData;

            var populatedChoices = this.fieldStates[itemId][fieldName]["populate"];
            var removedChoices = this.fieldStates[itemId][fieldName]["remove"];
            var filteredData = responseData;

            if (Array.isArray(populatedChoices) && !isEmpty(populatedChoices)) {
                filteredData = responseData.filter(choice =>
                    populatedChoices.some(id => String(id) === String(choice.id))
                );
            }

            if (Array.isArray(removedChoices) && !isEmpty(removedChoices)) {
                filteredData = filteredData.filter(choice =>
                    !removedChoices.some(id => String(id) === String(choice.id))
                );
            }

            return filteredData;
        },

        getExcludeFieldStatesForItem: function(currentFieldStates, originalFieldStates) {
            var excludesMap = { disabled: [], hidden: [], optional: [] };
            Object.keys(currentFieldStates).forEach(function(fieldName) {
                var currentFieldState = currentFieldStates[fieldName];
                var originalFieldState = originalFieldStates[fieldName];
                if(currentFieldState && originalFieldState) {
                    if(originalFieldState.mandatory !== undefined && originalFieldState.mandatory && !currentFieldState.mandatory) {
                        // optional field
                        excludesMap.optional.push(fieldName);
                    }

                    if(originalFieldState.visible && !currentFieldState.visible) {
                        // br hidden field
                        excludesMap.hidden.push(fieldName);
                    }

                    if(originalFieldState.editable && !currentFieldState.editable) {
                        // br disabled field
                        excludesMap.disabled.push(fieldName);
                    }
                }
            });

            return excludesMap;
        },

        buildBRExcludeFieldStates: function() {
            var self = this;
            var currentFieldStatesMap = this.fieldStates;
            var originalFieldStatesMap = this._originalFieldStates;
            var excludeItemsMap = {};

            var displayIdToItemIdMap = Object.fromEntries(Object.entries(this.displayIds).map(([key, value]) => [value, key]));

            Object.keys(currentFieldStatesMap).forEach(function(displayId) {
                excludeItemsMap[displayIdToItemIdMap[displayId]] = self.getExcludeFieldStatesForItem(currentFieldStatesMap[displayId], originalFieldStatesMap[displayId]);
            });

            return excludeItemsMap;
        },


        getBRValidationExcludesToken: function() {
            var stringifyValues = function(obj) {
                return Object.keys(obj).reduce(function (acc, key) {
                    acc[key] = JSON.stringify(obj[key]);
                    return acc;
                }, {});
            }
            var excludeFieldStates = this.buildBRExcludeFieldStates();
            Object.keys(excludeFieldStates).forEach((itemId) => {
                excludeFieldStates[itemId] = stringifyValues(excludeFieldStates[itemId]);
            });
            return portalUtils.encodeAsJwt(excludeFieldStates);
        }
    };
    
    var setLoggers = function () {
        ServiceRequestBusinessRules.prototype.log = console.log;
        ServiceRequestBusinessRules.prototype.logGroup = console.group;
        ServiceRequestBusinessRules.prototype.logGroupEnd = console.groupEnd;
    };

    var resetLoggers = function () {
        ServiceRequestBusinessRules.prototype.log = function() {};
        ServiceRequestBusinessRules.prototype.logGroup = function() {};
        ServiceRequestBusinessRules.prototype.logGroupEnd = function() {};
    };

    __DEV__ ? setLoggers() : resetLoggers();
})(window.jQuery);
