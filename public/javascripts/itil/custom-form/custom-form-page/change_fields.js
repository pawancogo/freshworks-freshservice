(function($) {
	window.ChangeFieldsForm = function(options) {
		customFieldsForm.call(this, options);
		return this;
	}
	ChangeFieldsForm.prototype = {
		deletePostData: function(data) {
			data = customFieldsForm.prototype.deletePostData.call(this, data);
			data.choices = data.custom_field_choices_attributes || [];
			delete data.custom_field_choices_attributes;
			var choices_status = [1,2,3,4,5,6];
			$.each(data.choices, function(index, item) {
				if(data.field_type == 'default_status') {
					item.status_id = item.id ? item.id : 0;
					item.deleted = (item._destroy) ? true : false;
					item.name = item.value;
					item.is_default = (choices_status.indexOf(item.status_id) != -1) ? true : false;
					delete item.value;
					delete item._destroy;
					delete item.id;
					delete item.field_type;
					delete item.position;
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
		    delete data.display_to_requesters;

			if(data.field_type != 'default_category'){
				delete data.name;
			}
			
			if(data.field_type == 'custom_content') {
				delete data.filter_options;
				delete data.field_options.visible_to_agents;
				data.visible_in_portal = data.editable_in_portal;
			}

	        if(['custom_dropdown', 'custom_multi_select_dropdown'].indexOf(data.field_type) !== -1) {
      			data.picklist_values_attributes = data.choices;
         	}	

         	if(data.field_type == 'nested_field' || data.field_type == 'default_category') {
         		data.label_in_portal && delete data.label_in_portal;
         		$.each(data.levels, function(index, item) {
					item.label_in_portal && delete item.label_in_portal;
				});
         	}

			return data;
		}	
	}
	ChangeFieldsForm.prototype = $.extend({}, customFieldsForm.prototype, ChangeFieldsForm.prototype);
	$(document).ready(function(){
		var fields = changeFields.concat(planningFields).concat(staticFields).concat(workspaceFields);
		$.each(fields, function(index, item){
			item.admin_choices = item.admin_choices || item.choices || [];
			var choices = [];
			$.each(item.admin_choices, function(idx, itm) {
				var temp = {};
				if($.isArray(itm) && (['nested_field', 'default_category'].indexOf(item.field_type) == -1)) {
					temp.name = itm[0];
					temp.id = itm[2] || itm[1];
					temp._destroy = itm.deleted || false;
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
			if(item.field_type == 'default_requester'){
				item.populate_users = item.field_options.meta.populate_users;
			}
  		if(item.field_type == "custom_dropdown"){
				item.has_section = false;
			}
		});

		unbindCustomFieldEvents();
		changeField = new ChangeFieldsForm({
			existingFields: changeFields,
			fieldsMaxCount: fieldsMaxCount,
			show_field_limit: show_field_limit,
			planningFields: planningFields,
		    staticFields: staticFields,
		    workspaceFields: workspaceFields,
			customMessages: cf_lang,
			customFormType: 'change',
			customSection: null,
			formContainer: "#custom_change_form",
			planningContainer: "#custom_planning_form",
			staticContainer: "#static_change_form",
			workspaceContainer: "#static_ws_change_form",
			fieldValues: "#change_field_values",
			submitForm : "#changeCustomFields",
			isRFCAllowedAccount: isRFCAllowedAccount,
			isRFCFeatureEnabled: isRFCFeatureEnabled
		});
		changeField.initialize();
		
		$(".tabs").on('click','#change_fieldsTab',function(){
			if($(this).parent().hasClass('active')){
		      return false;
		    }
			unbindCustomFieldEvents();
			changeField.initialize();
	    });
	});
})(jQuery);
