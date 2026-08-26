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
        "attachment_ids"
    ];
    var DROPDOWN_TYPE_FIELDS = [
        "custom_dropdown",
        "nested_field",
        "nested_child",
        "custom_multi_select_dropdown",
        "custom_multi_lookup",
        "custom_lookup_bigint"
    ];
    var CURRENT_USER_EVALUATE_ON = 'current_user';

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


    var showToast = function (message) {
        if (typeof (toastr) != "undefined") {
            toastr.error(message);
        } else if (typeof (closeableFlash) != "undefined") {
            jQuery("#noticeajax").text(message).show();
            jQuery('html, body').animate({scrollTop: 0});
            closeableFlash("#noticeajax");
        }
    };

    var clearToast = function () {
        if (typeof (toastr) != "undefined") {
            toastr.clear();
        } else if (typeof (closeableFlash) != "undefined") {
            jQuery("#noticeajax").text("").hide();
        }
    };

    var parseNestedOptions = function(fieldName, fieldState, nestedValues, level, actionType) {
        if(level == 4) return;

        var key = (level > 1) ? fieldName + "_level_" + level : fieldName;
        var levelValues = jQuery.map(nestedValues || [], function(item){
            if(item.nested_options) parseNestedOptions(fieldName, fieldState, item.nested_options, level + 1, actionType);
            if( (actionType == "populate") || (actionType == "remove" && !item.nested_options) ) return item.display_id;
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

    window.ServiceRequestBusinessRules = function (businessRules, options) {
        this.businessRules = businessRules;
        this.options = options || {};
        this.timeZone = this.options.timeZone || moment().format();
        this.currentUserData = this.options["currentUserData"] || {};
        this.formSelector = this.options["formSelector"];
        this.submitSelector = this.options["submitSelector"];
        this.fieldStates = cloneDeep(this.options["fieldStates"] || {});
        this.currentTicket = this.options["currentTicket"] || {};
        this.formType = this.options["formType"] || "";
        this.itemCosts = this.options["itemCosts"] || {};
        this.displayIds = this.options["displayIds"] || {};
        this.employeeOnboardingForm = this.options["employeeOnboardingForm"] || false;
        this.deliveryTimes = this.options["deliveryTimes"] || {};
        this.eventsNameSpace = ".SR_BUSINESS_RULES";
        this.isFormValidationDisabled = false;
        this.isInitComplete = false;
        this.sensitiveBrConditionsState = { requester: {}, requested_for: {} };
        this.log('this.options', this.options);
    };


    ServiceRequestBusinessRules.prototype = {

        setFieldMandatoryStatus: function (fieldName, isMandatory, fieldType, fieldElements) {
            var node = fieldElements["node"];
            var nodeLabel = fieldElements["nodeLabel"];
            var nodeSection = fieldElements["nodeSection"];

            var parsedName = fieldName.match(/bundleitem_[0-9]+/);
            if (parsedName)
                return this.mandateBundleItem(isMandatory, node, nodeSection);

            var isMandateBefore = node.hasClass("required");

            isMandatory ? node.addClass("required") : node.removeClass("required");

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

            if(fieldName === "attachment_ids") {
                isMandateBefore = nodeSection.hasClass("mandate-attachment-section");

                var attachElement = nodeSection.find('input[type="file"]').eq(-1);

                if (isMandatory) {
                    attachElement.addClass("validate_item_attachment mandate-attachment-input");
                    nodeSection.addClass("mandate-attachment-section");
                } else {
                    attachElement.removeClass("validate_item_attachment mandate-attachment-input");
                    nodeSection.removeClass("mandate-attachment-section");
                }
            }
            
            if (nodeLabel.length) {
                var labelChildren = nodeLabel.children('sup');

                // attachments in portal v1
                if (labelChildren.length === 0) labelChildren = nodeLabel.siblings('sup');

                var labelChildrenCount = labelChildren.length;

                if (isMandatory) {
                    if (labelChildrenCount === 0) {
                        nodeLabel.append('<sup class="required_star">*</sup>');
                    }
                } else {
                    labelChildren.remove();
                }
            }

            if (node.is(":checkbox")) {
                var hiddenInput = node.prev('input[type="hidden"]');
                isMandatory ? hiddenInput.removeAttr("name") : hiddenInput.attr("name", node.attr("name"));
            }

            if (!isMandatory) node.removeClass("error");

            if (nodeSection.length && isMandateBefore && !isMandatory) {
                nodeSection.find("label[class=error]").remove();
                nodeSection.find("div[class=error]").remove();
                nodeSection.removeClass('error-group');
            }
        },

        mandateBundleItem: function (isMandatory, node, nodeSection) {
            if (!node.attr("data-field-name")) return;

            if (!isMandatory && !nodeSection.hasClass("brMandatedBundleitem")) return;

            if (isMandatory && nodeSection.hasClass("brMandatedBundleitem")) return;

            var nodeName = node.attr("name");
            var nodeId = node.attr("id");

            // handle the hidden input element added for mandatory items during page render
            var hiddenInput = node.siblings('input[type="hidden"]');
            if (!hiddenInput.length) {
                node.after( "<input type='hidden' name=" + nodeName + " id=" + nodeId + ">" );

                hiddenInput = node.siblings('input[type="hidden"]');
            }

            if (isMandatory) {
                hiddenInput.attr("name", nodeName);
                hiddenInput.attr("value", "true");

                node.prop("disabled", true);
                node.prop("readOnly", true);
                node.attr("onclick", "return false");
                node.attr("tabindex", -1);
                node.css("pointer-events", "none");
                node.addClass("disabled");

                nodeSection.addClass("validation_mandatory brMandatedBundleitem");
            } else {
                hiddenInput.remove();

                node.prop("disabled", false);
                node.prop("readOnly", false);
                node.removeAttr("onclick");
                node.removeAttr("tabindex");
                node.css("pointer-events", "");
                node.removeClass("disabled");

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
            var node = fieldElements["node"];
            var nodeSection = fieldElements["nodeSection"];
            var nodeLabel = fieldElements["nodeLabel"];

            var parsedName = fieldName.match(/bundleitem_[0-9]+/);
            if (parsedName)
                return this.disableBundleItem(isEditable, node);

            if (isEditable) {
                nodeSection.removeClass("disabled-field-group noParentChildAutofill");
            } else {
                nodeSection.addClass("disabled-field-group noParentChildAutofill");
            }

            // special handling for specific field types
            switch (fieldType) {
                case "custom_date":
                    var dateNode = nodeSection.find('[data-field-name="' + fieldName + '_date"]');
                    var timeNode = nodeSection.find('[data-field-name="' + fieldName + '_time"]');

                    if (isEditable) {
                        dateNode.prop("readOnly", false);
                        dateNode.removeAttr('tabindex');
                        if (this.employeeOnboardingForm) dateNode.css("pointer-events", "");

                        timeNode.prop("readOnly", false);
                        timeNode.removeAttr('tabindex');
                        if (this.employeeOnboardingForm) {
                            timeNode.css("pointer-events", "");
                            nodeLabel.css("pointer-events", "");
                        }
                    } else {
                        dateNode.prop("readOnly", true);
                        dateNode.attr("tabindex", -1);
                        if (this.employeeOnboardingForm) dateNode.css("pointer-events", "none");

                        timeNode.prop("readOnly", true);
                        timeNode.attr("tabindex", -1);
                        if (this.employeeOnboardingForm) {
                            timeNode.css("pointer-events", "none");
                            nodeLabel.css("pointer-events", "none");
                        }
                    }

                    break;
                case "custom_checkbox":
                    if (isEditable) {
                        node.removeAttr('tabindex');
                        node.prop("readOnly", false);
                        nodeSection.css("pointer-events", "");
                        if (jQuery.browser.msie) nodeSection.off("click" + this.eventsNameSpace);
                    } else {
                        node.attr("tabindex", -1);
                        node.prop("readOnly", true);
                        nodeSection.css("pointer-events", "none");
                        if (jQuery.browser.msie) nodeSection.on("click" + this.eventsNameSpace, function () { return false; });
                    }

                    break;
                case "attachment_ids":
                    var attachmentElements = '.attach_file, input[type="file"], .btn, .dropdown';

                    if (isEditable)
                        nodeSection.find(attachmentElements).removeClass("disabled")
                    else
                        nodeSection.find(attachmentElements).addClass("disabled");

                    break;
                default:
                    if (DROPDOWN_TYPE_FIELDS.indexOf(fieldType) !== -1)
                        node.select2("readonly", !isEditable);
                    else
                        node.prop("readOnly", !isEditable);

            }
        },

        disableBundleItem: function (isEditable, node) {
            if (!node.attr("data-field-name")) return;

            var checkedState = node.is(":checked");
            var nodeName = node.attr("name");
            var nodeId = node.attr("id");

            var hiddenInput = node.siblings('input[type="hidden"]');
            if (!hiddenInput.length) {
                node.after( "<input type='hidden' name=" + nodeName + " id=" + nodeId + ">" );

                hiddenInput = node.siblings('input[type="hidden"]');
            }

            if (checkedState) {
                node.prop("checked", true);
                hiddenInput.attr("value", "true");
            } else {
                node.prop("checked", false);
                hiddenInput.remove();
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
                if (isVisible) {
                    nodeSection.show().removeClass("hide noParentChildAutofill");
                } else {
                    nodeSection.hide().addClass("hide noParentChildAutofill");
                }

                // hide the heading text in additional items section if all items are hidden
                var parsedName = fieldName.match(/bundleitem_[0-9]+/);
                if (parsedName) this.hideHeadingText();
            }
        },

        hideHeadingText: function () {
            var additionalItemsSection = this.$form.find("#additional-items-section");
            var visibleItems = additionalItemsSection.find("ul#scrollable-container > li").not(".hide");
            var headingTextElements = additionalItemsSection.find(".section-heading-text");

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
                if (node.val()) {
                    if (node.is(":checkbox")) {
                        node.prop("checked", Boolean(value));
                    } else {
                        node.val(value).trigger("change", CHANGE_TYPE_PROGMATIC);

                        if (DROPDOWN_TYPE_FIELDS.indexOf(fieldType) !== -1) {

                            node.select2("val", value);

                            if (!value && fieldType === "nested_field") {
                                setTimeout(jQuery.proxy(function () {
                                    var fieldElements;

                                    var level2Name = fieldName + "_level_2";
                                    fieldElements = this.getFieldElements(level2Name);

                                    this.setFieldVisibleStatus(level2Name, false, 'nested_child', fieldElements);
                                    this.resetFieldValue(level2Name, 'nested_child', fieldElements)

                                    var level3Name = fieldName + "_level_3";
                                    fieldElements = this.getFieldElements(level3Name);

                                    this.setFieldVisibleStatus(level3Name, false, 'nested_child', fieldElements);
                                    this.resetFieldValue(level3Name, 'nested_child', fieldElements)
                                }, this), 500);
                            }
                        }
                    }
                }
            }
        },

        resetBundleItem: function(node, nodeSection) {
            if (!node.attr("data-field-name")) return;

            if ( !(nodeSection.hasClass("brMandatedBundleitem")) ) return;

            // handle the hidden input element
            var hiddenInput = node.siblings('input[type="hidden"]');
            hiddenInput.remove();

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
            var level2value = this.$form.find('[data-field-name="' + (itemId + "~" + nestedFieldName + "_level_2") + '"]').val();

            // get level 2 choices based on value of level 1
            var selectedChoice = _.find(
                this.fieldStates[itemId][nestedFieldName]["choices"],
                function (choice) { return choice.value == level1value; }
            );
            if (!selectedChoice) return [];
            if (nestedFieldLevel == "2") return selectedChoice.nested_choices;

            // get level 3 choices based on value of level 2
            selectedChoice = _.find(
                selectedChoice.nested_choices,
                function (choice) { return choice.value == level2value; }
            );
            if (!selectedChoice) return [];
            return selectedChoice.nested_choices;
        },

        // the possible values for populateOptionsList / removeOptionsList and their interpretations
        // null - no action will be taken
        // [] (explicit empty array) - will be treated reversal (reset options to origianl state)
        // [...] (non empty array) - options will be modified as per the content of the array

        populateDropdownOptions: function(itemId, fieldName, fieldType, dropdownOptions, fieldElements) {
            if (!this.fieldStates[itemId]) return this.log("Skip Populate/Remove; Item - " + itemId);
            if (!this.fieldStates[itemId][fieldName]) return this.log("Skip Populate/Remove; Item - " + itemId + "; field - " + fieldName);
            this.log("Dropdown options", dropdownOptions);

            var populateOptionsList = dropdownOptions.populateOptionsList;
            var removeOptionsList = dropdownOptions.removeOptionsList;
            var parentFieldName = dropdownOptions.parentFieldName;

            var isNestedChild = (fieldType == "nested_child");
            var isLookupField = (fieldType == "custom_multi_lookup") || (fieldType == "custom_lookup_bigint");
            var isCustomDropdown = (fieldType == "custom_dropdown");
            var isMultiSelect = (fieldType == "custom_multi_select_dropdown");

            var isPopulateEmpty = _.isEmpty(populateOptionsList);
            var isRemoveEmpty = _.isEmpty(removeOptionsList);

            if (isNestedChild) {
                var parentPopulateOptions = this.fieldStates[itemId][parentFieldName]["populate"] || null;
                var parentRemoveOptions = this.fieldStates[itemId][parentFieldName]["remove"] || null;
                this.log("Parent dropdown options", {"populateOptionsList": parentPopulateOptions, "removeOptionsList": parentRemoveOptions});

                isPopulateEmpty = isPopulateEmpty && _.isEmpty(parentPopulateOptions);
                isRemoveEmpty = isRemoveEmpty && _.isEmpty(parentRemoveOptions);
            }

            var globalChoices = this.getGlobalChoicesForField(itemId, fieldName, fieldType);
            this.log("FieldState Choices", globalChoices);

            if ( _.isEmpty(globalChoices) || (populateOptionsList === null && removeOptionsList === null) )
                if (!isNestedChild || (parentPopulateOptions === null && parentRemoveOptions === null)) return;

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

            var globalChoiceIdsList = _.map(
                globalChoices,
                function(choice) { return choice["id"]; }
            );

            var node = fieldElements.node;
            var options = node.children();
            var filteredChoices = [];
            var selectedMultiSelectChoices = [];
            var selectedCustomDropdown = "";
            if (isMultiSelect) selectedMultiSelectChoices = this.multiselectFieldValueAsArray(node);
            if (isCustomDropdown) selectedCustomDropdown = node.select2("val");

            // current options in DOM
            var currentOptionList = _.map(
                options,
                function(option) { return option.value; }
            );

            // global choices reconciled with the optionss present in DOM
            filteredChoices = _.filter(
                globalChoices,
                function (globalChoice) {
                    var filterKey = (isMultiSelect || isLookupField) ? "id" : "value";
                    return _.include(currentOptionList, globalChoice[filterKey]);
                }
            );

            // current options with both id and value
            currentOptionList = _.map(
                filteredChoices,
                function(choice) { return { "id": choice["id"], "value": choice["value"] }; }
            );

            // current options as id
            var currentOptionIdList = _.map(
                filteredChoices,
                function(choice) { return choice["id"]; }
            );
            this.log("Current list of options", currentOptionIdList);

            if (!isPopulateEmpty)       globalChoiceIdsList = populateOptionsList;
            else if (isNestedChild)     globalChoiceIdsList = currentOptionIdList;

            // discard removed options from global list
            if(removeOptionsList && removeOptionsList.length > 0) {
                globalChoiceIdsList = _.filter(
                    globalChoiceIdsList,
                    function (choice) { return !_.include(removeOptionsList, choice) }
                );
            }
            this.log("Final list of options", globalChoiceIdsList);

            var optionsToBeRemoved = _.difference(currentOptionIdList, globalChoiceIdsList) || [];
            this.log("Options removed", optionsToBeRemoved);

            // remove options from DOM
            if (optionsToBeRemoved.length > 0) {
                for (var i = 0; i < options.length; i++) {
                    var option = options[i];
                    if (!option.value) continue; // handle the blank option
                    var optionIdValue = _.find(
                        currentOptionList,
                        function (choice) {
                            var target = (isMultiSelect || isLookupField) ? choice["id"] : choice["value"];
                            return target == option.value;
                        }
                    );
                    if (!optionIdValue) continue;
                    if (_.include(optionsToBeRemoved, optionIdValue["id"])){
                        option.remove();
                        currentOptionList = _.filter(
                            currentOptionList,
                            function(option) { return option["id"] != optionIdValue["id"]; }
                        );
                        currentOptionIdList = _.filter(
                            currentOptionIdList,
                            function(option) { return option != optionIdValue["id"]; }
                        );
                    }
                }

                // hide nested child if all options are removed
                if ( isNestedChild && _.isEmpty(currentOptionIdList) ) {
                    setTimeout(jQuery.proxy(function () {
                        this.setFieldVisibleStatus(itemId + "~" + fieldName, false, 'nested_child', fieldElements);
                    }, this), 500);
                }
            }

            var optionsToBeAdded = [];
            if (!isNestedChild) optionsToBeAdded = _.difference(globalChoiceIdsList, currentOptionIdList);
            this.log("Options added", optionsToBeAdded);

            // add options to DOM
            if (optionsToBeAdded.length > 0) {
                for (var i = 0; i < optionsToBeAdded.length; i++) {
                    var optionProperties = _.find(
                        globalChoices,
                        function(choice) { return choice["id"] == optionsToBeAdded[i]; }
                    );
                    if(!optionProperties) continue;
                    isLookupField ?
                        this.addLocationDropdownOption(node, optionProperties, "id") :
                        this.addNonLocationDropdownOption(node, optionProperties, ((isMultiSelect) ? "id" : "value"));
                }
            }

            if(optionsToBeRemoved.length > 0 || optionsToBeAdded.length > 0) {
                node.trigger("change", SR_CHANGE_TYPE_PROGMATIC);

                // reset field if selected choice is removed
                if (isCustomDropdown) {
                    var isSelectedValuePresent = _.find(
                        currentOptionList,
                        function(option) { return selectedCustomDropdown == option["value"]; }
                    );
                    if (!isSelectedValuePresent) node.select2("val", "");
                }

                // remove the selected choices that were removed
                if (isMultiSelect) {
                    var selectedChoicesAfterRemove = _.difference(selectedMultiSelectChoices, optionsToBeRemoved, [""]);
                    node.select2("val", selectedChoicesAfterRemove);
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

        addNonLocationDropdownOption: function (node, optionProperties, propKey) {
            var optionLabel = optionProperties["html_unescaped_value"];
            var optionId = optionProperties["id"];
            var optionValue = optionProperties[propKey];

            var optObj = new Option(optionLabel, optionValue);
            if (this.fieldType == "edit_form" || this.employeeOnboardingForm)
                optObj = jQuery(optObj).attr("id", optionId);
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
                    nodeValue = this.currentTicket["requester"][name];
                    break;
                case "requested_for":
                    nodeValue = this.currentTicket["requested_for"][name];
                    break;
                case "current_entity":
                    nodeValue = this.getFieldValue(condition, this.currentTicket, itemId);
                    break;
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

            // to handle decimal in costs
            if (field_type === "cost") {
                if (value)      value = String(Number(value));
                if (nodeValue)  nodeValue = String(Number(nodeValue));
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
            var FILTER_DATE_FORMAT = getDateFormat("filter_format");
            var displayId = this.displayIds[itemId];

            var valueSource = value.split('.')[0];
            var valueField = value.split('.')[1];

            var itemVals, resovedValue;

            switch (valueSource) {
                case "current_user":
                    resovedValue = this.currentUserData[valueField];
                    break;
                case "requester":
                    resovedValue = this.currentTicket["requester"][valueField];
                    break;
                case "requested_for":
                    resovedValue = this.currentTicket["requested_for"][valueField];
                    break;
                case "current_entity":
                    itemVals = this.currentTicket["requested_item_values"][displayId];

                    resovedValue = itemVals ? itemVals[valueField] : "";
                    break;
                case "service_request":
                    itemVals = formData["requested_item_values"][displayId];

                    resovedValue = itemVals ? itemVals[valueField] : "";
                    break;
                case "system":
                    resovedValue = (valueField === "current_date") ? moment() : "";
                    break;
                default:
                    resovedValue = "";
            }

            return moment(resovedValue).format(FILTER_DATE_FORMAT);
        },

        checkCondition: function (operator, value, nodeValue) {
            var i;
            var valueString = String(value).toLowerCase().trim();
            var nodeValueString = String(unescapeHtml(nodeValue)).toLowerCase().trim();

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
            var nodeValueString = String(unescapeHtml(nodeValue)).toLowerCase().trim();
            var FILTER_DATE_FORMAT = getDateFormat("filter_format");

            this.log(
                'Comparing values :',
                {
                    "ConditionValue": valueString,
                    "FormValue": nodeValueString,
                    "Operator": operator
                }
            );

            // For French, '28 févr., 2024' will be the formatted value equivalent to '28-02-2024' according to FILTER_DATE_FORMAT. Hence, we are using the same format again to address the invalid date issue.
            var computedDate, selectedDate = moment(nodeValue, FILTER_DATE_FORMAT);

            if (!selectedDate.isValid()) {
                return operator === "is_empty";
            }

            if (operator === "is_in_the_range") {
                var startDate = moment(value[0]);
                var endDate = moment(value[1]);

                return (
                    selectedDate.isSame(startDate) ||
                    (selectedDate.isAfter(startDate) && selectedDate.isBefore(endDate)) ||
                    selectedDate.isSame(endDate)
                );
            }

            var conditionDate = moment(value);

            switch (operator) {
                case "is":                  return selectedDate.isSame(conditionDate);
                case "is_not":              return !selectedDate.isSame(conditionDate);
                case "greater_than":        return selectedDate.isAfter(conditionDate);
                case "greater_than_or_eql": return selectedDate.isSame(conditionDate) || selectedDate.isAfter(conditionDate);
                case "less_than":           return selectedDate.isBefore(conditionDate);
                case "less_than_or_eql":    return selectedDate.isSame(conditionDate) || selectedDate.isBefore(conditionDate);
                case "is_not_empty":        return !!nodeValueString;
                case "exactly_ago":         return this.checkExactlyAgo(selectedDate, valueNumber);
                case "not_exactly_ago":     return !this.checkExactlyAgo(selectedDate, valueNumber);
                case "exactly_away":        return this.checkExactlyAway(selectedDate, valueNumber);
                case "not_exactly_away":    return !this.checkExactlyAway(selectedDate, valueNumber);
                case "atleast_ago":         return this.checkAtleastAgo(selectedDate, valueNumber);
                case "not_atleast_ago":     return !this.checkAtleastAgo(selectedDate, valueNumber);
                case "atleast_away":        return this.checkAtleastAway(selectedDate, valueNumber);
                case "not_atleast_away":    return !this.checkAtleastAway(selectedDate, valueNumber);
            }

            return false;
        },

        checkExactlyAgo: function (selectedDate, valueNumber) {
            computedDate = moment().startOf('day').subtract(valueNumber, 'd');
            return computedDate.isSame(selectedDate.startOf('day'));
        },

        checkExactlyAway: function (selectedDate, valueNumber) {
            computedDate = moment().startOf('day').add(valueNumber, 'd');
            return computedDate.isSame(selectedDate.startOf('day'));
        },

        checkAtleastAgo: function (selectedDate, valueNumber) {
            computedDate = moment().startOf('day').subtract(valueNumber, 'd');
            return (
                computedDate.isSame(selectedDate.startOf('day')) ||
                    selectedDate.isBefore(computedDate.startOf('day'))
            );
        },

        checkAtleastAway: function (selectedDate, valueNumber) {
            computedDate = moment().startOf('day').add(valueNumber, 'd');
            return (
                computedDate.isSame(selectedDate.startOf('day')) ||
                    selectedDate.isAfter(computedDate.startOf('day'))
            );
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
                if (rule.validation) {
                    this.logGroup("Executing Rule :", i + 1);

                    var condition = rule.condition,
                        actionData = rule.action.action,
                        itemId = String(rule.item_id);

                    var errorMsg = actionData[0]["name"];

                    var isRuleConditionSatisfied = this.processConditions(condition, formData, itemId, rule.id);

                    if (isRuleConditionSatisfied) {
                        if (this.employeeOnboardingForm) {
                            // validate employee onboarding items only if they are selected

                            var itemSelectedElement = this.$form.find('[data-item-id="' + itemId + '"]');

                            if (itemSelectedElement.length && !itemSelectedElement.is(":checked")) {
                                this.log("Item " + itemId + " not selected; Skipping validation");
                                continue;
                            }

                        } else if (this.formType === "new_form") {
                            var displayId = this.displayIds[itemId];
                            var requestedItem = formData.requested_item_values[displayId];
                            
                            // requestedItem.selected is "true" for the "selected bundle items" / "default SR item"
                            if (!requestedItem || !requestedItem.selected) {
                                this.log("Item " + itemId + " not selected; Skipping validation");
                                continue;
                            }
                        }

                        showToast(errorMsg);
                        hasExceptions = true;
                        break;
                    }

                    this.logGroupEnd();
                }
            }
            if (!hasExceptions) {
                clearToast();
            }
            return hasExceptions;
        },

        updateFieldStates: function (itemRequiredState, formData, fieldItemId) {
            for(var itemId in itemRequiredState) {

                if (fieldItemId && fieldItemId !== itemId) {
                    this.log("Skipping UpdateFieldStates: Field Item ID - " + fieldItemId + " ; RequiredState Item ID - " + itemId);
                    continue;
                }

                var requiredState = itemRequiredState[itemId];
                for (var fieldName in requiredState) {
                    var fieldStates = requiredState[fieldName];
                    var isBundledItemAction = fieldName.match(/bundleitem_[0-9]+/);

                    var fieldType = fieldStates["field_type"];
                    var isVisible = fieldStates["visible"];
                    var isEditable = fieldStates["editable"];
                    var isMandatory = fieldStates["mandatory"] && isVisible && isEditable;

                    if (isBundledItemAction) {
                        isMandatory = fieldStates["mandatory"] && isVisible;
                        if (isMandatory) isEditable = false;
                    }

                    if (fieldType == 'nested_child') continue;

                    var nodeFieldName = (NON_ITEM_FIELDS.indexOf(fieldName) > -1) ? fieldName : itemId + "~" + fieldName;

                    var fieldElements = this.getFieldElements(nodeFieldName);

                    this.setFieldVisibleStatus(nodeFieldName, isVisible, fieldType, fieldElements);

                    if (!isVisible && this.formType === "new_form" && CUSTOM_FIELD_TYPES.indexOf(fieldType) !== -1)
                        this.resetFieldValue(nodeFieldName, fieldType, fieldElements);

                    this.setFieldEditableStatus(nodeFieldName, isEditable, fieldType, fieldElements);

                    this.setFieldMandatoryStatus(nodeFieldName, isMandatory, fieldType, fieldElements);

                    if (_.include(DROPDOWN_TYPE_FIELDS, fieldType)) {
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
                        var level2Name = nodeFieldName + "_level_2";
                        var level2NameWithoutItemId = fieldName + "_level_2";

                        fieldElements = this.getFieldElements(level2Name);
                        this.setFieldEditableStatus(level2Name, isEditable, 'nested_child', fieldElements);
                        this.setFieldMandatoryStatus(level2Name, isMandatory, 'nested_child', fieldElements);

                        dropdownOptions = {
                            "populateOptionsList": requiredState[level2NameWithoutItemId]["populate"] || null,
                            "removeOptionsList": requiredState[level2NameWithoutItemId]["remove"] || null,
                            "parentFieldName": fieldName
                        };
                        this.logGroup("Populate/Remove for field: " + level2NameWithoutItemId + "; item: " + itemId);
                        this.populateDropdownOptions(itemId, level2NameWithoutItemId, 'nested_child', dropdownOptions, fieldElements);
                        this.logGroupEnd();

                        var level3Name = nodeFieldName + "_level_3";
                        var level3NameWithoutItemId = fieldName + "_level_3";

                        fieldElements = this.getFieldElements(level3Name);
                        this.setFieldEditableStatus(level3Name, isEditable, 'nested_child', fieldElements);
                        this.setFieldMandatoryStatus(level3Name, isMandatory, 'nested_child', fieldElements);

                        dropdownOptions = {
                            "populateOptionsList": requiredState[level3NameWithoutItemId]["populate"] || null,
                            "removeOptionsList": requiredState[level3NameWithoutItemId]["remove"] || null,
                            "parentFieldName": level2NameWithoutItemId
                        };
                        this.logGroup("Populate/Remove for field: " + level3NameWithoutItemId + "; item: " + itemId);
                        this.populateDropdownOptions(itemId, level3NameWithoutItemId, 'nested_child', dropdownOptions, fieldElements);
                        this.logGroupEnd();
                    }
                }
            }
        },

        getFieldElements: function (fieldName) {
            var fieldElements = {};

            fieldElements["node"] = this.$form.find('[data-field-name="' + fieldName + '"]');
            fieldElements["nodeSection"] = this.$form.find('[data-field-section="' + fieldName + '"]');
            fieldElements["nodeLabel"] = this.$form.find('[data-field-label="' + fieldName + '"]');

            return fieldElements;
        },

        processActions: function (actions, requiredState, reversal) {
            this.log("Actions :", actions);

            for (var i = 0; i < actions.length; i++) {
                var action = actions[i];
                var actionName = action["property"], fieldNames = action["name"];

                for (var j = 0; j < fieldNames.length; j++) {
                    var fieldName = fieldNames[j];
                    var field = requiredState[fieldName];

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
                    }
                }
            }
            this.log('RequiredState >>>', cloneDeep(requiredState));
            this.logGroupEnd();
        },

        getSerializeFormJSON: function () {
            var disabled = this.$form.find(":input:disabled").removeAttr("disabled");
            var formData = this.$form.serializeJSON();
            disabled.attr("disabled", true);
            return formData;
        },

        getEmployeeOnboardingFormData: function (data) {
            var reqItemVals = {}
            var self = this;

            this.$form.find("[data-field-name]").each(function(index, element) {
                var nameAttr = jQuery(element).attr("data-field-name");
                var itemId = nameAttr.split("~")[0];
                var fieldName = nameAttr.split("~")[1];
                var displayId = self.displayIds[itemId];

                if (!reqItemVals[displayId])
                    reqItemVals[displayId] = {};

                // Need a backing jQuery val() to get the input element value for nested fields in EOB forms.
                // this is because they don't have the level suffixed name in the form like everywhere else.
                var formVal = data[fieldName];
                if (!formVal) {
                    var nestedElement = jQuery(element);
                    var nestedFieldName = nestedElement.attr('name');
                    formVal = nestedElement.val();
                    reqItemVals[displayId][nestedFieldName] = formVal;
                }
                if (Array.isArray(formVal))
                    formVal = formVal.join(",");

                reqItemVals[displayId][fieldName] = formVal;
            });

            for (var dispId in reqItemVals) {
                reqItemVals[dispId]["quantity"] = 1;
            }

            return { "requested_item_values": reqItemVals };
        },

        getNewFormData: function (data) {
            var dataVals = data["requested_item_values"];

            var dataCopy = cloneDeep(data);
            var dataCopyVals = dataCopy["requested_item_values"];

            for(var displayId in dataVals)
                dataCopyVals[displayId] = flattenObject(dataVals[displayId]);

            return dataCopy;
        },

        getEditFormData: function (data) {
            // there will be only one item in itemCosts for edit

            var itemId = Object.keys(this.itemCosts)[0];
            var displayId = this.displayIds[itemId];

            var dataCopy = cloneDeep(data);

            var reqItemVals = {}
            reqItemVals[displayId] = flattenObject(dataCopy["catalog_requested_item"]);

            return { "requested_item_values": reqItemVals };
        },

        handleSpecialCases: function (formData) {
            var FORM_DATE_FORMAT = getDateFormat("datetime_placeholder");
            var FILTER_DATE_FORMAT = getDateFormat("filter_format");

            for (var itemId in this.fieldStates) {
                var itemFieldState = this.fieldStates[itemId];

                for (var fieldName in itemFieldState) {
                    var displayId = this.displayIds[itemId];
                    var itemFormVals = formData["requested_item_values"][displayId];

                    if (!itemFormVals) {
                        this.log("Data not found for item #" + displayId);
                        continue;
                    };

                    switch(itemFieldState[fieldName]["field_type"]) {
                        case "custom_checkbox":
                            var itemIdFieldName = itemId + "~" + fieldName;
                            var checkElement = this.$form.find('[data-field-name="' + itemIdFieldName + '"]');

                            itemFormVals[fieldName] = checkElement.is(':checked') ? 1 : 0;

                            break;
                        case "custom_date":
                            var inputDateName = fieldName + "_date";
                            var inputDate = itemFormVals[inputDateName];

                            var dateObj = moment(inputDate, FORM_DATE_FORMAT);
                            itemFormVals[fieldName] = dateObj.isValid() ? dateObj.format(FILTER_DATE_FORMAT) : "";
                    }
                }
            }

            return formData;
        },

        // the serialized form data is transformed to be of the same structure for new and edit form
        getFormData: function () {
            var data = this.getSerializeFormJSON();

            var formData;

            if (this.employeeOnboardingForm)            formData = this.getEmployeeOnboardingFormData(data);
            else if (this.formType === "new_form")      formData = this.getNewFormData(data);
            else if (this.formType === "edit_form")     formData = this.getEditFormData(data);

            return this.handleSpecialCases(formData);
        },

        getFieldValue: function (condition, itemData, itemId) {
            if (condition.evaluate_on !== "service_request" &&
                condition.evaluate_on !== "current_entity")
                return "";

            var value;
            var displayId = this.displayIds[itemId];
            var itemVals = itemData["requested_item_values"][displayId];

            if (!itemVals) {
                this.log("Data not found for item #" + displayId);
                return "";
            };

            switch (condition.field_type) {
                case "cost":
                    value = this.itemCosts[itemId];
                    break;
                case "delivery_time":
                    value = this.deliveryTimes[itemId];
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

        executeBusinessRules: function (fieldItemId = "") {
            var rules = this.businessRules;
            var formData = this.getFormData();

            var itemRequiredState = this.fieldStates;
            for (var i = 0; i < rules.length; i++) {
                var rule = rules[i];

                var itemId = String(rule.item_id);
                if (fieldItemId && fieldItemId !== itemId) {
                    this.log("Skipping Rule: Field Item ID - " + fieldItemId + " ; Rule Item ID - " + itemId);
                    continue;
                }

                var requiredState = itemRequiredState[itemId];
                if (!requiredState) {
                    this.log("FieldStates does not have data for item #" + itemId);
                    continue;
                }

                if (!rule.validation) {
                    var condition = rule.condition,
                        action = rule.action.action,
                        reverse = rule.reverse;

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

        verifyRulesOnSubmit: function () {
            this.$submitBtn.on(
                "click" + this.eventsNameSpace, jQuery.proxy(function (event) {
                        var isValidForm = this.$form.valid();

                        this.log('isValidForm : ', isValidForm);

                        if (isValidForm) {
                            var hasExceptions = this.executeValidationRules();

                            this.log('hasExceptions : ', hasExceptions);

                            if (hasExceptions) {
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

        init: function () {
            this.cacheDOM();
            this.startValidator();
            this.verifyRulesOnSubmit();
            this.executeBusinessRules();
            this.isInitComplete = true;
        },

        reset: function () {
            this.stopValidator();
            this.businessRules = []
        },

        applyRulesOnNode: function (node) {
            var dataSelector = node.data("field-name");

            // change in lookup fields trigger blur event on text input elements autogenerated by select2.
            // try to look for the closest lookup field section and find the node using the section as reference.
            if (!dataSelector) {
                var section = node.closest("[data-field-section]");

                if (section.hasClass("custom_multi_lookup") ||
                        section.hasClass("custom_lookup_bigint") ||
                        section.hasClass("autocomplete_dropdown"))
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
            var textAndTextAreaSelector = "input[type='text']:not(.select2, .select2-focusser), input[type='url'], textarea",
                remoteEventSelector = "input[type='text'].lookup-autocomplete-multiple, input[type='text'].lookup-autocomplete";
            var checkboxRadioSelectSelector = 'select, .select2, input[type="checkbox"], input[type="text"].autocomplete_dropdown';

            this.$form.on(
                "blur" + this.eventsNameSpace,
                textAndTextAreaSelector,
                $.proxy(function (event) {
                    var node = jQuery(event.target);
                    this.applyRulesOnNode(node);
                }, this)
            );
             
            // Change event for automcomplete fields.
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

            this.$form.on(
                "change" + this.eventsNameSpace,
                checkboxRadioSelectSelector,
                $.proxy(function (event, params) {
                    if (params) {
                        if (params === CHANGE_TYPE_PROGMATIC) return this.log("ignoring progmatic change");
                        if (params === SR_CHANGE_TYPE_PROGMATIC) return this.log("ignoring progmatic change (allow nested fields change)");
                    }
                    var node = jQuery(event.target);
                    this.applyRulesOnNode(node);
                }, this)
            );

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

        applyPopulateRemoveOnAjaxResponse: function (itemId, fieldName, responseData) {
            if (!this.fieldStates[itemId]) return responseData;
            if (!this.fieldStates[itemId][fieldName]) return responseData;

            var populatedChoices = this.fieldStates[itemId][fieldName]["populate"];
            var removedChoices = this.fieldStates[itemId][fieldName]["remove"];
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
