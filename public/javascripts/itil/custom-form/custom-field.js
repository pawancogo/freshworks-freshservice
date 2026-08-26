(function($) {
	window.CustomField = function(element, options) {
		this.element = element;

		var defaults = {
			currentData : {
				disabled_customer_data: {
					'required_for_agent': false,
					'visible_in_portal': false,
					'editable_in_portal': false,
					'editable_in_signup': false,
					'required_in_portal': false,
					'required_for_closure': false
				},
				is_editable: 			true
			},
			fieldTemplate : {
				type:                   "text",
				dom_type:               "text",
				label:                  'Untitled',
				field_type:             "custom",
				required_for_agent:     false,
				id:                     null, 
				admin_choices:          [],
				field_options:      	{},
				action:                 "create", // delete || update || create
				is_editable:  			true, 
				disabled_customer_data: {
					'required_for_agent': false,
					'visible_in_portal': false,
					'editable_in_portal': false,
					'editable_in_signup': false,
					'required_in_portal': false,
					'required_for_closure': false
				},
				display_to_agents: false,
				display_to_requesters: false,
                placeholder:          '',
                level2_placeholder:   '',
                level3_placeholder:   '',
                helptext:             '',
                visible_in_approvals_page: false,
				populate_users: false
			}, 
			fieldMap : {
				// key of dialogDomMap & fieldTemplate: [name_in_dom,"access prop"]
				field_type 			 : [ "custom-type", 		   "value"   ],
				label 				 : [ "custom-label", 		   "value"   ],
				label_in_portal 	 : [ "custom-label-in-portal", "value"   ],
				required_for_agent 	 : [ "agent-required", 		   "checked" ],
				visible_in_portal 	 : [ "customer-visible", 	   "checked" ],
				editable_in_portal 	 : [ "customer-editable", 	   "checked" ],
				editable_in_signup 	 : [ "customer-edit-signup",   "checked" ],
				attach_ci_visible	 : [ "attach_ci_visible",	   "checked" ],
				required_in_portal 	 : [ "customer-required", 	   "checked" ],
				validate_using_regex : [ "custom-regex-required",  "checked" ],
				field_options		 : [ "custom-reg-exp", 		   "value"   ],
				required_for_closure : [ "agentclosure", 		   "checked" ],
				portalcc			 : [ "portalcc", 			   "checked" ],
				portalcc_to		     : [ "portalcc_to", 		   "checked" ],
				admin_choices  		 : [ "custom-choices", 		   "function"],
				display_to_agents	 : [ "display-to-agents", 	   "checked" ],
				display_to_requesters: [ "customer-visible",  	   "checked" ],
                placeholder			 : [ "placeholder", 		   "value"   ],
                level2_placeholder   : [ "level2_placeholder", 	   "value"   ],
                level3_placeholder   : [ "level3_placeholder", 	   "value"   ],
				helptext			 : [ "helptext", 		       "value"   ],
				request_time		 : [ "time_info_field",		   "checked" ],
				visible_in_approvals_page : [ "approvers-visible",	   "checked"],
				populate_users : ["populate-users", "checked"],
				agent_choices		 : ["ticket-customizable-agent", "value" ],
				requester_choices	 : ["ticket-customizable-requester", "value" ]
				
			},
			labelDom: 						' input[name="custom-label"]', 
			regexDom: 						' input[name="custom-regex-required"]', 
			portalDom:  					' input[name="portalcc"]', 				
			fieldLabel: 					'.field-label',
			nestedConfig: 					'#customNestedConfig',
			customerCCOptions: 				'#cc_to_option', 
			dialogContainer: 				'#CustomFieldsPropsDialog'
		},
		currentData = options.currentData || {},
		tempAdminChoices = currentData.admin_choices ? currentData.admin_choices.slice() : [],
		tempChoices = currentData.choices ? currentData.choices.slice() : [];

		this.dialogDOMMap = {};
		
		currentData.admin_choices = currentData.choices = [];
		
		this.settings = $.extend(true, {}, defaults, options);

		// setting choice data later for perf improvement in heavy load accounts - this data is required later for edit modal
		this.settings.currentData.admin_choices = currentData.admin_choices = tempAdminChoices;
		this.settings.currentData.choices = currentData.choices = tempChoices;

		this.initialize();
		return this;
	}
	CustomField.prototype = {
		initialize: function() {
			$.each(this.settings.fieldMap, $.proxy(function(key, value) {
				if(key == 'admin_choices') 
					this.dialogDOMMap[key] = $(this.settings.dialogContainer+" div[name='"+ value[0] + "']");

				else if(key == "helptext" || (key === "field_options" && this.settings.currentData.dom_type === "content"))
                    this.dialogDOMMap[key] = $(this.settings.dialogContainer + " textarea[name|='" + value[0] + "']");
				else if(key == "agent_choices" || key === "requester_choices")
                    this.dialogDOMMap[key] = $(this.settings.dialogContainer + " input." + value[0]);
                else
					this.dialogDOMMap[key] = $(this.settings.dialogContainer + " input[name|='" + value[0] + "']");
			}, this) );
		},
		getProperties: function() {
			if($(this.element).data('fresh')) {
				var freshField = this.settings.fieldTemplate;
					freshField.field_type  = $(this.element).data('field-type');
					freshField.dom_type    = $(this.element).data('type');
		 
				this.settings.currentData = $.extend({}, freshField);
			}
			return this.settings.currentData;
		},
		setProperties: function() {
			this.initialize();

			this.settings.currentData = $H(this.settings.currentData);
			var field_type = this.dialogDOMMap['field_type'].val();

			$.each(this.settings.fieldMap, $.proxy(function(key, value) {
				if(!(key in this.settings.fieldTemplate)) {
					return;
				}
				if(key === 'field_type'){
					var fTypesList = ["custom_dropdown", "custom_lookup", "custom_multi_lookup", "custom_multi_select_dropdown"];
					var pairMap = { "custom_dropdown": "custom_lookup", "custom_multi_select_dropdown": "custom_multi_lookup" };
					var pairMapInvert = _.invert(pairMap);
					if ($.inArray(field_type, fTypesList) !== -1) {
						if ($(this.settings.dialogContainer).find('input[name|="source"]').parent().find(":checked").val() === "1") {
							this.settings.currentData.set('field_type', pairMap[field_type] || field_type);
						} else if ($(this.settings.dialogContainer).find('input[name|="source"]').parent().find(":checked").val() === "0") {
							this.settings.currentData.set('field_type', pairMapInvert[field_type] || field_type);
						}
					   this.dialogDOMMap['field_type'].val(this.settings.currentData.get('field_type'));
					}
				}
               if(key ==="display_to_agents" &&  this.settings.currentData.get("field_type") === "custom_content"){
               	        var val = this.dialogDOMMap[key].prop(value[1]);
						var options = this.settings.currentData.get("field_options");
						options['visible_to_agents'] = val;
						this.settings.currentData.set("filter_options", val);
                 }
				if(key == 'admin_choices') {
					if(this.settings.currentData.get('custom_form_type') =='change' && ['default_change_type', 'default_priority', 'default_impact', 'default_risk'].includes(field_type)) {
                        this.settings.currentData.set(key, this.getChangeTypes(this.dialogDOMMap[key]));
					} else {
                        this.settings.currentData.set(key, this.getAllChoices(this.dialogDOMMap[key]));
					}

				}
				// TODO: Discuss - separate class for Regex
				else if(key == 'field_options') {
					this.setFieldOptions(key, value);
				} else if(field_type === "default_source" ) {
					if(key === "display_to_requesters") { // 'display_to_requesters' is same as 'visible_in_portal'
						var val = jQuery(this.dialogDOMMap[key]).filter(":visible").prop(value[1]);
						this.settings.currentData.set("visible_in_portal", val);
					}
					else if(key === "display_to_agents") {
						var val = this.dialogDOMMap[key].prop(value[1]);
						var options = this.settings.currentData.get("field_options");
						options["visible_to_agents"] = val;
						this.settings.currentData.set("filter_options", val);
					}
					else if(key === "visible_in_approvals_page") {
						var val = this.dialogDOMMap[key].prop(value[1]);
						this.settings.currentData.set("visible_in_approvals_page", val);
					}
					else if(key === "label"){
						var val = this.dialogDOMMap[key].prop(value[1]);
						val = escapeHtml(val);
						this.settings.currentData.set(key, val);				
					}
				}
				else if(key != 'field_type') {
					var val = this.dialogDOMMap[key].prop(value[1]);
					if((key == 'label' || key == 'label_in_portal') && val !== undefined) {
						val = escapeHtml(val);
					}
					this.settings.currentData.set(key, val);							
				}
			},this) );

			var action = this.settings.currentData.get('action');
			if(this.dialogDOMMap['label'].data('label-changed') || action == 'create'){
                this.settings.currentData.set('label_changed', true);
            }
			this.setAction(this.settings.currentData, "update");
			this.settings.currentData = this.settings.currentData.toObject();
			return this.settings.currentData;
		},
		setAction: function(obj, action){
			switch(action){
				case "update":
					if(obj.get('action') != "create") obj.set('action', action);
				break;
				default: 
					obj.set('action', action);
				break;
			}
		},
		getAllChoices: function(dom) {
			return [];
		},
        getChangeTypes: function(dom) {
            return [];
        },
		getFieldChoices: function(choices){
			fieldOptions[choices] = [];
			this.dialogDOMMap[choices].each( (index, ele) => {
				var option = {option_id: parseInt(ele.getAttribute("data-choice-id")), value: escapeHtml(ele.value)};
				fieldOptions[choices].push(option);
			})
			return fieldOptions[choices];
		},
		setFieldOptions: function(key, value) {
			var field_type = this.dialogDOMMap['field_type'].val(),
				existingFieldOptions = this.settings.currentData.get(key);
				fieldOptions = {};
			if(this.settings.currentData.get("field_type") === "custom_content"){
				var sanitizedHtml = DOMPurify.sanitize(this.dialogDOMMap['field_options'].val());
				fieldOptions['content_details'] = escapeHtml(sanitizedHtml);
			}

			if(this.settings.currentData.get('custom_form_type') == 'ticket' && ["default_impact", "default_priority", "default_urgency"].indexOf(field_type) > -1) {
				fieldOptions["agent_choices"] = this.getFieldChoices("agent_choices");
				fieldOptions["requester_choices"] = this.getFieldChoices("requester_choices");
			}

			if(field_type == 'custom_lookup' || field_type == 'custom_multi_lookup'){
			   fieldOptions.data_source = $(this.settings.dialogContainer).find("select.data-source").val();
				if (fieldOptions.data_source !== '1') {
					var $conditionCriteria = $(this.settings.dialogContainer).find("select.data-source").closest('.lookup-source').find('#condition-criteria');
					fieldOptions.conditions = $conditionCriteria.conditionFilter({
						'get_data': true,
						'fieldsJSON': selectedFiltersList,
						'meta_data': [],
						'nestedLocations': ['location_id'],
						'search_urls': FORM_FIELD_UTILS.dataSourcelinks,
						'captureAutocompleteText': true,
						'searchable_fields': FORM_FIELD_UTILS.autocompleteEnabled,
						'unique_selection': true,
						ops_list: {
							'choicelist': ['is'],
							'nestedlist': ['is']
						}
					});
				}
				this.settings.currentData.set('admin_choices', []);
			}

			if(field_type == 'custom_text') {
				regexParts = [];

				if(this.dialogDOMMap['validate_using_regex'].prop('checked')) {
					fieldOptions['regex'] = {};
					regexParts = this.dialogDOMMap[key]
									.prop(value[1])
									.match(new RegExp('^/(.*?)/([gimy]*)$'));

					if(regexParts && regexParts.length > 0) {
						fieldOptions['regex']['pattern'] = escapeHtml(regexParts[1]);
						fieldOptions['regex']['modifier'] = regexParts[2];	
					}
				}
			}
			else if(field_type == 'default_requester') {
				fieldOptions['portalcc'] = this.dialogDOMMap['portalcc'].prop("checked");
				fieldOptions['portalcc_to'] = this.dialogDOMMap['portalcc_to'].filter(':checked').val();
			}
			else if(field_type == 'custom_date'){
				fieldOptions['date_only'] = !this.dialogDOMMap['request_time'].prop("checked");
			}		
			jQuery.extend(true, existingFieldOptions, fieldOptions);
			this.settings.currentData.set(key, fieldOptions);
		},
		getValidationRules: function() {
			this.initialize();
			return {
				rules: {
					"custom-label": {
						"required": true
					},
					"custom-label-in-portal": {
						"required": {
							depends: $.proxy(function(element) {
								return this.dialogDOMMap['visible_in_portal'].prop('checked') || this.dialogDOMMap['visible_in_approvals_page'].prop('checked');
							}, this)
						}
					},
					"custom-reg-exp": {
						"required": {
							depends: $.proxy(function(element) {
								return this.dialogDOMMap['validate_using_regex'].prop('checked');
							}, this)
						},
						"validate_regexp": {
							depends: $.proxy(function(element) {
								return this.dialogDOMMap['validate_using_regex'].prop('checked');
							}, this)
						}
					}
				}
			}; 
		},
		toggleRegexValidation: function(checkbox) {
			$(checkbox).parents('fieldset').next().toggle(checkbox.checked);
		},
		toggleCustomerBehaviorOptions: function(checkbox){ 
			var next_ele=$(this.settings.dialogContainer)
							.find('[data-nested-value='+checkbox.getAttribute("toggle_ele")+']');
			if(checkbox.checked && !next_ele.data('disabledByDefault')){
				if ($('#CustomFieldsPropsDialog .custom-fields-props-dialog').attr('data-field-type') === 'default_workspace'){
					next_ele.find('input:checkbox').prop('checked', true);
					return;
				}
				next_ele
					.children("label")
					.removeClass("disabled")
					.children("input:checkbox")
					.attr("disabled", false);
			}else{
				next_ele
					.find("label")
					.addClass("disabled")
					.children("input:checkbox")
					.prop("checked", false)
					.prop("disabled", true);
			}
		},
		togglePortalOptions: function(checkbox) {
			$(this.settings.customerCCOptions).toggle(checkbox.checked);
		},
		attachEvents: function() {
			$(document).on('click.dialog-events', '.delete-field', $.proxy(function(e) {
				$(this.element).find('.delete-field').trigger('click');
				return false;
			}, this) );

			$(document).on("change.dialog-events", this.settings.nestedConfig + " input:checkbox", $.proxy(function(e){
				this.toggleCustomerBehaviorOptions(e.target);
				return false;
			}, this) );

			$(document).on("change.dialog-events", this.settings.dialogContainer + this.settings.regexDom, $.proxy(function(e){
				e.stopPropagation();
				this.toggleRegexValidation(e.target);
				return false;
			}, this) );

			$(document).on("change.dialog-events", this.settings.dialogContainer + this.settings.portalDom, $.proxy(function(e){
				e.stopPropagation();
				this.togglePortalOptions(e.target);
				return false;
			}, this) );

			$(document).on("keyup.dialog-events", this.settings.dialogContainer + this.settings.labelDom, $.proxy(function(e){
				$(this.settings.fieldLabel).text($(e.target).val());
				return false;
			}, this) );
		},
	};
})(window.jQuery);