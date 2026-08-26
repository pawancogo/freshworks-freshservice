!(function($){
	window.SamFields = function(options) {
		this.formData = options.formData || {};
 		this.custom_field_type_map 		   = options.custom_field_type_map;
		this.custom_field_type_map_inverse = options.custom_field_type_map_inverse;
		this.formName = options.formName || 'sam-fields';
		this.fieldTemplate = {
			label			: I18n.t("js_translations.custom_fields.untitled"),
			custom          : true,
			placeholder		: "",
			required        : false,
			field_options   : {
				visible_in_portal : "true",
				date_only         : "true"
			},
			visible          : true,
			required_for_closure : false,
			id               : null,
			choices          : [],
			levels           : [],
			action           : "create" // delete || edit || create
		};
		this.custom_field_options = {};
		this.genericCustomFields = {};
		this.multiWorkspaceMode = options.multiWorkspaceMode;
		this.nonSortableFields = ['name', 'description', 'workspace_id'];
	}

	SamFields.prototype = {
		init: function() {
			this.initSamFormFieldBuilder();
			this.samFormSubmit();
			this.setStickyHeader();
		},
		initSamFormFieldBuilder: function() {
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
				"is_sam_fields"  : true
 			}
 		},
 		genericFormBuilder: function(fields) {
 			var self = this;
 			$.each(fields,function(index,field){
 				field["editable"] = !field["default"];
 				// handle non-sortable
 				if ($.inArray(field.name, self.nonSortableFields) > -1) {
 					field['noSort'] = true;	
 				}
 				// hide workspace if esm not enabled
 				if(field.name === 'workspace_id' && !self.multiWorkspaceMode) {
 					field['hideField'] = true;
 				}
 				generic_form_builder.init_cf(field, self.custom_field_type_map, self.custom_field_options ,"");
 			});
 		},
 		initGenericCustomFields: function(formName){
		    var self = this;
			var customFieldsInitData = {
				formContainer		  			: $("form#samFieldsUpdateForm"),		   	                      
				displayContainer	  			: $("ul#sam-custom-item-field-form"),                     
				dialogContainer		  			: $("#sam-custom-fields-dialog"),	   	                  
				propertiesContainer   			: $("#sam-custom-fields-dialog-item-field-properties"),
				custom_field_options  			: this.custom_field_options,
				fieldTemplate		  			: this.fieldTemplate,
				custom_field_type_map 			: this.custom_field_type_map,
				custom_field_type_map_inverse	: this.custom_field_type_map_inverse,
				enableSamFieldsCheckOption		: true,
				is_sam_fields		  			: true,
				trimChoiceIds					: true
			};
			self.genericCustomFields = new GenericCustomFields(customFieldsInitData);
			self.genericCustomFields.init();
		},
		samFormSubmit: function() {
			var self = this;
			$(document).on('click.SAM_FIELDS','.save-custom-form', function(e) {
				e.preventDefault();
				$('#admin-sam-fields-page .save-custom-form').addClass('disabled');
				var $form, 
					$formContainer;
				$form = $('form#samFieldsUpdateForm');
				$formContainer = $('ul#sam-custom-item-field-form');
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
					if(field.custom) {
						// used to remove special character from the labels, placeholders and choices
						field.label = DOMPurify.sanitize(unescapeHtml(field.label));
						field.placeholder = DOMPurify.sanitize(unescapeHtml(field.placeholder));

						if(field.choices && field.choices.length) {
							$.each(field.choices, function(i, choice) {
								choice.value = DOMPurify.sanitize(unescapeHtml(choice.value));
							});
						}
					}
				});
				$form.find('#field_values').val(jsonData.fs_toJSON());
				if($form.valid()) {
					privateApiAjax({
						url: API_V2_PATH + "/application_fields",
						type: 'put',
						dataType: 'json',
						data: ItilUtil.protoJSONStringify({
							"application_field": jsonData
						}),
				        contentType: 'application/json',
				        success: function(data) {
				        	toastr.success(I18n.t("js_translations.application_fields.success"));
				        	location.reload(true);
				        },
				        error: function (data) {
				     		err_msg = JSON.parse(data.responseText).message.error_msg;

							if(Array.isArray(err_msg) && !err_msg[0]) {
								err_msg = I18n.t("js_translations.application_fields.generic_error");
							}

				        	toastr.error(err_msg);
				        	$('#admin-sam-fields-page .save-custom-form').removeClass('disabled');
            			}
					});
				}
			});
		},
		setStickyHeader: function() {
     var headerHt = $('#admin-sam-fields-page .sam-fields-main').find('#sticky_header').outerHeight();
					var $toolbar = $('#sam-fields-form-section').find('.field-picker');
					var primaryHeaderHt = $('#header-top-bar').outerHeight();
					var offsetTop = headerHt + primaryHeaderHt;
					if($('#wrap').hasClass('personalised-onboarding-enabled')) {
						var onboardingHeaderHeight = $('#personalisation-header').outerHeight();
						offsetTop += onboardingHeaderHeight
					}
					// TODO [CLEANUP_CLASSIC_UI]: The dew_migration_banner height calculation is added for the DEW migration banner displayed prior to enforcing DEW globally. This can be removed once DEW is rolled out to all users.
					if($('#wrap').hasClass('dew-migration-banner-enabled')) {
						var dewMigrationBannerHeight = $('#dew_migration_banner').outerHeight();
						offsetTop += dewMigrationBannerHeight
					}
     $toolbar.stick_in_parent({offset_top: offsetTop, parent: $('#sam-fields-form-section')});
		}
	}

})(window.jQuery);