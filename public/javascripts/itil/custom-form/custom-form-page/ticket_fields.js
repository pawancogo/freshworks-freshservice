(function($) {
	window.TicketFieldsForm = function(options) {
		customFieldsForm.call(this, options);
		return this;
	}
	TicketFieldsForm.prototype = {
		deletePostData: function(data) {
			data = customFieldsForm.prototype.deletePostData.call(this, data);
			data.choices = data.custom_field_choices_attributes || [];
			delete data.custom_field_choices_attributes;
			$.each(data.choices, function(index, item) {
				if(data.field_type == 'default_status') {
					item.status_id = item.id ? item.id : 0;
					item.deleted = (item._destroy) ? true : false;
					item.name = item.value;
					delete item.value;
					delete item._destroy;
					delete item.id;
					delete item.field_type;
					delete item.position;
				} else if (data.field_type == 'default_source') {
					item.deleted = (item._destroy) ? true : false;
					item.name = item.value;
					delete item.value;
					delete item._destroy;
					delete item.id;
					delete item.save_pending;
				}
				else {					
					delete item.name;
				}
			});

			if(data.action == 'update') {
				data.action = 'edit';
			}

			delete data.portalcc;
			delete data.portalcc_to;
			delete data.dom_type;
			delete data.level_three_present;
			data.required = data.required_for_agent;
			delete data.required_for_agent;

			if(data.field_type != 'default_category'){
				delete data.name;
			}

	    if(data.field_type == 'default_ticket_type' || data.field_type == 'custom_dropdown' || data.field_type == 'custom_multi_select_dropdown') {
  			// Note - Setting Picklist values for dropdown happens here.
  			data.picklist_values_attributes = data.choices;
  		}	
			return data;
		}	
	}
	TicketFieldsForm.prototype = $.extend({}, customFieldsForm.prototype, TicketFieldsForm.prototype);
	$(document).ready(function(){
		var fields = ticketFields;
		var customSections = customSection;
		fields = fields.concat(workspaceFields);
		var mimChoiceEnabled = false;
		$.each(fields, function(index, item){
			item.admin_choices = item.admin_choices || item.choices || [];
			var choices = [];
			$.each(item.admin_choices, function(idx, itm) {
				var temp = {};
				if($.isArray(itm) && (['nested_field', 'default_category'].indexOf(item.field_type) == -1)){
					temp.name = itm[0];
					temp.id = itm[2] || itm[1];
					temp._destroy = itm.deleted || false;
					temp.value = temp.name;
					if (item.field_type == 'default_ticket_type'){
						temp.choice_enabled = itm[3];
					}
				}
				else if(item.field_type === "default_source") {
					temp = $.extend({}, temp, itm);
					temp.id = temp.choice_id;
					temp._destroy = temp.deleted || false;
					temp.value = temp.name;
				}
				else {
					temp = $.extend({}, temp, itm);
					temp.id = temp.status_id;
					temp._destroy = temp.deleted || false;
					temp.value = temp.name;
				}
				choices.push(temp);
			})
			if(['nested_field', 'default_category'].indexOf(item.field_type) == -1) {
				item.admin_choices = choices;
			}
			// item.picklist_values_attributes = item.admin_choices;
			item.required_for_agent = item.required;
			if (item.field_type === 'default_ticket_type') {
				$.each(item.admin_choices, function(idx, choice) {
					if (choice.name === 'Major Incident') {
						mimChoiceEnabled = choice.choice_enabled;
					}
				});
			}
  
			if (multi_sections_enabled && !item.field_options.section) {
				if (item.field_type === "custom_dropdown") {
					item.has_section = true
				} else if (window.is_major_incident_enabled && item.field_type == "default_ticket_type") {
					item.defaultChoiceEnable = item.has_section = mimChoiceEnabled
				} else {
					item.has_section = false
				}
			} else {
				item.has_section = false
			}

			if (item.field_type == 'default_ticket_type' && window.is_major_incident_enabled) {
				var parentId = item.id;
				customSections.forEach(function(customObj) {
					customObj.defaultSection = (parentId === customObj.parent_ticket_field_id);
					if (customObj.defaultSection) {
						customObj.more_info = unescapeHtml(translate.get('banner_info_section'));
					}
				});
			}
		});

		unbindCustomFieldEvents();
		ticketField = new TicketFieldsForm({
			existingFields: ticketFields,
			fieldsMaxCount: fieldsMaxCount,
			show_field_limit: show_field_limit,
			customMessages: tf_lang,
			customFormType: 'ticket',
			customSection: customSection,
			formContainer: "#custom_ticket_form",
			fieldValues: "#ticket_field_values",
			submitForm : "#ticketCustomFields",
			workspaceContainer: "#static_ws_ticket_form",
			workspaceFields: workspaceFields,
			staticContainer: "#static_ticket_fields",
			staticFields: staticFields,
			isMSPMode: is_msp_mode
		});
		ticketField.initialize();

		$(".tabs").on('click','#ticket_fieldsTab',function(){
			if($(this).parent().hasClass('active')){
		      return false;
		    }
    		unbindCustomFieldEvents();
    		ticketField.initialize();	
	    });
	});
})(jQuery);