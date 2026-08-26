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
            'afterShow': function () {
                jQuery("select").select2({minimumResultsForSearch: 10});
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

    getFieldData: function (form, isItem, fields, catalog_field_type_map) {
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

        function setValues(item, value, parentid) {
            var obj = getFieldDataFormat(item);

            //Setting value, options and options meta
            if (catalog_field_type_map[item.type] === "custom_checkbox")
                obj.value = form.find("#" + item.id).is(":checked");
            else if (catalog_field_type_map[item.type] === "custom_date_time") {
                var date_val = form.find("#" + item.id).val(),
                    time_val = form.find("#" + item.id + "_time").val();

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
                    obj.options_meta.push(level2Value);
                    if (level2.fields.length !== 0) { // Nested level 3
                        var level3 = level2.fields[0];
                        var level3Value = getFieldDataFormat(level3);
                        level3Value.value = form.find("#" + level3.id).val();
                        obj.options_meta.push(level3Value);
                    }
                }
            } else if (catalog_field_type_map[item.type] === "custom_dropdown" && item.field_options.isSection === "true") {
                obj.options = "dynamic";
                obj.value = String.prototype.escapeHTML ? value.escapeHTML() : value.fs_escapeHTML();
                obj.options_meta = [];
                if (item.fields.length !== 0) { //Nested level 2
                    var depId = [];
                    jQuery(item.choices).each(function (index, choice) {
                        if(choice.value === obj.value){
                            depId = choice.dependent_ids.field;
                            obj.choiceId = choice.id;
                        }
                    });
                    jQuery(depId).each(function (index, depFieldId) {
                        jQuery(item.fields).each(function (index, itemField) {
                            if(form.find("#" + itemField.id).length && (depFieldId === itemField.id)){
                                obj.options_meta.push(setValues(itemField, form.find("#" + itemField.id + ":visible").val(), ""));
                            }
                        });
                    });
                }
            } else if (catalog_field_type_map[item.type] === "custom_lookup_bigint") {
                obj.value = value;
                obj.field_options = item.field_options;
                if(typeof (item.field_options["data_source"]) !== 'undefined')
                	obj.datasource = item.field_options["data_source"];
            } else if (catalog_field_type_map[item.type] === "custom_auto_complete") {
                var data = form.find("#" + item.id).select2('data');
                obj.text = data.text;
                obj.value = value;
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
                                var obj = {}, element_value = form.find("#" + subitem.id).val();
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
                arr.push(setValues(item, element_value));
            });
        }

        return arr;
    },

    // general form render with classname and custom item fields
    renderform: function (containerSelector, customFields, _custom_field_options, _catalog_field_type_map, requestedCustomFieldValue) {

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

        var initGenericFormBuilder = function (customFields, custom_field_options) {
            jQuery.each(customFields, function initCf(index, customField) {
                generic_form_builder.init_cf(customField, catalog_field_type_map, custom_field_options, requestedCustomFieldValue || "");
            });
        };

        initGenericFormBuilder(customFields, custom_field_options);
    }

};