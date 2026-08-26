/**
 * MODULE : DynamicFormFields
 *
 * @author: Ruphaa Ganesh <ruphaa.ganesh@freshworks.com>
 */

 !(function($){
 	window.DynamicFormFields = function(options) {
 		
 		this.formData = options.formData || {};
 		this.custom_field_type_map 		   = options.custom_field_type_map;
		this.custom_field_type_map_inverse = options.custom_field_type_map_inverse;
		this.fieldTemplate = {
			label			: I18n.t("js_translations.custom_fields.untitled"),
			custom          : true,
			placeholder		: "",
			required        : false,
			field_options   : {
				visible_in_portal : "true",
				date_only         : "true",
				required_for_create: "false",
				required_for_closure: "false"
			},
			visible          : true,
			required_for_closure : false,
			id               : null,
			choices          : [],
			levels           : [],
			action           : "create" // delete || edit || create
		};
		this.customFormData   = {};
		this.formName = options.formName || 'vendor-fields';
		this.custom_field_options = {};
		this.genericCustomFields = {};

		this.formContainer 			= options.formContainer || $("form#vendorFieldsUpdateForm");
		this.displayContainer 		= options.displayContainer || $("ul#vendor-custom-item-field-form");                  
		this.dialogContainer 		= options.dialogContainer || $("#vendor-custom-fields-dialog"); 	                  
		this.propertiesContainer 	= options.propertiesContainer || $("#vendor-custom-fields-dialog-item-field-properties");
		this.formFieldSection 		= options.formFieldSection || $('#vendor-fields-form-section');
		this.formFieldMain 			= options.formFieldMain || $('#admin-vendor-fields-page .vendor-fields-main');
		this.saveButton 			= options.saveButton || '#admin-vendor-fields-page .save-custom-form';
		this.isVendorField 			= options.isVendorField || true;
		this.isTimeEntryField		= options.isTimeEntryField || false;
		this.isMSPEnabled			= options.isMSPEnabled || false;
		this.isTaskField			= options.isTaskField || false;
		this.openFieldPropsInASlider = options.openFieldPropsInASlider || false;
		this.customAttachmentEnabled = options.customAttachmentEnabled || false;
		this.saveApiUrl 			= options.saveApiUrl || (API_V2_PATH + "/vendor_fields");
		this.payloadKey 			= options.payloadKey || "vendor_field";
		this.successMsg 			= options.successMsg || I18n.t("js_translations.vendor_fields.success");
		this.escapeDropdownChoice  = options.escapeDropdownChoice || false;
		this.fieldsMaxCount = options.fieldsMaxCount;
		this.show_field_limit = options.show_field_limit;
		this.formulaPlaceholders = options.formulaPlaceholders || [];
 	}

 	DynamicFormFields.prototype = {
 		init: function() {
 			this.initFormFieldBuilder();
 			this.formSubmit();
 			this.setStickyHeader();
 		},
 		initFormFieldBuilder: function() {
			this.getCustomFieldOptions(this.formName);
			this.genericFormBuilder(this.formData["fields"]);
			this.initGenericCustomFields(this.formName);
 		},
 		getCustomFieldOptions: function(formName) {
 			this.custom_field_options = {
 				"parent_div_class"  : "" ,
				"main_element_type" : "li",									                                  // sub element type (defaults to <div>)
				"label_class"		: "",
				"label_parent_class": "",
				"element_class" 	: "",
				"element_parent_class" : "",
				"container" 		: "#" + formName + "-form", 		                                      // drop container
				"options_wrapper" 	: true,								                                      // delete icon and hover
				"drag_drop_field" 	: true,								                                      // is draggable-droppable ?
				"dependent_hide" 	: true,									                                  // do not expand nested field while render
				"enabled" 			: false,							                                      // dropdown openable?
				"replace_container" : false,								                                  // replace parent container?
				"level" 			: 1,									                                  // default nested field level
				"dropdown_blank" 	: false,								                                  // blank entry needed in dropdown
				"ignore_required" 	: true,									                                  // ignore mandatory check while submit?
				"hide_visible_in_portal" : true,
				"is_vendor_fields"  : this.isVendorField,
				"customAttachmentEnabled" : this.customAttachmentEnabled
 			}
 		},
 		genericFormBuilder: function(fields) {
			 var self = this;
 			$.each(fields,function(index,field){
 				field["editable"] = !field["default"];
		        generic_form_builder.init_cf(field, self.custom_field_type_map, self.custom_field_options ,"");
		      });
			//Add horizontal line after last not sortable item
			jQuery('#task-custom-item-field-form')
				.find('.notSortable')
				.last()
				.after("<hr />");
 		},
 		/**
         * Inits 'GenericCustomFields' class and prepares form to be created dynamically, support for drag-drop and save
         *
         * @param {String} formName
         * @returns {Window.GenericCustomFields}
         */
		initGenericCustomFields: function(formName){
		    var self = this;
			var customFieldsInitData = {
				formContainer		  : this.formContainer,		   	                      
				displayContainer	  : this.displayContainer,                     
				dialogContainer		  : this.dialogContainer,	   	                  
				propertiesContainer   : this.propertiesContainer,
				custom_field_options  : this.custom_field_options,
				fieldTemplate		  : this.fieldTemplate,
				custom_field_type_map : this.custom_field_type_map,
				custom_field_type_map_inverse: this.custom_field_type_map_inverse,
				enableVendorFieldsCheckOption: this.isVendorField,
				is_time_entry_fields  : this.isTimeEntryField,
				is_msp_mode_enabled  : this.isMSPEnabled,
				is_task_fields  	  : this.isTaskField,
				openFieldPropsInASlider: this.openFieldPropsInASlider,
				trimChoiceIds: true,
				escapeDropdownChoice: this.escapeDropdownChoice,
				fieldsMaxCount: this.fieldsMaxCount,
				show_field_limit: this.show_field_limit,
				formulaPlaceholders: this.formulaPlaceholders,
			};
			self.genericCustomFields = new GenericCustomFields(customFieldsInitData);
			self.genericCustomFields.init();
		},
		formSubmit: function() {
			var self = this;
			$(document).off(".DYNAMIC_FORM_FIELDS").on('click.DYNAMIC_FORM_FIELDS', self.saveButton, function(e) {
				e.preventDefault();
				$(self.saveButton).addClass('disabled');
				var $form, $formContainer;
				$form = self.formContainer;
				$formContainer = self.displayContainer;
				var jsonData = self.genericCustomFields.getCustomFieldJson();
				$.each(jsonData, function(i, field) {
					if(field.hasOwnProperty('custom') && field.custom) {
						if(self.custom_field_type_map[field.type] === 'custom_text' || self.custom_field_type_map[field.type] === 'custom_paragraph' || self.custom_field_type_map[field.type] === 'custom_url') {
							field['column_type_blob'] = true;
						}
						if(self.custom_field_type_map[field.type] === 'custom_date_time') {
							field['type'] = self.custom_field_type_map_inverse["custom_date"];
						}
					}
				});
				$form.find('#field_values').val(jsonData.fs_toJSON());
				if($form.valid()) {
					var payLoad = {};
					payLoad[self.payloadKey] = jsonData;
					privateApiAjax({
						url: self.saveApiUrl,
						type: 'put',
						dataType: 'json',
						data: ItilUtil.protoJSONStringify(payLoad),
				        contentType: 'application/json',
				        success: function(data) {
				        	toastr.success(self.successMsg);
				        	location.reload(true);
				        },
				        error: function (data) {
				     		err_msg = JSON.parse(data.responseText).message.error_msg;
				        	toastr.error(err_msg);
				        	$(self.saveButton).removeClass('disabled');
            			}
					});
				}
			});
		},
		setStickyHeader: function() {
					var headerHt = this.formFieldMain.find('.sticky-header-wrapper').outerHeight();
					var primaryHeaderHt = $('#header-top-bar').outerHeight();
      		var $toolbar = this.formFieldSection.find('.field-picker');
      		$toolbar.stick_in_parent({offset_top: headerHt + primaryHeaderHt, parent: this.formFieldSection});
		}
 	}
 })(window.jQuery);