(function($) {
	window.ProblemFieldsForm = function(options) {
		customFieldsForm.call(this, options);
		return this;
	}
	ProblemFieldsForm.prototype = {
		deletePostData: function(data) {
			data = customFieldsForm.prototype.deletePostData.call(this, data);
			data.choices = data.custom_field_choices_attributes || [];
			delete data.custom_field_choices_attributes;
			var choices_status = [1,2,3];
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
		    
			if(data.field_type != 'default_category'){
				delete data.name;
			}

	      	if(data.field_type == 'custom_dropdown') {
      			data.picklist_values_attributes = data.choices;
      		}	
			return data;
		}	
	}
	ProblemFieldsForm.prototype = $.extend({}, customFieldsForm.prototype, ProblemFieldsForm.prototype);
	$(document).ready(function(){
		var fields = problemFields;
		fields = fields.concat(workspaceFields);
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
			item.visible_in_portal = false;
  		if(item.field_type == "custom_dropdown"){
				item.has_section = false;
			}
		});

		unbindCustomFieldEvents();
		problemField = new ProblemFieldsForm({
			existingFields: problemFields,
			fieldsMaxCount: fieldsMaxCount,
			show_field_limit: show_field_limit,
			workspaceFields: workspaceFields,
			customMessages: pf_lang,
			customFormType: 'problem',
			customSection: null,
			formContainer: "#custom_problem_form",
			fieldValues: "#problem_field_values",
			submitForm : "#problemCustomFields",
			workspaceContainer: "#static_ws_problem_form"
		});
		problemField.initialize();

		$(".tabs").on('click','#problem_fieldsTab',function(){
			if($(this).parent().hasClass('active')){
		      return false;
		    }
			unbindCustomFieldEvents();
			problemField.initialize();
	    });
	});
})(jQuery);