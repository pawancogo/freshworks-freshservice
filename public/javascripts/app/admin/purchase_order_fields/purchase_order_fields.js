 !(function($){
 	window.PurchaseOrderFields = function(options) {
 		
 		this.formData = options.formData || {};
 		this.custom_field_type_map 		   = options.custom_field_type_map;
		this.custom_field_type_map_inverse = options.custom_field_type_map_inverse;
		this.fieldTemplate = {
			label			: I18n.t("js_translations.custom_fields.untitled"),
			custom          : true,
			placeholder		: "",
			required        : false,
			field_options   : {
				pdf 			  : "true"
			},
			visible          : true,
			required_for_closure : false,
			id               : null,
			choices          : [],
			levels           : [],
			action           : "create" // delete || edit || create
		};
		this.customFormData   = {};
		this.formName = options.formName || 'po-fields';
		this.custom_field_options = {};
		this.genericCustomFields = {};
		this.multiWorkspaceMode = options.multiWorkspaceMode;
		this.nonSortableFields = ['name', 'po_number', 'workspace_id'];
	}

 	PurchaseOrderFields.prototype = {
 		init: function() {
 			this.initPOFormFieldBuilder();
 			this.POFormSubmit();
 			this.setStickyHeader();
 		},
 		initPOFormFieldBuilder: function() {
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
				
				"pdf": true,
				
				"is_po_fields"  : true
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
 		/**
         * Inits 'GenericCustomFields' class and prepares form to be created dynamically, support for drag-drop and save
         *
         * @param {String} formName
         * @returns {Window.GenericCustomFields}
         */
		initGenericCustomFields: function(formName){
		    var self = this;
			var customFieldsInitData = {
				formContainer		  : $("form#purchaseOrderFieldsUpdateForm"),		   	                      
				displayContainer	  : $("ul#po-custom-item-field-form"),                     
				dialogContainer		  : $("#po-custom-fields-dialog"),	   	                  
				propertiesContainer   : $("#po-custom-fields-dialog-item-field-properties"),
				custom_field_options  : this.custom_field_options,
				fieldTemplate		  : this.fieldTemplate,
				custom_field_type_map : this.custom_field_type_map,
				custom_field_type_map_inverse: this.custom_field_type_map_inverse,
				trimChoiceIds: true,
				disablePDFFieldsList: ['vendor_id', 'shipping_address', 'expected_delivery_date']
			};
			self.genericCustomFields = new GenericCustomFields(customFieldsInitData);
			self.genericCustomFields.init();
		},
		POFormSubmit: function() {
			var self = this;
			$(document).on('click.PO_FIELDS','.save-custom-form', function(e) {
				e.preventDefault();
				
				$('#admin-po-fields-page .save-custom-form').addClass('disabled');
				
				var $form = $('form#purchaseOrderFieldsUpdateForm');
				var $formContainer = $('ul#po-custom-item-field-form');
				var jsonData = self.genericCustomFields.getCustomFieldJson();
				var showApprovalInPdf = $("input[name='approval[option]']:checked").val() || '';

				$.each(jsonData, function(i, field) {
					delete field.name;
					delete field.noSort;
					delete field.hideField;

					if(field.choices.length == 0)
						field.choices = [];
					else
						field.choices = field.choices.compact();
					
					field.fields = [];

					if(field.default == undefined){
						field.default = false;
					}
					if(field.deleted == undefined){
						field.deleted = false;
					}

					field.field_options = { "pdf": field.field_options.pdf };

					if(field.hasOwnProperty('custom') && field.custom) {
						if(self.custom_field_type_map[field.type] === 'custom_text' || self.custom_field_type_map[field.type] === 'custom_paragraph' || self.custom_field_type_map[field.type] === 'custom_url') {
							field['column_type_blob'] = true;
						}
						if(self.custom_field_type_map[field.type] === 'custom_date_time') {
							field['type'] = self.custom_field_type_map_inverse["custom_date"];
						}
					}
                    // used to remove special character from the lable
					field.label = DOMPurify.sanitize(unescapeHtml(field.label));
				});
				
				$form.find('#field_values').val(jsonData.fs_toJSON());
				
				if($form.valid()) {
					privateApiAjax({
						url: API_V2_PATH + "/purchase_order_fields",
						type: 'put',
						dataType: 'json',
						data: ItilUtil.jsonStringifyWrapper({
							"purchase_order_fields": jsonData,
							"form_options": {"show_approval_in_pdf":showApprovalInPdf}
						}),
				        contentType: 'application/json',
				        success: function(data) {
				        	toastr.success(I18n.t("js_translations.purchase_order_fields.success_message"));
				        	location.reload(true);
				        },
				        error: function (res) {
							var err_msg;
							var parsed = JSON.parse(res.responseText)
							if(parsed.errors != null){
								err_msg = parsed.errors[0].message;
							}else{
								err_msg = parsed.message.error_msg;
							}
					     	toastr.error(err_msg);
				        	$('#admin-po-fields-page .save-custom-form').removeClass('disabled');
            			}
					});
				}
			});
		},
		setStickyHeader: function() {
					var headerHt = $('#admin-po-fields-page #sticky_header').outerHeight();
					var primaryHeaderHt = $('#header-top-bar').outerHeight();
      		var $toolbar = $('#po-form-section #custom_fields_wrapper');
      		$toolbar.stick_in_parent({offset_top: headerHt + primaryHeaderHt, parent: $('#po-form-section')});
		}
 	}
 })(window.jQuery);