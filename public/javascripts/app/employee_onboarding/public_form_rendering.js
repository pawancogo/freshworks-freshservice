/**
 *  OnboardingPublicFormUtils Helper Object
 *
 *  Helper used to render form fields and item fields for all actors
 */
var OnboardingPublicFormUtils = window.OnboardingPublicFormUtils || {

    // initiate datetime after ajax calls
    initInputTypes: function () {

        jQuery('.datepair.time').timepicker();
        var calendarOptions = {
            'dateFormat': getDateFormat("form_datepicker"),
            'yearRange': "1900:+10",
            'afterShow': function () {
                jQuery("#ui-datepicker-div select").select2();
            },
            'autoclose': true,
            'prevText': "",
            'nextText': ""
        };
        jQuery('.datepair.date').datepicker(calendarOptions);
        jQuery("select").select2({minimumResultsForSearch: 10});
        jQuery(document).on('change','.time_removed .date',function() {
            if (jQuery(this).siblings('.time').hasClass('required') && jQuery(this).hasClass('required') || jQuery(this).not('.required')) {
                jQuery(this).siblings(".time").val(current_user_time_format['set_midnight']);
            }
        });
        jQuery(".generic_custom_fields_form").on("change",".dropdown.custom-field select", function(){
            jQuery('.datepair.time').timepicker(); 
            jQuery('.datepair.date').datepicker(calendarOptions);
        });
    },

    getFieldData: function (form, isItem, fields, catalog_field_type_map, isKitFormSubmit) {
        var arr = [];

        //Basic Field Details
        function getFieldDataFormat(item) {
            var obj = {};
            obj.id = item.id;
            obj.name = item.name;
            obj.label = item.label;
            obj.type = item.type;
            return obj;
        }

        function getSelectedDynamicSectionContainer(itemId) {
            var $sectionContainer;
            form.find('.field_placeholder_'+itemId).each(function(index, section){
                if(jQuery(section).css("display") != "none") {
                    $sectionContainer = jQuery(section);
                    return false;
                }
            });
            return $sectionContainer;
        }

        function getFieldElm(itemId, parentId, isDynamicSectionField) {
            if(isDynamicSectionField) {
                return getSelectedDynamicSectionContainer(parentId).find(itemId);
            } else {
                if (parentId) {
                    return jQuery("#itemid" + parentId).find(itemId);
                }
                else {
                    return form.find(itemId);
                }
            }
        }

        function setValues(item, value, parentid, isKitFormSubmit, isDynamicSectionField) {
            var obj = getFieldDataFormat(item);

            //Setting value, options and options meta
            if (catalog_field_type_map[item.type] === "custom_checkbox")
                obj.value = getFieldElm("#" + item.id, parentid, isDynamicSectionField).is(":checked");
            else if (catalog_field_type_map[item.type] === "custom_date_time") {
                var date_val = getFieldElm("#" + item.id, parentid, isDynamicSectionField).val(),
                    time_val = getFieldElm("#" + item.id + "_time", parentid, isDynamicSectionField).val();

                if (item.field_options.date_only === "true") {
                    obj.options = "date_only";
                }
                if (time_val) {
                    obj.value_date = date_val;
                    obj.value_time = time_val;
                }
                else {
                    obj.value_date = date_val;
                }
            } else if (catalog_field_type_map[item.type] === "custom_dropdown" && item.field_options.dependent === "true") {
                obj.options = "dependent";
                obj.value = value;
                obj.options_meta = [];
                if (item.fields.length !== 0) { //Nested level 2
                    var level2 = item.fields[0];
                    var level2Value = getFieldDataFormat(level2);
                    level2Value.value = form.find("#" + level2.id).val();
                    level2Value.value = level2Value.value === undefined ? '' : level2Value.value;
                    obj.options_meta.push(level2Value);
                    if (level2.fields.length !== 0) { // Nested level 3
                        var level3 = level2.fields[0];
                        var level3Value = getFieldDataFormat(level3);
                        level3Value.value = form.find("#" + level3.id).val();
                        level3Value.value = level3Value.value === undefined ? '' : level3Value.value;
                        obj.options_meta.push(level3Value);
                    }
                }
            } else if (catalog_field_type_map[item.type] === "custom_dropdown" && item.field_options.isSection === "true") {
                obj.options = "dynamic";
                obj.value = String.prototype.escapeHTML ? value.escapeHTML() : value.fs_escapeHTML();
                obj.options_meta = [];
                if (item.fields.length !== 0) { //Nested level 2
                    var depId = [];
                    var $sectionContainer;
                    jQuery(item.choices).each(function (index, choice) {
                        var escapedChoiceValue = String.prototype.escapeHTML ? choice.value.escapeHTML() : choice.value.fs_escapeHTML();
                        if(escapedChoiceValue === obj.value){
                            depId = choice.dependent_ids.field;
                            obj.choiceId = choice.id;
                        }
                    });
                    jQuery(depId).each(function (index, depFieldId) {
                        jQuery(item.fields).each(function (index, itemField) {
                            if(form.find("#" + itemField.id).length && (depFieldId === itemField.id)){
                                $sectionContainer = getSelectedDynamicSectionContainer(item.id);
                                obj.options_meta.push(setValues(itemField, $sectionContainer.find("#" + itemField.id).val(), item.id, isKitFormSubmit, true));
                            }
                        });
                    });
                }
            } else if(['custom_lookup_bigint', 'custom_multi_lookup'].includes(catalog_field_type_map[item.type])) {
                if (catalog_field_type_map[item.type] === 'custom_multi_lookup') {
                    if (!value || value.length === 0) {
                        obj.value = null;
                    } else {
                        obj.value = Array.isArray(value) ? value : value.split(',');
                    }
                } else {
                    obj.value = value;
                }
                obj.field_options = item.field_options;
                if(typeof (item.field_options["data_source"]) !== 'undefined')
                    var data = getFieldElm("#" + item.id, parentid, isDynamicSectionField).select2('data') || {};
                    obj.datasource = item.field_options["data_source"];
                    if(Array.isArray(data) && data.length > 0) {
                        obj.text = data.map(function(option){ return option.text; }).join(",");
                    } else {
                        obj.text = ((Array.isArray(value) && value.length == 0) || !value) ? '' : data.text;
                    }
            } else if (catalog_field_type_map[item.type] === "custom_auto_complete") {
                var data = getFieldElm("#" + item.id, parentid, isDynamicSectionField).select2('data');
                obj.text = data.text;
                obj.value = value;
            }
            else if (catalog_field_type_map[item.type] === "custom_multi_select_dropdown") {
                var selectedOptionValue = [];
                obj.value = value || '';
                if(value) {
                    jQuery(item.choices).each(function (index, choice) {
                        if(obj.value.indexOf(choice.id) != -1){
                            selectedOptionValue.push(choice.value);
                        }
                    });
                }
                if(isKitFormSubmit) {
                    obj.value = selectedOptionValue;
                }
                obj.text = selectedOptionValue.join(',');
                
            }
            else if (catalog_field_type_map[item.type] === "custom_attachment") {
                // The file size needs to be removed from label
                var idx = obj.label.indexOf(' ' + I18n.t('js_translations.custom_fields.file_size_limit'));
                if (idx !== -1) {
                    obj.label = obj.label.substring(0, idx);
                }
                obj.field_options = {
                    formserv_accepted_file_types: item.field_options.formserv_accepted_file_types,
                    formserv_maximum_number_of_files: item.field_options.formserv_maximum_number_of_files
                };
                obj.value = [];
                jQuery('[name="' + item.name + '[]"]').each(function() {
                    obj.value.push(this.value);
                });
            }
            else {
                obj.value = value;
            }
            if (isItem) {
                obj.parentid = parentid
            }
            return obj;
        }

        if (isItem) {
            jQuery(fields).each(function (index, item) {
                if (typeof (item.fields) != 'undefined') {
                    if (jQuery("#itemid" + item.id).find(".custom-form-class").length > 0) {
                        jQuery.each(item.fields, function (subindex, subitem) {
                            if (jQuery("#itemid" + item.id).find(".custom-form-class").length > 0
                                && jQuery("#itemid" + item.id).find(".toggle").find("input").prop('checked')) {
                                var obj = {}, element_value = jQuery("#itemid" + item.id).find("#" + subitem.id).val();
                                arr.push(setValues(subitem, element_value, item.id));
                            }
                        })

                    }
                }
            });
        }
        else {
            jQuery(fields).each(function (index, item) {
                var obj = {}, element_value = form.find("#" + item.id).val();
                arr.push(setValues(item, element_value, '', isKitFormSubmit));
            });
        }

        return arr;
    },

    prefillServiceItemFields: function(itemId) {
        var itemData = jQuery('#itemid'+itemId).data();
        this.prefillFieldValues(itemId, itemData.prefillData, itemData.itemFields, false);
    },

    prefillFieldValues: function(itemId, prefillData, itemFields, canPrefillDynamicFields) {
        var self = this, prefillItem, $itemContainer, $targetField, $targetFieldParent, dynamicFields;
        jQuery.each(prefillData, function(i, field) {
            prefillItem = itemFields.find(function(itemField){ return itemField.name === field.name });
            //prefill dynamic fields only after parent dropdown field is prefilled
            if(!prefillItem.is_dynamic_field || (prefillItem.is_dynamic_field && canPrefillDynamicFields)) {
                $itemContainer = jQuery('#item-'+itemId+'-fields-wrapper');
                $targetField = $itemContainer.find('[data-field-name="'+itemId+'~'+field.name+'"]');
                $targetFieldParent = $targetField.closest('li.custom-form-class');

                if($targetField.length > 0) {
                    if($targetFieldParent.hasClass('text') || $targetFieldParent.hasClass('number') || $targetFieldParent.hasClass('decimal') || $targetFieldParent.hasClass('paragraph')) {
                        $targetField.val(field.value);
                    }
                    else if($targetFieldParent.hasClass('checkbox')) {
                        $targetField.prop('checked', field.value === 'selected');
                    } 
                    else if ($targetFieldParent.hasClass('dropdown')) {
                        if($targetField.hasClass('nested_field')) {
                            self.setDropdownValue($targetField, field.value);
                            if(field.nested_rules.length > 0) {
                                var $nestedSubField;
                                jQuery.each(field.nested_rules, function(i, nestedField) {
                                    $nestedSubField = $itemContainer.find('[name="'+nestedField.name+'"]');
                                    if($nestedSubField.length > 0) {
                                        self.setDropdownValue($nestedSubField, nestedField.value); 
                                    }
                                });
                            }
                        } else {
                            self.setDropdownValue($targetField, field.value);
                            if(prefillItem.dynamic_fields_mapping.length > 0) {
                                dynamicFields = prefillData.filter(function(dyField) { return prefillItem.dynamic_fields_mapping.indexOf(dyField.name) != -1 });
                                self.prefillFieldValues(itemId, dynamicFields, itemFields, true);
                            }
                        }
                    }
                    $targetFieldParent.addClass('prevent-autofill');
                }
            }
        });
    },

    setDropdownValue: function($targetField, fieldValue) {
        if($targetField.data('select2')) {
            $targetField.select2('val', fieldValue).trigger('change');
        } else {
            $targetField.val(fieldValue).trigger('change');
        }
    },

    addEventForDynamicField: function() {
        // prefill dynamic section fields whenever parent dropdown field value changes
        var self = this, $dropdownField, itemData, selectedItem;
        jQuery('.itemslist').on('change', 'li.dropdown select:not(.nested_field, [multiple])', function() {
            $dropdownField = jQuery(this);
            itemData = $dropdownField.closest('li.single-items').data();
            selectedItem = itemData && itemData.itemFields && itemData.itemFields.find(function(itemField){ return itemField.name === $dropdownField.attr('name') });
            if(selectedItem && selectedItem.dynamic_fields_mapping.length > 0) {
                dynamicFields = itemData.prefillData.filter(function(dyField) { return selectedItem.dynamic_fields_mapping.indexOf(dyField.name) != -1 });
                self.prefillFieldValues(itemData.itemId, dynamicFields, itemData.itemFields, true);
            }
        });
    },

    // general form render with classname and custom item fields
    renderform: function (containerSelector, customFields, _custom_field_options, _catalog_field_type_map, requestedCustomFieldValue, item, excludeObjIds) {

        var custom_field_options = {
            "parent_div_class": "custom-form-class",
            "main_element_type": "li",
            "label_class": "",
            "label_parent_class": "",
            "element_class": "",
            "element_parent_class": "",
            "container": containerSelector,
            "options_wrapper": false,
            "drag_drop_field": false,
            "dependent_hide": false,
            "enabled": true,
            "dropdown_blank": true,
            "send_autocomplete_call": true
        };
        custom_field_options = jQuery.extend(true, {}, custom_field_options, _custom_field_options);

        var catalog_field_type_map = _catalog_field_type_map;
        var item = item || {};

        var initGenericFormBuilder = function (customFields, custom_field_options) {
            jQuery.each(customFields, function initCf(index, customField) {
                var customFieldType = catalog_field_type_map[customField.type];
                //The service catalog item's form fields should be visible to requester only when the requester_can_edit is enabled 
                if(!('requester_can_edit' in customField.field_options) || customField.field_options.requester_can_edit == 'true' ){
                    if(customField.field_options.isSection && customField.field_options.isSection == 'true' && (custom_field_options["container"] == '#awaiting-item-' + item.id || custom_field_options["container"] == "#hr-form")) {
                        //prevent dynamic section content field rendering 
                        customField.fields = customField.fields.filter(function(field){ return catalog_field_type_map[field.type] != "custom_static_rich_text"});
                    }
                    if((customFieldType !== "custom_static_rich_text") || (customFieldType === "custom_static_rich_text"  && custom_field_options["container"] !== '#awaiting-item-' + item.id && custom_field_options["container"] !== "#hr-form")){
                        if(excludeObjIds && customField.name.startsWith('cf_select_action_that_needs_to_be_taken_for_this') ) {
                            custom_field_options.excludeObjIds = excludeObjIds;
                        } else if(custom_field_options.excludeObjIds) {
                            delete custom_field_options.excludeObjIds;
                        }
                        if (customFieldType === 'custom_attachment') {
                            customField['initAttachmentsInput'] = true;
                        }
                        //User lookup field value email part is being escaped due to the format "Andrea <andrea@freshservice.com>". Therefore, we are escaping it and showing it in UI.
                        if (requestedCustomFieldValue && customFieldType === 'custom_lookup_bigint' && typeof requestedCustomFieldValue[customField.id] === "string") {
                            var id = customField.id;
                            requestedCustomFieldValue[id] = escapeHtml(requestedCustomFieldValue[id]);
                        }
                        generic_form_builder.init_cf(customField, catalog_field_type_map, custom_field_options, requestedCustomFieldValue || "");
                    }
                }    
            });

        };

        initGenericFormBuilder(customFields, custom_field_options);
        if(custom_field_options.enabled == false) {
            // Adding settimeout here for the custom fields dom to get loaded
            // and then hide the empty boxes coming due to the empty multiselect field
            // choice, when the custom fields are in disabled state.
            setTimeout(function() {
                jQuery("#hrDataForm .select2-input").hide();
            }, 500);
        }
    },

    addDisabledAttributeForMS: function(containerSelector){
        // added disabled attribute for first empty option for multiselect dropdown field, 
        // to prevent empty option getting selected when we add and remove any option from it.
        var firstOptions = jQuery(containerSelector).find('select[multiple="true"]').find('option:eq(0)'), fieldOption;
        jQuery.each(firstOptions, function(i, option) {
            fieldOption = jQuery(option);
            fieldOption.attr('disabled', !fieldOption.attr('value'));
        });
    },

    /*
    * This Method will be used to make the item fields name unique between items.
    * Case:
    * If we have 2 items in the form and if a field name is same in both the items,
    * Mandatory field validation will not work in the 2nd item which has the same field name in the 1st item.
    * Using this method we make the fields name unique in each item by adding item id in the field name.
    * 
    * @param addItemId : Boolean to add or Remove item id in the field name.
    */
    makeItemFieldsNameUniq: function (addItemId = true) {
        var $srListContainer = jQuery('ul#eob-sr-item-list');
        // Query required and user selected items
        var $items = $srListContainer.find('> li.custom-fields[data-required="true"], > li.custom-fields.selected');
        $items.each(function (index, item) {
            var $item = jQuery(item);
            var itemId = $item.data('item-id');
            var fields = $item.find('.control-element').find('input, select, textarea');
            jQuery.each(fields, function (index, field) {
                if(field.name) {
                    if(addItemId) {
                        field.name = itemId + '~' + field.name;
                    } else {
                        field.name = field.name.replace(itemId + '~', '');
                    }
                }
            });
        });
    }

};