// General HTML Structure Returned : 
// <main_element_type class= 'parent_div_class'>
// 	<div class="label_parent_class">
// 		<label class="label_class">
// 			Label
// 		</label>
// 	</div>
// 	<div class="element_parent_class">
// 		<div class="element_class">
//			Element
// 		</div >
// 	</div>
// </main_element_type>

var PortalFormBuilder = {
	prePopulatedUserInfo: USER_INFO ? Object.assign({}, USER_INFO, USER_INFO.custom_fields) : {},
	initialize_fields: function (field, options, val) {
		this.custom_field_options = options;
		this.parent_div_class = field.type + (options.parent_div_class || "");
		this.label_class = options.label_class || "";
		this.label_parent_class = options.label_parent_class || "control-label";
		this.element_class = options.element_class || "";
		this.element_parent_class = options.element_parent_class || "control-element";
		this.child_dropdown_class = options.child_dropdown_class || "child_dropdown";
		this.container = jQuery(options.container) || jQuery("body");
		this.options_wrapper = options.options_wrapper || false; 			// Related to Service Catalog
		this.disabled = options.enabled || false;
		this.ignore_required = options.ignore_required || false; 			// Should Required Check be skipped or not
		this.required = this.ignore_required ? false : field.required;
		this.show_required_star = field.required;
		this.placeholder = field.placeholder ? this.unescapeHtml(field.placeholder) : "";
		this.selected_choice = options.selected_choice || false;			// For populating Nested Fields
		this.parent_field = options.parent_field || ""; 				// For populating Nested Fields
		this.return_element = options.return_element || false; 			// Return the element
		this.level = options.level || 1;
		this.main_element_type = options.main_element_type || "div";
		this.dropdown_blank = options.dropdown_blank || false;
    	this.name = (field.custom_name != undefined)? field.custom_name : field.name;
    	this.show_only_options = field.show_only_options || false;
		this.catalog_id = options.catalog_id || false; 					// Related to Service Catalog
		this.value_mapping = val;
    	this.is_value_mapping = options.is_value_mapping || false;
    	this.field_value = this.is_value_mapping ? (this.value_mapping[field.id] || this.value_mapping[this.name] || '') : val;
    	this.default 	= field.default;
		this.custom = field.custom;									// Is custom field or default field // -
		this.date_only = options.date_only || false;
		this.editable = options.read_only_form ? false : ((field.editable === undefined) ? true : field.editable);	// default value of read_only_form is false
		this.srEditPage = options.srEditPage || false;
		this.lookupFieldRequest = {};
		this.applyCharacterLimitForUrl = options.applyCharacterLimitForUrl;
		this.formulaFieldContext = options.formulaFieldContext || {};

		if (this.catalog_id && !field.srTicketField) {
			this.lookupId = this.srEditPage
								? 'requested_item_'+ this.catalog_id +'_custom_fields_' + this.name
								: 'requested_item_values_' + this.catalog_id + '_requested_item_value_attributes_' + this.name;

			this.name = this.srEditPage 
							? 'requested_item[custom_fields]['+this.name+']'
							: 'requested_item_values[' + this.catalog_id + '][requested_item_value_attributes][' + this.name + ']';
		}
		this.element_id = field.id || field.name || "";
		field.displayId = this.catalog_id ? (this.catalog_id + '_' + field.id) : field.id;
		if (this.required) {
			this.element_class += " required ";
		}
	},
	isFormulaField: function (feed_json) {
		return !!(feed_json.field_options && feed_json.field_options.formula === "true");
	},
	resolvePlaceholders: function (template, data, options) {
		const compileOptions = options || {};
		const compiledTemplate = Handlebars.compile(template, compileOptions);
		return compiledTemplate(data);
	},
	triggerFormulaEvent: function (element, feed_json) {
		if (feed_json.field_options && feed_json.field_options.prepopulation_value && this.formulaFieldContext.formulaBulkEvaluator) {
			const formulas = this.formulaFieldContext.formulaBulkEvaluator.getFormulasForOperand(feed_json.name);
			// we trigger the formula operand updated event only if there are formulas dependent on this operand
			if (formulas && formulas.length) {
				element.trigger('formulaOperandUpdated');
			}
		}
	},
	triggerFormulaFieldsInSection: function (fields, catalogId) {
		if(this.formulaFieldContext.formulaBulkEvaluator) {
			var self = this;
			jQuery.each(fields, function (_, field) {
					var fieldElm = jQuery('[data-field-name$="' + catalogId + '~' + String(field.name) + '"]');
					if(fieldElm.length) {
						fieldElm.val('');
						fieldElm.trigger('formulaOperandUpdated');
					}
				if(field.fields && field.fields.length) {
					self.triggerFormulaFieldsInSection(field.fields, catalogId);
				}
			});
		}
	},
	applyFormulaFieldWrapper: function (feed_json, parent_div) {
		var $parent = jQuery(parent_div);
		var $outputControl;

		// a11y-datepicker reconstructs/replaces the original date input node; bind to the current DOM input.
		if (feed_json.type === 'custom_date' || feed_json.type === 'custom_date_time') {
			$outputControl = $parent.find('input.date.hasDatePicker').first();
		} else {
			$outputControl = $parent
				.find('input[name], textarea[name], select[name]')
				.not('input[type="hidden"]')
				.first();
		}

		$outputControl.formulaFieldWrapper({
			fieldConfig: feed_json,
			container: this.srEditPage ? $('.requested-item-edit-form') : parent_div.closest('.fields'),
			parent: parent_div,
			formulaContext: this.formulaFieldContext
		});
	},
	init_cf: function (feed_json, options, val) {
		if (options.is_prepopulate_field && feed_json.field_options.prepopulation_value) {
			val = {};
			val[feed_json.name] = this.resolvePlaceholders(feed_json.field_options.prepopulation_value, { requester: this.prePopulatedUserInfo }, { noEscape: true });
		}

		this.initialize_fields(feed_json, options, val);
		var construct_input_options = {
			"custom_text": { class_name: "field text", input_type: "text" },
			"custom_email": { class_name: "field text", input_type: "email" },
			"custom_paragraph": { class_name: "field paragraph", input_type: "textarea" },
			"custom_big_number": { class_name: "field number", input_type: "text" },
			"custom_decimal": { class_name: "field decimal", input_type: "text" },
			"custom_checkbox": { class_name: "field checkbox", input_type: "checkbox" },
			"custom_number": { class_name: "field number", input_type: "text" },
			"custom_url": { class_name: "field url", input_type: "url" },
			"custom_url_set": { class_name: "field url_set", input_type: "url" },
			"custom_phone_number": { class_name: "field number", input_type: "text" },
			"custom_static_rich_text": { class_name: "static_rich_text", input_type : "static_rich_text" },
			"default_description" : { class_name : "field paragraph", input_type : "textarea" },
			"custom_rich_text" : { class_name : "field rich_text", input_type : "rich_text" },
			"custom_attachment": { class_name: "attachment", input_type: "file" },
    };
    var fieldType;
    if(options.custom_text_wrapper != undefined) {	
			fieldType = options.custom_text_wrapper+'_'+feed_json.type;	
		} else {	
			fieldType = feed_json.type;	
		}
		switch (fieldType) {
			case "custom_dropdown":
			case "custom_dropdown_blank":
			case "custom_multi_select_dropdown":
				this.construct_dropdown_field(feed_json);
				break;
			case "custom_lookup_bigint":
			case "custom_multi_lookup":
				this.construct_dropdown_field(feed_json, options);
				break;
			case "custom_auto_complete":
				this.construct_dropdown_field(feed_json);
				break;
			case "custom_date_time":
			case "custom_date":
				this.construct_date_time_field(feed_json, this.field_value);
				break;
			case "custom_static_rich_text":
			    this.constructContentField(construct_input_options[fieldType], feed_json)
			    break;
			case 'default_description':
				this.construct_input_field(feed_json, construct_input_options[fieldType]);
				invokeFroala('[name="' + this.name + '"]',  FROALA_OPTIONS);
				break;
		case 'custom_rich_text':
				this.construct_input_field(feed_json, construct_input_options[fieldType]);
				var buttonsVisible = options.buttons_visible;
				invokeFroala('[name="' + this.name + '"]',  constructCustomFieldEditorFroalaOptions(buttonsVisible, this.editable));
				break;
		case "custom_attachment":
				this.construct_attachment_field(feed_json, construct_input_options[fieldType]);
				break;
			default: // custom_text, custom_email, custom_paragraph, custom_big_number, custom_decimal, custom_checkbox
				this.construct_input_field(feed_json, construct_input_options[fieldType]);
				break;
		}

		if(this.isFormulaField(feed_json)) {
			this.applyFormulaFieldWrapper(feed_json, parent_div);
		}

		if (this.return_element)
			return parent_div;
	},
	set_parent_div: function (feed_json) {
		parent_div = jQuery("<" + this.main_element_type + " />");
		parent_div.addClass(this.parent_div_class).addClass((this.custom || !this.default) ? 'custom-field' : 'default-field');
		parent_div.attr('data-field-section', this.catalog_id+'~'+feed_json.name);
		parent_div.data('type', feed_json.type);
	},
	construct_label: function (feed_json) {
		label_ele = jQuery("<label />").addClass(this.label_class).text(this.unescapeHtml(feed_json.label));
    label_ele.attr("for", feed_json.displayId || this.element_id);
    if(feed_json.field_options && feed_json.field_options.isSection !== "true" && feed_json.field_options.dependent === "true" && this.level === 1) {
      label_ele.attr('id', 'label_' + (feed_json.displayId || this.element_id));
    }
		if (this.show_required_star) {
			label_ele.append("<sup class='required_star'>*</sup>");
		}
		label_parent = jQuery("<div />").addClass(this.label_parent_class);
		label_ele.attr('data-field-label', this.catalog_id+'~'+feed_json.name);
	},
	set_element_id: function (feed_json, element) {
		if (this.element_id) {
			element.attr("id", feed_json.displayId || this.element_id);
		}
		element.attr('data-field-name', this.catalog_id+'~'+feed_json.name);
	},
    constructContentField: function(construct_options, feed_json) {
       this.parent_div_class += " ";
       if(this.catalog_id) {
        this.parent_div_class += construct_options.class_name;
       }
       this.set_parent_div(feed_json);
       var element_parent = document.createElement('div');
       element_parent.setAttribute('role', 'article');
       element_parent.className = this.element_parent_class;
       element_parent.innerHTML = unescapeHtml(feed_json.label).replace(/&#61;/g, '=').replace(/&#34;/g, '"');
       parent_div.append(element_parent);
       parent_div.appendTo(this.container);
    },
    construct_input_field: function (feed_json, construct_options) {
		class_name = construct_options.class_name;
		input_type = construct_options.input_type;
    this.parent_div_class += " ";
    if(this.catalog_id) {
      this.parent_div_class += class_name;
    }
		this.set_parent_div(feed_json);

		this.construct_label(feed_json);

    var element = null;
		switch (input_type) {
			case "rich_text":
				element = jQuery("<textarea autocomplete='off' class='rich_text rich_text_maxlength'/>");
				if (this.required) {
					element.addClass("required_froala");
				}
				break;
			case "textarea":
				element = jQuery("<textarea autocomplete='off' class='paragraph'/>");
				rows = feed_json.field_options ? (feed_json.field_options.rows || 5) : 5;
				element.attr("rows", rows);
				break;
			case "checkbox": element = jQuery("<input type='checkbox' class='checkbox field'/>"); break;
			case "url": 
				element = jQuery("<input type='url' class='url field' autocomplete='off'/>");
				if (this.applyCharacterLimitForUrl) {
					element.addClass('url_char_limit');
				}
				break;
			case "email": element = jQuery("<input type='email' class='field' autocomplete='email'/>"); break;
			case "number": element = jQuery("<input type='number' class='number field' autocomplete='off'/>"); break;
			default:
				element = jQuery("<input type='text' autocomplete='off'/>").addClass(class_name);
		}
		element.data('fieldOptions', JSON.stringify(feed_json));
		element.addClass(this.element_class);
		if(this.required) {
			element.attr("aria-required", true);
		}
		if (input_type !== "checkbox") {
			element.val(this.field_value);
			element.attr("placeholder", this.placeholder);
		}
		else {
			element.prop("checked", !!this.field_value);
		}

		element.attr("name", this.name);
		this.set_element_id(feed_json, element);

		if (!this.editable || feed_json.disabled) {
			element.attr("disabled", true);
		}
		element_parent = jQuery("<div />").addClass(this.element_parent_class);
		element_parent.append(element);
		label_parent.append(label_ele);

		if (input_type !== "checkbox") {
			parent_div.append(label_parent);
			parent_div.append(element_parent);
		}
		else {
			parent_div.append(element_parent);
			parent_div.append(label_parent);
		}
		parent_div.appendTo(this.container);
		this.triggerFormulaEvent(element, feed_json);
	},
	construct_date_time_field: function (feed_json, date_time_val) {
		this.parent_div_class += " date ";
		this.set_parent_div(feed_json);
		this.construct_label(feed_json);
		var date_time_box = jQuery("<div class='date-time-box date-time-picker' />").addClass(this.element_parent_class);
		this.placeholder = getDateFormat("datetime_placeholder").toUpperCase();
		var element = jQuery("<input type='text' class='hasDatePicker date' size='30' placeholder='" + this.placeholder + "' />");
		var time_element;
		if(this.catalog_id) {
			this.srEditPage
				? this.name = 'requested_item[custom_fields][' + feed_json.name + '_date]'
				: this.name = "requested_item_values[" + this.catalog_id + "][requested_item_value_attributes][" + feed_json.name + "_date]";
		}
		element.attr("name", this.name);
		this.set_element_id(feed_json, element);
		if (feed_json.field_options && feed_json.field_options.date_only !== "true") {
			time_element = jQuery("<input type='hidden' class='datetimepair time timepicker' size='30' placeholder='HH:MM' style='display:none'/>");
			if (this.element_id) {
				time_element.attr("id", (feed_json.displayId || this.element_id) + "_time");
			}
			date_time_box.addClass('datetimepair');
			element.addClass('datetimepair');
		}
		else {
			time_element = jQuery("<input type='hidden' class='support-time' size='30' placeholder='HH:MM' style='display:none'/>");
		}
		if(this.catalog_id) {
			this.srEditPage
				? this.name = 'requested_item[custom_fields][' + feed_json.name + '_time]'
				: this.name = "requested_item_values[" + this.catalog_id + "][requested_item_value_attributes][" + feed_json.name + "_time]";
		}
		time_element.attr("name", this.name);
		if (this.required) {
			element.addClass("required");
			element.attr("required", true);
			element.attr("aria-required", true);
		}

		if (this.disabled || !this.editable) {
			element.attr("disabled", true);
			element.attr("aria-disabled", true);
			time_element.attr("disabled", true);
			time_element.attr("aria-disabled", true);
		}
		if (date_time_val) {
			element.val(DateUtils.setDatePicker(new Date(date_time_val)));
			if(feed_json.field_options && feed_json.field_options.date_only !== "true") {
				time_element.val(DateUtils.setTimePicker(new Date(date_time_val)));
			}
		}

		if(this.date_only) {
			time_element.attr("disabled", true);
			time_element.attr("aria-disabled", true);	
		}
		
		element.attr('data-field-name', this.catalog_id+'~'+feed_json.name);
		time_element.attr('data-field-name', this.catalog_id+'~'+feed_json.name);
		element.appendTo(date_time_box);
		date_time_box.append(time_element);
		label_parent.append(label_ele);
		parent_div.append(label_parent);
		parent_div.append(date_time_box);
		parent_div.appendTo(this.container);
		DatePicker(date_time_box[0]);
		if (this.catalog_id) {
			portalUtils.bindFormulaOperandUpdatedHandler(feed_json.type, {
				dateTimeBox: date_time_box,
				timeElement: time_element
			});
		} 
	},

	isNonSharedCatalogLocationField: function(fieldOptions, options) { 
		return fieldOptions && fieldOptions.data_source === '1' && !options.is_shared_catalog; 
	},

	construct_auto_complete: function (feed_json, options) {
		var maskElement, clearButton, idValues = [], valueList = [];
		this.parent_div_class += " autocomplete_dropdown";
		var lookupAutoSearchUrl = '/lookup_choices';
		var moduleId = options && options.module;
		var actorId = options && options.actorId; //for eob portal
		this.set_parent_div(feed_json);
		this.construct_label(feed_json);
		element = jQuery("<div></div>");
		clearButton = jQuery("<button type='button' class='lookup-field-clear hide'>" + I18n.t("portal.common.clear") + "</button>");
		this.set_element_id(feed_json, element);
		element.data('dataSource', feed_json.field_options.data_source);
		element.attr('disabled', feed_json.disabled || !this.editable);
		maskElement = jQuery('<input class="autocomplete-mask-element" type="hidden"/>');
		maskElement.attr('disabled', feed_json.disabled || !this.editable);
		element.append(maskElement);
		element_parent = jQuery("<div />").addClass(this.element_parent_class);
		element_parent.append(element);
		var creationContext = this;

		if (options && options.isIframe){
			lookupAutoSearchUrl = "/fd_integration/lookup_choices?" + options.iframe_query;
		} else if (PORTAL.is_guest_user) {
			lookupAutoSearchUrl = API_URLS.guest_portal.lookup_choices;
		}
		
		if(feed_json.type === "custom_multi_lookup" && !this.isNonSharedCatalogLocationField(feed_json.field_options, options)){
			element.append('<div id="multi-lookup-dropdown_'+feed_json.name+'"></div>');
		}
		else
		element_parent.append(clearButton);
		
		label_parent.append(label_ele);
		parent_div.append(label_parent);
		parent_div.append(element_parent);
		parent_div.appendTo(this.container);

		function fieldsValuesForCondition(feed_json) {
			var lookupFieldCondition = feed_json.field_options.conditions;
			if (typeof lookupFieldCondition === 'string') {
				lookupFieldCondition = JSON.parse(lookupFieldCondition);
			}

			var fields = [],
				fieldValueHash = {},
				level;

			if (
				lookupFieldCondition !== undefined &&
				lookupFieldCondition.requester &&
				lookupFieldCondition.agent
			) {
				fields = lookupFieldCondition.agent.filter(
					function(x) {
						return x.parent_value === "item_fields";
					}
				);

				fields.concat(
					lookupFieldCondition.requester.filter(
						function(x) {
							return x.parent_value === "item_fields";
						}
					)
				);

				fields.each(
					function(field) {
						fieldValueHash[field.value] =
							jQuery("[data-field-name ='" + feed_json.catalog_id + "~" + field.value + "'] input").val() ||
							jQuery("[data-field-name ='" + feed_json.catalog_id + "~" + field.value + "']").val();

						if (moduleId === 'employee_onboarding') {
							fieldValueHash[field.value] = jQuery("[name ='" + field.value + "']").val();
						}

						if (field.nested_rules !== undefined) {
							parent_field = jQuery("[data-field-name ='" + feed_json.catalog_id + "~" + field.value + "']").parent();
							level = 1;

							field.nested_rules.each(
								function(nf) {
									level = level + 1;
									fieldValueHash[nf.name] = parent_field.find('.level_' + level + ' select').val();

									if (moduleId === 'employee_onboarding') {
										fieldValueHash[nf.name] = jQuery("[name ='" + field.value + "']").val();
									}
								}
							)
						}
				  }
				);
			}

			return fieldValueHash;
		}

		function getRequestObj(term, feed_json) {
			var catalog_id = jQuery('.power-select-trigger.focussed').closest('[data-field-name]').attr('data-field-name').split('~')[0];
			var effectiveFeedJson = jQuery.extend(true, feed_json, {catalog_id: catalog_id || creationContext.catalog_id});
			//if not a lookup source send the link from default link
			if (!(effectiveFeedJson.type === 'custom_lookup_bigint' || effectiveFeedJson.type === "custom_multi_lookup")) {
				return {
					q: term, // search term
				};
			} else {
				if(D42Util.INVENTORY_DATA_SOURCES.includes(effectiveFeedJson.field_options.data_source)) {
					var conditions = JSON.parse(effectiveFeedJson.field_options.conditions).requester;
					var d42Query = D42Util.buildD42Query(term, effectiveFeedJson.field_options.data_source, conditions);
					return {
						advanced: d42Query
					}
				}
				return {
					q: term,
					field_name: effectiveFeedJson.name,
					item_id: actorId || effectiveFeedJson.form_id,
					module: moduleId || 'service_catalog',
					field_hash: fieldsValuesForCondition(effectiveFeedJson) || {}
				}
			}
    }
		var minInput = 2;
		if (feed_json.field_options.bo_id !== undefined) {
			minInput = 0;
		}

		//if not a lookup source send the link from default link
		var url = feed_json.type === 'custom_lookup_bigint' ? lookupAutoSearchUrl : feed_json.link;

		if(FEATURES.itam_powered_from_device42 && D42Util.INVENTORY_DATA_SOURCES.includes(feed_json.field_options.data_source)) {
			url = feed_json.field_options.link;
		}
		var autoCompleteOptions = {
			placeholder: feed_json.placeholder || (feed_json.type === 'custom_lookup_bigint' && this.isNonSharedCatalogLocationField(feed_json.field_options, options)) ? "..." : I18n.t("portal.catalog_item.search_placeholder", {min_char: 2}) ,
      minCharToSearch: minInput,
			ajax: {
				url,
				method: 'GET',
				data: function (term) {
					return getRequestObj(term, feed_json)
				},
				beforeSend: function(xhr){
					if(creationContext.lookupFieldRequest[feed_json.name]){
						creationContext.lookupFieldRequest[feed_json.name].abort();
						creationContext.lookupFieldRequest[feed_json.name] = false;
					}
					creationContext.lookupFieldRequest[feed_json.name] = xhr;
				}
			},
			addFreeText: false
    };

		if(feed_json.type === 'custom_lookup_bigint'){
			autoCompleteOptions.escapeMarkup = true;
			autoCompleteOptions.customLookup = feed_json.field_options.data_source.includes('bo_');
			if(feed_json.field_options && feed_json.field_options.bo_id){
				autoCompleteOptions.preFetchOptions = true;
			}
		}

		var _self = this;
		autoCompleteOptions.templateData = function (data) {
			var filteredData = data.results;
			var brExecutor = BRExecutorRegistry.getExecutor({ itemId: _self.catalog_id });
			if(brExecutor) {
				filteredData = brExecutor.applyPopulateRemoveOnAjaxResponse(brExecutor.displayIds[feed_json.form_id], feed_json.name, data.results);
			}

			// Your check here - with safety check for field_options
			var isD42Inventory = feed_json.field_options && D42Util.INVENTORY_DATA_SOURCES.includes(feed_json.field_options.data_source);
			var labelKey = isD42Inventory ? 'text' : 'value';

			//Response from server should be in the format: {results : [{id: "1", text: "test"},{id: "2", text: "test21"}]}
			return filteredData.map(function (result) {
        var asset_lookup_text = "<div>"+(result[labelKey])+" <div class='asset-look-up-value'><label>"+I18n.t("portal.catalog.asset_tag")+" :</label> <span>"+(result.asset_tag  || '-')+"</span> <label> "+ I18n.t("portal.catalog.serial_number")+ " :</label> <span>"+(result.serial_number || '-')+"</span></div></div>";
        result['text'] = (feed_json.type === 'custom_lookup_bigint' && (result['serial_number'] || result['asset_tag'] || isD42Inventory)) ?  asset_lookup_text : self.escapeHtml(result['value']);
				result['val'] = result[labelKey];
				result['displayText'] = result.value;
				delete result['value'];
				return result;
			});
		}

		// For lookup fields we will be storing the ids seperately in hidden input field.
		jQuery(element).on('change update', function () {
			var el = jQuery(this);
			var is_multi_lookup = el.closest('.custom_multi_lookup').length;
			var capturedValue = el.powerselect('value') && el.powerselect('value').id;
			if(is_multi_lookup){ // for remote multi lookup
				capturedValue = el.powerselect('value')
			}
			el.find('input.autocomplete-mask-element').val(capturedValue);

			var inputValueSelector = is_multi_lookup ? 'input.autocomplete-mask-element' : 'input[type="text"]:not(.autocomplete-mask-element)';
			el.find(inputValueSelector).valid();
			
			if(el.attr('disabled') && el.find('input.autocomplete-mask-element').attr('disabled')) return;

			// When user did not select any value, previous value is restored in the powerselect component on closing 
			// To validate this again, we are adding the same validation on closing the component as well
			var inputElement = el.find(inputValueSelector);
			var inputName = inputElement.attr('name');
			if (!this.getAttribute('data-validate-on')) {
				this.setAttribute('data-validate', true);
				this.setAttribute('data-validate-on', '[name="' + inputName + '"]');
			}

			capturedValue && clearButton.removeClass('hide');

			// Chip remove in multiselect lookup triggers `update` from PowerSelect. Hence trigger formulaOperandUpdated event.
			if (event && event.type === 'update' && creationContext.catalog_id) {
				el.trigger('formulaOperandUpdated');
			}
		});

		clearButton.on('click', function(event) {
			event.preventDefault();
			var parentEl = $(this).parent();
			jQuery(parentEl.find('[data-power-select-id]')).powerselect('clear');
			parentEl.find('.search-select, .autocomplete-mask-element').val('');
			parentEl.find('input[type="text"]:not(.autocomplete-mask-element)').valid();
			clearButton.addClass('hide');
		});

		// Name must exist before setSearchFieldValue / setMultiSelectSearchValue so the first
		// update can set data-validate-on on the wrapper (see change update handler above).
		function setNameAttr() {
			element.find('.search-select').attr({
				'name': 'lookup-field-' + creationContext.lookupId + '-' + element.attr('data-power-select-id')
			});
		}

		maskElement.attr("name", this.name);

		if(feed_json.type === "custom_multi_lookup" && !this.isNonSharedCatalogLocationField(feed_json.field_options, options)){
			var minInput = 2;
			if (feed_json.field_options.bo_id !== undefined) {
				minInput = 0;
			}
			
			var remoteMultiLookupOptions = {
				el: document.getElementById("multi-lookup-dropdown_"+feed_json.name),
				multiselect: true,
				addFreeText: false,
				getOptIDs: true,
				placeholder: I18n.t("portal.catalog_item.search_placeholder", {min_char: 2}),
				minCharToSearch: minInput,
				customLookup: feed_json.field_options.data_source.includes('bo_'),
				ajax: {
					url: lookupAutoSearchUrl,
					method: 'GET',
					data: function (term) {
						return getRequestObj(term, feed_json);
					},
					beforeSend: function (xhr) {
						if (creationContext.lookupFieldRequest[feed_json.name]) {
							creationContext.lookupFieldRequest[feed_json.name].abort();
							creationContext.lookupFieldRequest[feed_json.name] = false;
						}
						creationContext.lookupFieldRequest[feed_json.name] = xhr;
					}
				},
				templateData: function(data){
					var filteredData = data.results;
					var brExecutor = BRExecutorRegistry.getExecutor({ itemId: _self.catalog_id });
					if(brExecutor) {
						filteredData = brExecutor.applyPopulateRemoveOnAjaxResponse(brExecutor.displayIds[feed_json.form_id], feed_json.name, data.results);
					}
					return filteredData.map(function (result) {
						var asset_lookup_text = "<div>"+result.value+" <div class='asset-look-up-value'><label>"+I18n.t("portal.catalog.asset_tag")+" :</label> <span>"+(result.asset_tag  || '-')+"</span> <label> "+ I18n.t("portal.catalog.serial_number")+ " :</label> <span>"+(result.serial_number || '-')+"</span></div></div>";
						result['text'] = (feed_json.type === 'custom_multi_lookup' && (result['serial_number'] || result['asset_tag'])) ?  asset_lookup_text : self.escapeHtml(result['value']);
						result['val'] = result['value'];
						result['displayText'] = result.value;
						delete result['value'];
						return result;
					});
				}
            };
			if(feed_json.type === 'custom_multi_lookup'){
				remoteMultiLookupOptions.escapeMarkup = true;
				if(feed_json.field_options && feed_json.field_options.bo_id){
					remoteMultiLookupOptions.preFetchOptions = true;
				}
			}
			if (this.field_value instanceof Array) {
				this.field_value.forEach(function (value){
					if(typeof value === 'object') {
						idValues.push(value.id);
						valueList.push(value.name);
					}
				})
			}

		    jQuery(element).powerselect(remoteMultiLookupOptions);
			setNameAttr();
			if(idValues.length && valueList.length) {
				jQuery(element).powerselect('setMultiSelectSearchValue', idValues, valueList);
			}
		    maskElement.attr('type', 'text').addClass('hide');
		}
		else{
			jQuery(element).powerselect(autoCompleteOptions);
			setNameAttr();
			if(typeof this.field_value === 'object') {
				jQuery(element).powerselect('setSearchFieldValue', {
					id: this.field_value.id,
					text: this.field_value.name,
					val: this.field_value.name
				});
			}
		}
		element.find('input[type="text"]').attr("id", this.lookupId).addClass(this.element_class + ' autocomplete_field');
		element.find('.search-select').attr({
			'disabled': feed_json.disabled || !this.editable
		});
	},

	construct_dropdown_field: function (feed_json, options) {
		var SR_CHANGE_TYPE_PROGMATIC = "SR_CHANGE_TYPE_PROGMATIC";
		var is_multiselect_field = (feed_json.type === "custom_multi_select_dropdown" || feed_json.type === "custom_multi_lookup");
		this.parent_div_class += " dropdown ";
		var self = this, optionElement, valueList = [];
		var lookupLocations = options && options.location_lf_options;
		feed_json.value = this.field_value;

		this.set_parent_div(feed_json);
		this.construct_label(feed_json);
		var element = jQuery("<select class='power-select field'/>").addClass(this.element_class);
		
		if(is_multiselect_field){
			element.attr("multiple", "multiple");
		}

		element.attr("name", this.name);
		element.attr("data-validate", true);
    this.set_element_id(feed_json, element);
    if(this.required) {	
			element.attr('required', true);	
			element.attr('aria-required', true);	
		}
		element.data('fieldOptions', JSON.stringify(feed_json));
		var choices = feed_json.choices || [];
		if ((feed_json.type === "custom_lookup_bigint" || feed_json.type === "custom_multi_lookup") && !lookupLocations) {
			element.append("<option >" + I18n.t("js_translations.lookup_fields.select_txt") + " " + feed_json.label + "</option>")
		}

		if (typeof (lookupLocations) !== 'undefined' && typeof (feed_json.field_options.data_source) !== 'undefined' && !this.isNonSharedCatalogLocationField(feed_json.field_options, options)) {
			this.construct_auto_complete(feed_json, options);
			if (this.catalog_id) {
				portalUtils.bindFormulaOperandUpdatedHandler(feed_json.type, { element: parent_div });
			}
			return false;
		}

		if (feed_json.field_options && feed_json.field_options.isSection !== "true" && feed_json.field_options.dependent === "true") {
			parent_div.addClass('nested_field');
			element.addClass('nested_field');
			if (this.selected_choice) {
				choices = [];
				var choice_ids = this.selected_choice.dependent_ids.choice;
				jQuery.each(feed_json.choices, function (index, choice) {
					if (jQuery.inArray(choice.id, choice_ids) !== -1) {
						choices.push(choice);
					}
				});
      }
      if(this.level === 1) {
        parent_div.attr('role', 'group').attr('aria-labelledby', 'label_' + (feed_json.displayId || this.element_id));
      }
			if (!choices.length && this.level > 1) {
				jQuery(this.parent_field).siblings(".dropdown").remove();
				return //Do not show 3rd nested field (or above in future) when there are no options to show
			}
		}

		if (this.dropdown_blank && !this.show_only_options && !is_multiselect_field) {
			element.append("<option value=''> ... </option>");
		}

		if (lookupLocations && feed_json.field_options && feed_json.field_options.data_source === "1") {
			var NestedLevelOptions = ""
			function fetchLevel(lookupLocations) {
				lookupLocations.forEach(function (location, k) {
					NestedLevelOptions += "<option value=" + location.metadata.id + " class='level" + location.metadata.level + "'>" + location.metadata.name + "</option>";
					if (typeof (location.children) !== 'undefined') {
						fetchLevel(location.children)
					}
				})
			}
			fetchLevel(lookupLocations);
			element.append(NestedLevelOptions);
			if(feed_json.value && (feed_json.type === "custom_lookup_bigint" || feed_json.type === "custom_multi_lookup")) {
				if (!(feed_json.value instanceof Array)){
					feed_json.value = [feed_json.value];
				}
				feed_json.value = feed_json.value.map(function(value) {
					return typeof value === 'object' ? value.id : value;
				})
			}
		} else {
			if(is_multiselect_field && typeof self.field_value == 'string') {
				self.field_value = self.field_value.split(",");
			}
			jQuery.each(choices, function (index, choice) {
				var choice_value = is_multiselect_field ? choice.id : choice.value, selected = false;
				if(is_multiselect_field) {
					jQuery.each(self.field_value, function (index, val) {
						if((val.id || val) === choice_value) {
							selected = true;
							valueList.push(choice_value);
						}
					});
				}

				optionElement = jQuery("<option>");
				optionElement.text(unescapeHTMLEntities(choice.name || choice.label || choice.value));

				optionElement.val(choice_value);
				if(self.catalog_id) {
					optionElement.attr("data-id", self.escapeQuotes(choice.id));
				}
				if(self.name === 'user[location_id]') {
					optionElement.addClass(choice.level);
				}
				if (selected) {
					optionElement.attr('selected', true);
				}
				element.append(optionElement);
			});
		}

		if (feed_json.disabled || !this.editable) {
			element.attr("disabled", true);
		}
		if (this.placeholder && !this.dropdown_blank) {
			element.append("<option value='' class='placeholder'>" + this.placeholder + "</option>");
		}
		element_parent = jQuery("<div />").addClass(this.element_parent_class);
		if (this.catalog_id) { //Handling for nested fields in chatbot
			element_parent.data("catalog_id", this.catalog_id);
		}
    element_parent.append(element);
    if(feed_json.value) {	
			element.val(feed_json.value);	
		}

		if (feed_json.type === "custom_auto_complete") {
			// do the rel livequery handling externally
			element_parent.find('select').after("<a class='icon-info' rel='system-data-prefill-popover' data-field-name='" + feed_json.name + "'></a>");
		}

		label_parent.append(label_ele);
		parent_div.append(label_parent);
		parent_div.append(element_parent);

		if (this.selected_choice) {
			jQuery(this.parent_field).siblings(".dropdown").remove();
			parent_div.addClass("level_" + this.level);
			parent_div.addClass(this.child_dropdown_class);
			parent_div.insertAfter(jQuery(this.parent_field).next());
		}
		else {
			parent_div.appendTo(this.container);
		}

		if(is_multiselect_field && valueList.length) {
			element.powerselect({valueList: valueList});
		} else {
			element.powerselect();
		}
		if (this.catalog_id) {
			portalUtils.bindFormulaOperandUpdatedHandler(feed_json.type, { element: element });
		}

		var _self = this;
		var _catalogId = this.catalog_id;
		if (feed_json.field_options && feed_json.field_options.isSection !== "true" && feed_json.field_options.dependent === "true") {
			element.on('change', function (event, ignore_values) {
				if (feed_json.fields && feed_json.fields[0]) {
					var selected_value_id = jQuery(this).children(":selected").attr("data-id");
					if (typeof (selected_value_id) == "undefined") {
						jQuery(this).siblings(_self.main_element_type + '.nested_field').remove();
					}
					else {
						var levelIndicator = jQuery(this).parents(".nested_field").attr("class").split("level_")[1];
						var new_level = levelIndicator ? parseInt(levelIndicator[0]) + 1 : 2;
						var new_dep_options = jQuery.extend(true, {}, (_self.custom_field_options || {}));
						new_dep_options.parent_field = jQuery(this).siblings('.power-select-container');
						new_dep_options.return_element = true;
						new_dep_options.level = new_level;
						if (jQuery(this).parent().data("catalog_id")) { // Handling nested fields in chatbot
							new_dep_options.catalog_id = jQuery(this).parent().data("catalog_id");
						}

						jQuery.each(feed_json.choices, function (index, obj) {
							if (obj.id == self.unEscapeQuotes(selected_value_id)) {
								new_dep_options.selected_choice = obj;
								return true;
							}
						});
						var values_map;
						values_map = ignore_values === undefined ? {} : _self.field_value;
						var child_field_dd = PortalFormBuilder.init_cf(feed_json.fields[0], new_dep_options, _self.value_mapping);
						jQuery(child_field_dd).find("select").powerselect();
						new ParentChildAutoFillHelper({
							parentContainerEl: $(_self.custom_field_options.parent_container),
							childContainerEl: $(_self.custom_field_options.child_container),
							autoFillTriggerParent: $(_self.custom_field_options.autofill_trigger),
							module: 'service-catalog'
						});

						var brExecutor = BRExecutorRegistry.getExecutor({ itemId: _self.catalog_id });
						if(brExecutor) {
							brExecutor.startValidatorWithContainer('.nested_field[data-field-section="'+child_field_dd.data('field-section')+'"]');
						}
					}
				}
			});
		}
		else if (feed_json.field_options && feed_json.field_options.isSection === "true") {
			if (!this.options_wrapper) {
				//Custom Field Rendering Page
				if (feed_json.field_options && feed_json.field_options.section_info.length) {
					feed_json.field_options.section_info = JSON.parse(feed_json.field_options.section_info);
					element.on("change", function (event, ignore_values) {
						var selectedId = jQuery(this).find(":selected").attr("value");
						var selectedIdMod = selectedId.replace(/\ /g, '_');
						// CSS class names cannot start with a digit; prefix so selectors work (e.g. "40th_Choice" -> "n_40th_Choice")
						if (/^\d/.test(selectedIdMod)) {
							selectedIdMod = 'n_' + selectedIdMod;
						} 
						var parent = jQuery(this).parents(".custom-field");
						if (_self.custom_field_options.is_section_child) {
							parent = parent.first();
						}
						if (ignore_values === SR_CHANGE_TYPE_PROGMATIC) {
							// Skipping rerendering of dynamic fields when triggered programatically when options are mismatching
							return;
						}
						var sectFieldToRemove = jQuery(".field_placeholder_" + feed_json.displayId);
						if (sectFieldToRemove.length) { 
							_self.triggerFormulaFieldsInSection(feed_json.fields || [], _catalogId);
						}
						sectFieldToRemove.remove();
						feed_json.field_options.section_info.each(function (secVal, ind) {
							if (jQuery.inArray(selectedId, secVal.sectionChoices) != -1) {
								if (secVal.sectionFields.length) {
									var placeholderDiv = jQuery("<div class='field_placeholder_" + self.escapeQuotes(feed_json.displayId) + " " + self.escapeQuotes(selectedIdMod) + "'></div>");
									placeholderDiv.insertAfter(parent);
									var reqFields = [];
									secVal.sectionFields.each(function (sectionField) {
										feed_json.fields.each(function (field) {
											if (field.id === sectionField) {
												reqFields.push(field);
												return false;
											}
										});
									});
									var new_dep_options = jQuery.extend(true, {}, (_self.custom_field_options || {}));
									var values_map, newField;
									new_dep_options.selected_choice = false;
									new_dep_options.container = ".field_placeholder_" + feed_json.displayId + "." + selectedIdMod.replace(/[!"#$%&'()*+,\\./:;<=>?@[\]^`{|}~]/g, '\\$&');
									if (jQuery(this).parent().data("catalog_id")) { // Handling nested fields in chatbot
										new_dep_options.catalog_id = jQuery(this).parent().data("catalog_id");
									}
									new_dep_options.return_element = true;
									values_map = ignore_values === undefined ? {} : _self.field_value;
									reqFields.each(function (field, index) {
										var isVisible;
										if(!field.field_options)
											isVisible = true;
										else
											isVisible = _self.srEditPage ?
												field.field_options.displayed_to_requester !== 'false' :
												field.field_options.formula === 'true' ? field.field_options.displayed_to_requester !== 'false' : field.field_options.requester_can_edit !== 'false';

										if (isVisible) {
											newField = PortalFormBuilder.init_cf(field, new_dep_options, _self.value_mapping);
											newField.find("select").powerselect();
										}

									});
									if(!self.srEditPage) {
										new ParentChildAutoFillHelper({
											parentContainerEl: $(_self.custom_field_options.parent_container),
											childContainerEl: $(_self.custom_field_options.child_container),
											autoFillTriggerParent: $(_self.custom_field_options.autofill_trigger),
											module: 'service-catalog'
										});
									}

									var brExecutor = BRExecutorRegistry.getExecutor({ itemId: _self.catalog_id });
									if(brExecutor) {
										brExecutor.startValidatorWithContainer(new_dep_options.container);
									}
								}
							}
						}.bind(this));
					});
				}
			}
		}
		if(feed_json.value) {
			element.trigger('change');
		}
	},
	construct_attachment_field: function (feed_json, options, val) {
		var submitBtn = this.srEditPage ? $('.sr-update-btn') : $('.place-request-btn');
		return AttachmentFieldUtils.construct_attachment_field.call(this, feed_json, options, val, submitBtn);
	},
	get_field_data: function (container) {
		var allFieldsData = [];
		var fieldData;
		var $field;
		jQuery.each(jQuery(container + ' .field'), function (index, field) {
			$field = jQuery(field);
			fieldData = JSON.parse($field.data('fieldOptions'));
			if (!$field.hasClass('power-select')) {
				fieldData.value = $field.val();
			} else {
				fieldData.value = $field.powerselect('value');
			}
			allFieldsData.push(fieldData);
		});
		return allFieldsData;
	},
	escapeQuotes: function (str) {
		return str ? str
			.replace(/"/g, '&quot;')
			.replace(/'/g, '&apos;') : str;
	},
	unEscapeQuotes: function (str) {
		return str ? str
			.replace(/&quot;/g, '"')
			.replace(/&apos;/g, "'") : str;
	},
	escapeHtml: function(str) {
		var div = document.createElement('div');
		div.appendChild(document.createTextNode(str));
		return div.innerHTML;
	},
	unescapeHtml: function(escapedStr) {
		var div = document.createElement('div');
		div.innerHTML = escapedStr;
		var child = div.childNodes[0];
		return child ? child.nodeValue : '';
	}
};
