!(function ($) {
 /**
  * CLASS: GenericCustomFields
  * ===========================
  *
  * On submit of the wrapper form,
  * $('form#SampleCustomFieldsForm').on('submit', function(){
  *    var jsonData = getCustomFieldJson();
  *    formContainer.find("#field_values").val(jsonData.fs_toJSON());
  *    if ($(this).valid()){
  *      $(this).find('#save_btn').attr('disabled', 'disabled');
  *    }
  * });
  */
	window.GenericCustomFields = function (options) {
		/* Containers */
		this.formContainer       = options.formContainer;
		this.dialogContainer     = options.dialogContainer || $("div#NewCustomFieldsDialog");
		this.displayContainer    = options.displayContainer;
		this.propertiesContainer = options.propertiesContainer || $("#ItemFieldProperties");

		this.customFieldOptions  = options.custom_field_options;
		this.fieldTemplate       = options.fieldTemplate;
		this.prefillPlaceholderDialog = $('#prefill-field-placeholder-dialog');

		/* Constants */
		this.customFieldTypeMap    = options.custom_field_type_map;
		this.maxLookupLimit		   = options.maxLookupLimit || 10;
		this.customFieldTypeMapInverse = options.custom_field_type_map_inverse;
		
		this.outputTypeToFieldTypeMap = {
			'text': this.customFieldTypeMapInverse['custom_text'],
			'number': this.customFieldTypeMapInverse['custom_big_number'],
			'boolean': this.customFieldTypeMapInverse['custom_checkbox'],
			'date': this.customFieldTypeMapInverse['custom_date'],
			'date_time': this.customFieldTypeMapInverse['custom_date_time'],
			'decimal': this.customFieldTypeMapInverse['custom_decimal']
		};
		
		this.fieldTypeToOutputTypeMap = {};
		for (var outputType in this.outputTypeToFieldTypeMap) {
			var fieldType = this.outputTypeToFieldTypeMap[outputType];
			this.fieldTypeToOutputTypeMap[fieldType] = outputType;
		}
		
		this.maxAttachmentLimit = options.maxAttachmentLimit || 10;
		this.hasPrePopulateFeature = options.hasPrePopulateFeature || false;
		this.openFieldPropsInASlider = options.openFieldPropsInASlider || false;

		/* Optional callback to be called after checkFieldCount() */
		this.checkFieldCountCallBack = options.checkFieldCountCallBack;
		this.formSimilarFields = options.formSimilarFields || ["custom_text", "custom_url"];
		this.fieldTypeLimitPairMap = options.fieldTypeLimitPairMap || { "custom_big_number": "custom_number", "custom_date_time": "custom_date" };
		this.fieldLimitInfoText = options.fieldLimitInfoText || I18n.t('js_translations.text_url_form_field_info');

		this.checkSectionFieldCountCallBack = options.checkSectionFieldCountCallBack;
		this.blockChoiceIdGeneration = options.blockChoiceIdGeneration || false;
		this.sortCallBack = options.sortCallBack;
		this.catalogItemId = options.catalogItemId;
		this.formulaPlaceholders = options.formulaPlaceholders || [];
		this.attachmentFieldEnabled = window.attachmentField;
    /* Dialog elements config */
		this.dialogDOMMap = {
			field_type			: this.dialogContainer.find('input[name|="customtype"]'),
			label				: this.dialogContainer.find('input[name|="customlabel"], #agentlevel1label'),
      	//  description			: this.dialogContainer.find('input[name|="customdesc"]'),
			required			: this.dialogContainer.find('input[name|="agentrequired"]'),
			pdf   				: this.dialogContainer.find('input[name|="pdf"]'),
			visible_in_portal   : this.dialogContainer.find('input[name|="visible_in_portal"]'),
			visible_in_public	: this.dialogContainer.find('input[name|="is_visible_public"]'),
			look_up_src			: this.dialogContainer.find('input[name|="source"]'),
      	//	required_for_closure: this.dialogContainer.find('input[name|="agentclosure"]'),
			choices				: this.dialogContainer.find('div[name|="customchoices"]'),
			date_only			: this.dialogContainer.find('input[name|="date_only"]'),
			placeholder			: this.dialogContainer.find('input[name|="customplaceholder"]'),
			visible_in_requester_portal: this.dialogContainer.find('input[name|="visible_in_requester_portal"]'),
			visible_in_agent_portal: this.dialogContainer.find('input[name|="visible_in_agent_portal"]'),
			default_value:  this.dialogContainer.find('input[name|="default_value"]'),
			required_for_create: this.dialogContainer.find('input[name|="required_for_create"]'),
			required_for_closure: this.dialogContainer.find('input[name|="required_for_closure"]'),
			displayed_to_requester: this.dialogContainer.find('input[name|="displayed_to_requester"]'),
			requester_can_edit: this.dialogContainer.find('input[name|="requester_can_edit"]'),
			displayed_to_approver: this.dialogContainer.find('input[name|="displayed_to_approver"]'),
			prepopulation_value: this.dialogContainer.find('input[name|="prepopulation_value"]'),
			attachment: {
				hint: this.dialogContainer.find('input[name|="attachment-hint"]'),
				max_files: this.dialogContainer.find('select[name|="attachment-maximum-number-of-files"]'),
				all_file_types_radio: this.dialogContainer.find('input[name="file-type-radio-option"][value="0"]'),
    			specific_file_types_radio: this.dialogContainer.find('input[name="file-type-radio-option"][value="1"]'),
				formats: this.dialogContainer.find('select[name|="attachment-accepted-file-types"]'),
				allowed_file_types: this.dialogContainer.find('input[name|="file-type-autocomplete-field"]'),
				file_types_info: this.dialogContainer.find('.attachment-file-types-info'),
				supported_files_placeholder: this.dialogContainer.find('.supported-files-placeholder'),
				attachment_file_types_error: this.dialogContainer.find('.attachment-file-types-error'),
				file_types_autocomplete: this.dialogContainer.find('#file-types-autocomplete'),
			}
		};

		this.strings = {
			untitled		  : I18n.t("js_translations.custom_fields.untitled"),
			first_choice	  : I18n.t("js_translations.custom_fields.first_choice"),
			no_choice_message : I18n.t("js_translations.custom_fields.no_choice_message"),
			confirm_delete    : I18n.t("js_translations.custom_fields.confirm_delete"),
			label_req_level3  : I18n.t("js_translations.custom_fields.label_req_level3"),
			move_here		  : I18n.t("js_translations.custom_fields.move_here"),
			attachment_placeholder : I18n.t("js_translations.custom_fields.attachment_placeholder")
		};

        this.loadedLookupFilters = {};
        this.lookupFilterEditData = {};
		this.enableVendorFieldsCheckOption = options.enableVendorFieldsCheckOption || false;
		this.enableSamFieldsCheckOption = options.enableSamFieldsCheckOption || false;
		this.is_sam_fields = options.is_sam_fields || false;
		this.is_time_entry_fields = options.is_time_entry_fields || false;
		this.is_msp_mode_enabled = options.is_msp_mode_enabled || false;
		this.is_task_fields		  = options.is_task_fields || false;
		this.editReqItems = options.editReqItems || false;
		this.enhanceNestedSectionInSR = options.enhanceNestedSectionInSR || false;
		this.moduleName = options.moduleName || null;
		this.isSharedCatalog = options.isSharedCatalog || false;
		this.searchableFieldsResultsKeyMap = options.searchableFieldsResultsKeyMap || {};
		this.canShowLookupInfoBanner = options.canShowLookupInfoBanner || false;
		this.dataSourceBannerInfo = options.dataSourceBannerInfo || {};
		this.supportArchiveFields = options.supportArchiveFields || false;
		this.isDisplayToApproverEnabled = options.isDisplayToApproverEnabled || false;
		this.trimChoiceIds = options.trimChoiceIds || false;
		this.disablePDFFieldsList = options.disablePDFFieldsList || false;
		this.nestedFieldCheck = null;
		this.dialogHidden = true;
		this.SourceField = null;
		this.nestedTree = new NestedField("");
		this.dialogBannerMap = {
			"custom_text" 		: "#text_title",
			"custom_email"		: "#text_title",
			"custom_paragraph"  : "#para_title",
			"custom_big_number" : "#number_title",
			"custom_number" 	: "#number_title",
			"custom_checkbox"   : "#checkbox_title",
			"custom_decimal"    : "#decimal_title",
			"custom_date_time"  : "#date_title",
			"custom_date"  		: "#date_title",
			"custom_url"		: "#url_title",
			"custom_url_set"	: "#url_title",
			"custom_phone_number": "#phone_number_title",
			"custom_static_rich_text": "#static_rich_text_title",
			"custom_attachment"	: "#attachment_title", 
			"custom_dropdown"	: "#dropdown_title",
			"custom_multi_select_dropdown"	: "#multi_select_dropdown_title",
			"custom_lookup_bigint"	: "#dropdown_title",
			"custom_multi_lookup"	: "#multi_select_dropdown_title",
			"custom_rich_text"	: "#rich_text_title",
			"custom_formula"	: "#formula_title",
		};
		
		this.eventNamespace = 'ITIL_DRAG_DROP_CUSTOM_FIELDS';
		this.maxChoiceValue = 0;  // This is for Vendor Custom Fields alone - Since the Choice IDs will be unique integer instead of String
		this.escape_unescape_dependent_field = options.escape_unescape_dependent_field || false;
		this.escapeDropdownChoice = options.escapeDropdownChoice || false;
		this.fieldsMaxCount = options.fieldsMaxCount;
		this.show_field_limit = options.show_field_limit;
		this.restrictDefaultFieldDropInsideDySection = options.restrictDefaultFieldDropInsideDySection || false;
		this.isDfTargetIsSection = false;
		this.customDisabledFields = options.customDisabledFields || [];
		this.isStatusFieldWithCustomChoice = null;
		this.custNestedField = null;
		this.modified = false;
		this.outdate_translation = false; //In catalog items, for any changes in field(except checkbox) we need to send this key to outdate the translation for user
		this.supportedPrePopulateFields = ["custom_text","custom_paragraph","custom_rich_text"];
		this.allowedAttachmentTypes = window.ALLOWED_ATTACHMENT_TYPES || [];
		this.isSecurityAttachmentRestrictionEnabled = this.allowedAttachmentTypes.length > 0;
		this.fieldsWithInvalidPlaceholders = this.customFieldOptions && this.customFieldOptions.fieldsWithInvalidPlaceholders || [];
		this.fieldValidationService = new FieldValidationService({
			parentElement: this.dialogContainer,
			customFieldTypeMap: this.customFieldTypeMap,
			supportedFieldTypes: options.configuredValidationSupportedFieldTypes,
			containerSelectorId: '#field-add-validation-config-react-container',
			fields: options.fields,
			customValidationPlaceholders: options.customValidationPlaceholders,
			placeholdersFieldTypeMapping: options.validationPlaceholdersFieldTypeMapping,
			maxFieldLimitWithValidation: options.maxFieldLimitWithValidation,
			moduleName: this.moduleName,
			moduleId: this.catalogItemId,
			corruptedFields: this.fieldsWithInvalidPlaceholders,
			placeholderAnchorSelector: options.placeholderAnchorSelector
		});
	};

	GenericCustomFields.prototype = {

    // To be called explicitly on the class instance, to get started
		init: function () {
			var self = this;
			
			// event namespacing
			var events = ['click', 'focusin', 'change', 'blur', 'hover', 'submit', 'mouseup', 'mousedown', 'mouseenter', 'mouseleave'];
			var nsEvent = function(e) { return e + '.' + self.eventNamespace; };
			this.nsEvents = {};
			events.forEach(function(e){ self.nsEvents[e] = nsEvent(e); });
			this.addValidators();
			this.detachEvents();
			this.attachEvents();
			this.initializeAttachmentFileTypeSettings();
			this.prepareDragDrop();
			this.checkFieldCount();
			this.checkSectionFieldCount();
			$(this.formContainer).on('hover', 'ul#vendor-custom-item-field-form li, #po-custom-item-field-form li, ul#sam-custom-item-field-form li', function() {
				self.hideDeleteIconForDefaultFields($(this));
			});
		},

		/**
		 * Updates tooltip content
		 * 
		 * @param {jQuery|HTMLElement} element - The element with tooltip (jQuery object or DOM element)
		 * @param {string} newContent - The new tooltip content to display
		 * 
		 * @example
		 * this.updateTooltipContent($archiveIcon, 'Archive this field');
		 * 
		 */
		updateTooltipContent: function(element, newContent) {
			if (!element) return;

			// Convert jQuery object to DOM element if needed
			var $element = element.jquery ? element : $(element);
			var domElement = $element[0];

			// Update modern Tippy.js tooltip if present
			if (domElement && domElement._tippy) {
				domElement._tippy.setContent(newContent);
			}
		},

		addValidators: function () {
			this.addCustomJqueryValidators();
			this.addSubmitValidator();
		},

		addCustomJqueryValidators: function () {
			var self = this;

			jQuery.validator.addMethod("nestedTree", function (value, element, param) {
				_condition = true;
				if (self.nestedFieldCheck) {
					self.nestedTree.readData(value);
					_condition = self.nestedTree.second_level;
				}
				return _condition;
			}, I18n.t("js_translations.custom_fields.errors.nested_minimum_error"));

			jQuery.validator.addMethod("uniqueNames", function (value, element, param) {
				_condition = true;
				levels = [1, 2, 3];
				if (self.nestedFieldCheck) {
					current_level = jQuery(element).data("level");
					levels.each(function (i) {
						if (current_level == i || !_condition) return;
						_condition = (jQuery("#agentlevel" + i + "label").val().fs_strip().toLowerCase() != jQuery(element).val().fs_strip().toLowerCase())
					});
				}
				return _condition;
			}, I18n.t("js_translations.custom_fields.errors.nested_same_label_error"));
		},	

		initializeAttachmentFileTypeSettings: function() {
			var self = this;
			if (!self.customFieldOptions.customAttachmentEnabled) return;
			self.initializeAttachmentSecurityInfoBannerContent();
			self.dialogContainer.find('input[name="file-type-radio-option"]').off('change.updateSecurityInfoBanner').on('change.updateSecurityInfoBanner', function() {
				self.toggleAttachmentSecurityInfoBanner();
			});
		},

		initializeAttachmentSecurityInfoBannerContent: function() {
			var infoBanner = this.dialogDOMMap.attachment.file_types_info.find('.attachment-file-types-info-text');
			if (this.isSecurityAttachmentRestrictionEnabled) {
				infoBanner.html(this.generateAttachmentSecurityHintContent(this.allowedAttachmentTypes, 4));
			}
		},

		generateAttachmentSecurityHintContent: function(allowedFileTypes, displayLimit) {
			if (!allowedFileTypes || !allowedFileTypes.length) return '';
			var displayedTypes = allowedFileTypes.slice(0, displayLimit);
			var remainingTypes = allowedFileTypes.slice(displayLimit);
			var baseHintMessage = displayedTypes.map(function(type) {
				return '<span class="truncated-text">' + escapeHtml(type) + '</span>';
			}).join(', ');

			var hintMsg = I18n.t('js_translations.custom_fields.attachment_security_hint', { baseHintMessage: baseHintMessage });
			if (remainingTypes.length > 0) {
				hintMsg += '<span class="tooltip remaining-file-types" title="' + remainingTypes.map(function(type) {
					return escapeHtml(type);
				}).join(', ') + '">+' + remainingTypes.length + '</span>';
			}
			return hintMsg;
		},

		toggleAttachmentSecurityInfoBanner: function() {
			var infoBanner = this.dialogDOMMap.attachment.file_types_info;
			var shouldShowInfoBanner = this.dialogDOMMap.attachment.all_file_types_radio.is(':checked') && this.isSecurityAttachmentRestrictionEnabled;
			infoBanner.toggleClass('hide', !shouldShowInfoBanner);
		},

		getAttachmentSelect2Value: function() {
			var selectedTypes = [];
			if (this.dialogDOMMap.attachment.allowed_file_types.data('select2')) {
				selectedTypes = this.dialogDOMMap.attachment.allowed_file_types.select2('val') || [];
			}
			return selectedTypes;
		},

		clearAttachmentFileTypeValidation: function() {
			this.dialogDOMMap.attachment.attachment_file_types_error.addClass('hide');
			this.dialogDOMMap.attachment.supported_files_placeholder.removeClass('hide');
		},

		markAttachmentInvalidFileTypes: function(invalidTypes) {
			var invalidTypeMap = {};
			invalidTypes.forEach(function(type) { invalidTypeMap[String(type).toLowerCase()] = true; });

			this.dialogContainer.find('#s2id_file-type-autocomplete-field .select2-search-choice').each(function() {
				var tagNode = jQuery(this);
				var tagValue = tagNode.find('div').text().trim().toLowerCase();
				tagNode.toggleClass('error', Boolean(invalidTypeMap[tagValue]));
			});
		},

		validateAttachmentFileTypes: function() {
			if (!this.customFieldOptions.customAttachmentEnabled) return true;
			if (this.dialogDOMMap.attachment.all_file_types_radio.is(':checked')) {
				this.dialogDOMMap.attachment.allowed_file_types.select2('val', '');
				return true;
			}
			if (!this.isSecurityAttachmentRestrictionEnabled) return true;

			var selectedTypes = this.getAttachmentSelect2Value();
			var invalidTypes = selectedTypes.filter(function(type) {
				return this.allowedAttachmentTypes.indexOf(type) === -1;
			}, this);

			if (invalidTypes.length) {
				this.markAttachmentInvalidFileTypes(invalidTypes);
				this.dialogDOMMap.attachment.attachment_file_types_error.removeClass('hide');
				this.dialogDOMMap.attachment.supported_files_placeholder.addClass('hide');
				return false;
			} else {
				this.clearAttachmentFileTypeValidation();
				return true;
			}
		},

		isThirdLevelPresent() {
			if(this.enhanceNestedSectionInSR && this.custNestedField) {
				return this.custNestedField.hasThirdLevelChoice($('#nested-column-wrap:visible #nested_column_data').data('choices') || this.custNestedField.getNestedTextareaChoicesAsObj());
			} else {
				return this.nestedTree.third_level;
			}
		},

		addSubmitValidator: function () {
			var self = this;
			this.propertiesContainer
				.on(this.nsEvents.submit, function () {
					return false;
				})
				.validate({
					submitHandler: function () {
						var field_type = self.customFieldTypeMap[self.SourceField.data('raw').type];
						var isSharedField = self.SourceField.data('raw').derived;
						if (field_type === 'custom_attachment' && !isSharedField && !self.validateAttachmentFileTypes()) {
							return false;
						}
						if((field_type === 'custom_dropdown' || field_type === 'custom_multi_select_dropdown') && !$('#dropdown-choices').is(":visible")){
						  $('#removebulkchoice').trigger('click');
						  self.dialogContainer.find('#dp-hide-bulk-edit-btn').trigger('click');
						}
						var raw = self.SourceField.data("raw");
						var isFresh = self.SourceField.data("fresh");
						var parentSection = self.SourceField.parents(".is_section");
						//validate if lookup is present then add validation accoirdingly 1 is default location selected in lookup dropdown
						if (typeof (self.dialogDOMMap.look_up_src.parent().find(":radio[value='1']").prop("checked")) !== 'undefined' && jQuery('select.data-source').val() !== '1') {
							if (!$('#condition-criteria').conditionFilter('validate')) {
								return false;
							}
						}

						var proceedWithSaveDataObj = function() {
							if (parentSection.length && !isFresh) {
								parentSection.find(".custom-field:visible").each(function(i,elem){
									if(raw.id === null){
										raw.id = ItilUtil.generateUniqueId(16,true);
									}
									if(raw.id === $(elem).data("raw").id){
										self.saveDataObj($(elem));
									}
								});
							}else{
								self.saveDataObj(self.SourceField);
							}
							self.hideDialog();
							self.displayContainer.find("ul.itil-custom-field-accordion li:last").data("fresh",null); //removing fresh attribute for fields created using button click and not by dragging
						};

						var saveBtn = self.dialogContainer.find('#Commitfieldtype');

						if (self.isFormulaField && typeof ExpressionDialogService !== 'undefined') {
							ExpressionDialogService.validateBuilderExpression(proceedWithSaveDataObj, saveBtn);
							return false;

						}
						// NOTE: once field validation supported on formula field, we can do the promise chain, for more than one async methods
						if(self.fieldValidationService.isSupported(raw)) {
							saveBtn.addClass('disabled');
							self.fieldValidationService.validateConfig
								.call(self.fieldValidationService, raw, self.moduleName, self.catalogItemId)
								.then(function() {
									// remove the corrupted list
									if(self.fieldsWithInvalidPlaceholders.includes(raw.name)) {
										var idx = self.fieldsWithInvalidPlaceholders.indexOf(raw.name);
										if (idx !== -1) {
											// mutate in-place as field re-rendered
											self.fieldsWithInvalidPlaceholders.splice(idx, 1);
										}
									}
									proceedWithSaveDataObj();
								}).catch(function() {
									// ignore the error as it handled in service
								}).finally(function() {
									saveBtn.removeClass('disabled');
								})
						} else {
							proceedWithSaveDataObj();
						}
						// Restore page scroll: Redactor modals set inline overflow on body; side-pane field save can leave it stuck.
						// Service catalog content fields use Redactor inside the custom-field side modal; clear stale body overflow after a successful Done save.
						if (self.moduleName === 'service_catalog' && field_type === 'custom_static_rich_text') {
							$(document.body).css('overflow', 'auto');
						}
					},
					rules: {
						choicelist: {
							"required": {
								depends: function (element) {
									self.dialogContainer.find("#ChoiceListValidation").val("");
									if (self.dialogContainer.find("#DropFieldChoices:visible").length) {
										choiceValues = "";
										// 'allow-empty-choices' : allow dropdown to save with empty choices, whose value will be filled later while actual rendering.
										$.each(self.dialogContainer.find("#DropFieldChoices").find("input"), function (index, item) {
										  if($(item).not('#bulk_add_button').length){
											choiceValues += ($(item).data('allow_empty_choices') ? true : item.value);
										}
										});
										return ($.trim(choiceValues) === "");
									} else {
										return false;
									}
								}
							}
						},
						customlabel: {
							"required": {
								depends: function (element) {
									return (self.dialogContainer.find("#FieldLabels").css("display") != "none")
								}
							}
						}, // customlabel_in_portal: {
						//   "required":{
						//     depends: function(element){ return (self.dialogContainer.find("#FieldLabels").css("display") != "none") }
						//   }
						// },
						agentlabel: {
							"required": {
								depends: function (element) {
									return (self.dialogContainer.find("#NestedFieldLabels").css("display") != "none")
								}
							},
							"uniqueNames": true
						},
						agentlevel2label: {
							"required": {
								depends: function (element) {
									return (self.dialogContainer.find("#NestedFieldLabels").css("display") != "none")
								}
							},
							"uniqueNames": true
						},
						agentlevel3label: {
							"required": {
								depends: function (element) {
									return (self.dialogContainer.find("#NestedFieldLabels").css("display") != "none") && self.isThirdLevelPresent();
								}
							},
							"uniqueNames": true
						},
						nestedTextarea: {
							"required": {
								depends: function (element) {
									return (self.dialogContainer.find("#NestedFieldLabels").css("display") != "none")
								}
							},
							"nestedTree": true
						}
					},

					messages: {
						choicelist: self.strings.no_choice_message,
						agentlevel3label: {
							required: self.strings.label_req_level3
						},
						customerslevel3label: {
							required: self.strings.label_req_level3
						}
					},
					onkeyup: false,
					onclick: false
				});
		},

		detachEvents: function () {
			this.dialogContainer.find("#nestedTextarea").off(this.nsEvents.focusin);
			this.dialogContainer.find("#nestedDoneEdit").off(this.nsEvents.click);
			this.dialogContainer.find("#nest-category").off(this.nsEvents.change);
			this.dialogContainer.find("#nest-subcategory").off(this.nsEvents.change);
			this.dialogContainer.find("#nested-edit-button").off(this.nsEvents.click);
			this.dialogContainer.find("#DropFieldChoices").off(this.nsEvents.click);
			this.dialogContainer.off(this.nsEvents.click, "#addchoice");
			this.dialogContainer.find(".ficon-close1, #cancel-button").off(this.nsEvents.click);
			this.displayContainer.off(this.nsEvents.click, "li.custom_field");
			this.dialogContainer.find("input").off(this.nsEvents.change);

			this.formContainer.find('.itil-custom-field-accordion').off(this.nsEvents.click);
			this.formContainer.find('.itil-custom-field-accordion').off("select2-selecting , select2-removing");
			this.formContainer.find("#custom_fields").off(this.nsEvents.click);
            this.formContainer.find("#custom_fields").off(this.nsEvents.mousedown + ' ' + this.nsEvents.mouseup);

            this.propertiesContainer.off(this.nsEvents.submit);
			$(document).off(this.nsEvents.mouseup);

			this.dialogContainer.find("#DropFieldChoices").off(this.nsEvents.click, '.deleteChoice');
			this.dialogContainer.off(this.nsEvents.click, "#addchoice");
			if(this.openFieldPropsInASlider) {
				this.dialogContainer.find('input[name="customlabel"], input#agentlevel1label').off('keyup');
			}
		},
		dropAddChoices: function (choice, filteredCacheChoices, bulkAdd) {
			var self = this;
			// Santize input choice inorder to fix xss attack
			var inputEle = DOMPurify.sanitize(choice || jQuery('#addchoice').siblings("input").val());
			var filteredChoices = filteredCacheChoices || self.getChoiceValues();
			
			//to avoid dynamic section breakage(it happens if use non breaking space in the choice)
			inputEle = inputEle.replace(/\s/g, ' ');

			if(!(filteredChoices[inputEle])) {
				if(!bulkAdd){
					self.dialogContainer.find("#dropdown-choice-duplicate").hide();
				}
				// For Vendor Fields, change the id for the choices constructed
				if(self.trimChoiceIds) {
					self.addChoiceinDialog({
						"value": inputEle,
						"id": ++self.maxChoiceValue,
						"position": 1,
					}, false);
				}
				else if(self.blockChoiceIdGeneration){
				// for catalog items- normal dropdowns- new choices will not have ids. Id for new choices will be genrated in backend(formserv)
				self.addChoiceinDialog({
					"value": inputEle,
					"position": 1
				}, false);
			}
			else {
				self.addChoiceinDialog({
					"value": inputEle,
					"id": inputEle + "_0",
					"position": 1
				}, false);
			}
			jQuery('#addchoice').siblings("input").val('');
			if(!bulkAdd){
				self.saveAllChoices();
				if(!self.openFieldPropsInASlider) {
					$([document.documentElement, document.body]).animate({
						scrollTop: $(".ui-dialog-form").offset().top - 200
					}, 200);
				}
			}

			if(self.isStatusFieldWithCustomChoice){
				var lastChoiceElement = $('.toggle_status_field').last();
				var choicesParent = $('.customchoices.ui-sortable');

				lastChoiceElement.itoggle({
					checkedLabel: "On",
					uncheckedLabel: "Off"
				});
				$(lastChoiceElement).parent().siblings('input').focus();
				choicesParent.scrollTop(choicesParent[0].scrollHeight);
			}
		} else {
			error_msg = bulkAdd ? I18n.t('js_translations.catalog.items.bulk_add_duplicate_choices') : I18n.t('js_translations.catalog.items.duplicate_choice');
			self.dialogContainer.find("#dropdown-choice-duplicate").text(error_msg).show();
		}			
	 },
		handleSpecialChar: function(value){
			return value.replace(/[!"#$%&'()*+,\\./:;<=>?@[\]^`{|}~]/g, '\\$&');
		},
		closePrefillPlaceholderDialog: function () {
			if (this.prefillPlaceholderDialog.length && this.prefillPlaceholderDialog.is(':visible')) {
				this.prefillPlaceholderDialog.hide();
			}
		},
		attachEvents: function () {
			var self = this;
			
			$(document).on('click', "#insert-prefill-field-placeholder-trigger", function (e) {
				e.preventDefault();
				active_email_body = self.dialogDOMMap.prepopulation_value;
    
				self.prefillPlaceholderDialog.show();
			});

			$('#prefill-field-placeholder-close').on('click', function(ev) {
				ev.preventDefault();
				self.closePrefillPlaceholderDialog();
			});

			$('#prefill-field-placeholder-dialog').on('click', '.placeholder-list button, .placeholder-list a.ph-btn', function (ev) {
				ev.preventDefault();
				var placeholderText = $(this).data("placeholder");

				if (placeholderText) {
					var activeInput = $("#prefill-field-placeholder-container .insert-placeholder-target");
					if (activeInput.length) {
						activeInput.val(placeholderText);
						activeInput.trigger("change");
					}

					self.closePrefillPlaceholderDialog();
				}
			});


			// Map any document related actions here
			jQuery(document).keyup(function (e) {
				if (e.keyCode === ItilUtil.KEYS.ESC) {
					 if(jQuery('input[value="custom_static_rich_text"]').length > 0){
					 	jQuery('#Commitfieldtype').removeClass('disabled');
					 }
					self.dialogContainer.find("#cancel-button").trigger(self.nsEvents.click);
				} // Capturing ESC keypress event to make dialog hide after it becomes open
			});

			jQuery(document).on('keydown', '.filter-autosuggest', function (event) {
				if (event.keyCode === 13) {
					event.preventDefault();
				}
			});
			// Init for Dropdown textarea
			this.dialogContainer.find("#nestedTextarea").bind(this.nsEvents.focusin, function (ev) { $(this).prop("rows", 18); }).tabby();

			this.dialogContainer.find("#nestedDoneEdit").on(this.nsEvents.click, function (ev) {
				ev.preventDefault();
				self.nestedTree.readData(self.dialogContainer.find('#nestedTextarea').val());
				self.dialogContainer.find("#nestedTextarea").trigger(self.nsEvents.blur);
				self.dialogContainer.find("#nest-category").html(self.nestedTree.getCategory()).trigger(self.nsEvents.change);
				self.dialogContainer.find("#nested-selectboxes").find('select').select2('destroy');
				setTimeout(self.hideNestedTextarea(self.dialogContainer), 200);
			});

			this.dialogContainer.find("#nest-category").on(this.nsEvents.change, function (ev) {
				self.dialogContainer.find("#nest-subcategory").html(self.nestedTree.getSubcategory($(this).children('option:selected').text())).trigger(self.nsEvents.change);
			});

			this.dialogContainer.find("#nest-subcategory").on(this.nsEvents.change, function (ev) {
				var html = self.nestedTree.getItems(self.dialogContainer.find("#nest-category option:selected").text(), $(this).children("option:selected").text()); 
				self.dialogContainer.find("#nest-item").html(html);
			});

			this.dialogContainer.find("#nested-edit-button").on(this.nsEvents.click,function (ev) {
				ev.preventDefault();
				self.showNestedTextarea(self.dialogContainer);
			});

			this.dialogContainer.find("#DropFieldChoices").on(this.nsEvents.click, '.deleteChoice', function () { 
				var fieldsetEle = $(this).parents("fieldset");
				if (fieldsetEle.siblings(":visible").length !== 0) {
					fieldsetEle.hide();
					if(self.isStatusFieldWithCustomChoice) {
						//if duplicate choice is added and then tried to remove, it will be hiding in dom, because of that still duplicate err is thrown
						if($(this).siblings('input').attr('new-choice')){
							fieldsetEle.remove();
						}
					}
					self.saveAllChoices();
				}
			});

			this.dialogContainer.on(this.nsEvents.click, "#addchoice, #bottom-level-addchoice", function (e) {
				if ($(e.currentTarget).hasClass("disabled")) {
					e.preventDefault();
					return;
				}
				self.dialogContainer.find("#choice-reached-maxlength").hide();
				self.dropAddChoices();		
		    });

		     this.dialogContainer.on(this.nsEvents.click, "#addbulkchoice, #removebulkchoice", function (e) {
                e.preventDefault();
                FORM_FIELD_UTILS.toggleBulkDropdown("#dropdown-choices");
            });
			this.dialogContainer.on(this.nsEvents.click, "#dp-bulk-edit-btn", function (e) {
				var bulkInlineEditorEl = self.dialogContainer.find('.bulk-textarea');
				var sourceData = $.extend(true, {}, $(self.SourceField).data("raw"));
				sourceData.choices = self.getAllChoices(self.dialogDOMMap.choices);
				if (!bulkInlineEditorEl.find('#bulkDropdownInlineEditor').length) {
					bulkInlineEditorEl.append(JST['itil/custom-form/template/bulk_inline_editor_dropdown']({ choices: sourceData.choices }));
				} else {
					function onEditorInsert() {
						var htmlData = CustomNestedField.prototype.prePopulateDropdownChoicesInEditor(sourceData.choices);
						agentEditorFroalaInstance.prePopulateData(htmlData);
					}
					onEditorInsert.call(this);
				}
				FORM_FIELD_UTILS.toggleBulkDropdown("#dropdown-choices");
				self.toggleInlineFroalaEditor();
			});
			this.dialogContainer.on(this.nsEvents.click, "#dp-hide-bulk-edit-btn", function (e) {
				FORM_FIELD_UTILS.toggleBulkDropdown("#dropdown-choices");
				self.toggleInlineFroalaEditor();
			});
			this.dialogContainer.on(this.nsEvents.click, "#dp-add-choices-btn", function (e) {

				var childNodes = jQuery('#bulkDropdownInlineEditor .fr-wrapper .fr-element')[0].childNodes;
				var sourceData = $.extend(true, {}, $(self.SourceField).data("raw"));

				function createOptionCb(existingChoice, textContent, node) {
					var isExisting = existingChoice && existingChoice.id;

					var option = {
						value: textContent,
						position: isExisting ? existingChoice.position : 1,
						dependent_ids: isExisting ? existingChoice.dependent_ids : {}
					};

					if (isExisting) {
						option.id = existingChoice.id;
					} else if (self.trimChoiceIds) {
						// For task fields, assign the id for the choices constructed
						option.id = node.getAttribute('data-new') == 'false' ? node.getAttribute('id') : ++self.maxChoiceValue;
					}

					return option;
				};
				var choicesObj = CustomNestedField.prototype.parseEditorContentToDropdownStructure(childNodes, sourceData.choices, createOptionCb);

				var aggregatedChoices = CustomNestedField.prototype.deepMergeNestedFields(sourceData.choices, choicesObj);
				
				self.dialogContainer.find(".customchoices").find('fieldset').remove()
				
				aggregatedChoices.each(function (item) {
					self.addChoiceinDialog(item, false, self.dialogDOMMap.choices, sourceData, true);
				});

				FORM_FIELD_UTILS.toggleBulkDropdown("#dropdown-choices");
				self.toggleInlineFroalaEditor();
			});
			this.dialogContainer.on(this.nsEvents.click, "#same-as-agent" ,function (e) {
				var req_codn = jQuery("#req-condition-criteria");
				this.checked ? req_codn.hide() : req_codn.show();
				// clear req filter rows
				req_codn.find('.remove-filter-row').trigger('click');
			});
        
			  this.dialogContainer.on(this.nsEvents.click, "#bulk_add_button", function (e) {
           		e.preventDefault();
				self.dialogContainer.find("#choice-reached-maxlength").hide();
				choices = jQuery('#bulk-add').val().split('\n');
				if(choices.length){
					var sourceData = $(self.SourceField).data("raw");
					var cachedChoices = sourceData.cachedChoices;
					self.dialogContainer.find("#dropdown-choice-duplicate").hide();
					choices.uniq().each(function (choice) {
						if(self.customFieldOptions.restrictChoiceLength && choice.length > 255) {
							self.dialogContainer.find("#choice-reached-maxlength").show();
							return;
						}
						self.dropAddChoices(choice, cachedChoices, true);
			     	});
				}
				jQuery('#bulk-add').val('');
				jQuery('#removebulkchoice').trigger('click');
				self.dialogContainer.find(".bulk-add-warning-info").addClass('hide');
				choices.length && self.saveAllChoices();
				$([document.documentElement, document.body]).animate({
					scrollTop: $(".ui-dialog-form").offset().top - 200
				}, 200);
			});

			FORM_FIELD_UTILS.addBulkChoicePasteEvent(this.dialogContainer);

			this.dialogContainer.find(".ficon-close1, #cancel-button").on(this.nsEvents.click, function (e) {
				var field_type = self.customFieldTypeMap[self.SourceField.data('raw').type];
				self.modified = false;
				if ($(self.SourceField).data("fresh")) {
					$(self.SourceField).remove();
					self.checkSectionFieldCount();
					self.SourceField = null;
				}
				var sourceData = $(self.SourceField).data("raw");
				if(sourceData && sourceData.cachedChoices){
					delete sourceData.cachedChoices;
				}
				self.dialogContainer.find(".bulk-add-warning-info").addClass('hide');
				if (!self.nestedFieldCheck && (field_type === 'custom_dropdown' || field_type === 'custom_multi_select_dropdown') && !self.dialogContainer.find('#dropdown-choices').is(":visible")) {
					self.dialogContainer.find('.bulk-textarea').find('.bulkDropdownInlineEditor').remove();
					FORM_FIELD_UTILS.toggleBulkDropdown("#dropdown-choices");
					self.toggleInlineFroalaEditor();
				}
				self.hideDialog();
			});

			this.dialogContainer.find(".lookup-wrapper input:radio").on('change', function (e) {
			 	self.changeLookup(self.dialogContainer, this);
			 });

			// dialogContainer.find("#nestedConfig").find("input:checkbox").bind(change, function(e){ innerLevelExpand(this); });

			this.displayContainer.on("mouseover",".section_wrapper", function(e){
				var parent_field = jQuery(this).parents("li.custom-field");
				parent_field.addClass("removeHover");
				parent_field.find('.options-wrapper').first().addClass("hide");
				if(jQuery('#srcustom_fields_container').length > 0) {
					self.disableSectionDelete(jQuery(this));
				}
			});

			this.displayContainer.on("mouseout",".section_wrapper", function(e){
				var parent_field = jQuery(this).parents("li.custom-field");
				parent_field.removeClass("removeHover");
				parent_field.find('.options-wrapper').first().removeClass("hide");
			});

			this.displayContainer.on(this.nsEvents.click, "li.custom-field", function (e) {
				if(jQuery(this).hasClass("removeHover") || jQuery(this).hasClass("childDrag"))
					{ return false; }
				if(jQuery(e.target).parents(".wrap_sec").length){
					e.stopPropagation();
				}
				var workspaceBannerInfo = jQuery('.newCustomFieldsDialog .field-prop-banner');
				if(workspaceBannerInfo && jQuery(this).data('fieldName') === 'workspace_id') {
					workspaceBannerInfo.removeClass('hide');
				} else {
					workspaceBannerInfo.addClass('hide');
				}
				self.showFieldDialog($(this));
			});

			if (jQuery.browser.msie) {
				jQuery(".ui-custom-form li").on(this.nsEvents.mouseenter + ' ' + this.nsEvents.mouseleave,
					function () { jQuery(this).addClass("hover"); }, 
					function () { jQuery(this).removeClass("hover"); }
				);	
			}
			if(self.moduleName === 'service_catalog') {
				this.dialogContainer.find('input, select').on('keyup change', function () {
					self.modified = true;
				})
				this.dialogContainer.on('keyup change', 'input[name="formula-hint"], .expr-content [contenteditable="true"]', function () {
					self.modified = true;
				});
				var outdatedTranslation = $('#outdate_translation');
				if(outdatedTranslation.length) {
					//event captures other than content field(eg. text field, dropdown field, dependent field)
					this.dialogContainer.on('keyup change', 'input:not([type="checkbox"]), textarea', function (event) {
						self.outdate_translation = true;
					});
					
					//event captures for content field redactor and froala editor in bulk add/edit in dropdown etc..
					$('#NewCustomFieldsDialog').on('keyup', '#bulkDropdownInlineEditor, .dialog-panel .redactor_editor', function(){
						self.outdate_translation = true;
					});
				}
			}

			this.dialogContainer.find("input").on(this.nsEvents.change, function () {
				var sourceData = $.extend(true, {}, $(self.SourceField).data("raw"));
				switch (this.name) {
				case 'choice':
					sourceData.choices = self.getAllChoices(self.dialogDOMMap.choices);
					break;
				case 'source':
					sourceData.choices = self.getAllChoices(self.dialogDOMMap.choices);
					break;
				case 'pdf':
					sourceData.field_options.pdf = jQuery(this).prop("checked");
					break;
				case 'visible_in_portal':
					sourceData.field_options.visible_in_portal = jQuery(this).prop("checked");
					break;
				case 'visible_in_requester_portal':
				    sourceData.field_options.visible_in_portal = jQuery(this).prop("checked");
					break;
				case 'visible_in_agent_portal':
				    sourceData.field_options.visible_in_agent_portal = jQuery(this).prop("checked");
					break;
				case 'visible_in_public':
					sourceData.field_options.visible_in_public = jQuery(this).prop("checked");
					break;
				case 'date_only':
					sourceData.field_options.date_only = jQuery(this).prop("checked");
					break;
				case 'default_value':
					sourceData.field_options.default_value = jQuery(this).prop("checked");
					break;
				case 'required_for_create':
				    sourceData.field_options.required_for_create = jQuery(this).prop("checked");
					break;
				case 'required_for_closure':
				    sourceData.field_options.required_for_closure = jQuery(this).prop("checked");
					break;
				case 'prepopulation_value':
						sourceData.field_options.prepopulation_value = jQuery(this).val();
						break;
				case 'displayed_to_requester':
					var isChecked = jQuery(this).prop('checked');
					sourceData.field_options.displayed_to_requester = isChecked;
					self.dialogDOMMap.requester_can_edit.prop('disabled', !isChecked);
					if(!isChecked) self.dialogDOMMap.requester_can_edit.prop('checked', false);
					break;
				case 'requester_can_edit':
					sourceData.field_options.requester_can_edit = jQuery(this).prop("checked");
					break;
				case 'displayed_to_approver':
					sourceData.field_options.displayed_to_approver = jQuery(this).prop("checked");
					break;
				}
				self.setAction(sourceData, "edit");
			});

			if (this.openFieldPropsInASlider) {
				var fieldLabel, fieldType, fieldTitle;
				this.dialogContainer.find('input[name="customlabel"], input#agentlevel1label').on('keyup', function () {
					fieldLabel = jQuery.trim(this.value);
					fieldType = self.isFormulaField ? "custom_formula" : self.customFieldTypeMap[self.SourceField.data('raw').type];
					fieldTitle = self.nestedFieldCheck ? self.dialogContainer.find("#dependent_title") : self.dialogContainer.find(self.dialogBannerMap[fieldType]);
					if(fieldTitle.length) {
						fieldTitle.find('.cf_heading_label').text(fieldLabel);
					}
				});

				this.dialogContainer.off('animationend').on('animationend', () => {
					this.dialogContainer.find("#FieldLabels input:first,#NestedFieldLabels input:first").trigger("focus").select();
				});
			}

            this.formContainer.find('.itil-custom-field-accordion').children('li').hide();
			this.formContainer.find('.itil-custom-field-accordion').last().children('li').show();
			this.formContainer.find('.itil-custom-field-accordion').last().prev().children().html('-');

			this.formContainer.find('.itil-custom-field-accordion').on(this.nsEvents.click, "li .delete-field:not('.disabled')", function (event, showConfirm) {
				event.stopPropagation();
				var parentLI = $(this).closest("li.custom-field");
				if(parentLI.data("empty_id")){
					self.deleteFieldHandler(parentLI);
				}else{
					if(showConfirm === undefined)
						if(self.customFieldOptions.customAttachmentEnabled && parentLI.hasClass('attachment')) {
							ItilUtil.showFDPrompt(jQuery("#attachment-delete-confirm"));
						} else {
							ItilUtil.showFDPrompt(jQuery("#delete_confirm"));
						}
 					self.deleteField(parentLI);
				}
			});
			this.formContainer.find('.itil-custom-field-accordion').on(this.nsEvents.click, "li .archive-field:not('.disabled')", function (event, showConfirm) {
				event.stopPropagation();
				var parentLI = $(this).closest("li.custom-field");
				var sourceData = parentLI.data("raw");
				var isUnarchiveIconVisible = parentLI.find('> .archive-field i.ficon-reload').length;
				if (isUnarchiveIconVisible) {
					self.unarchiveField(sourceData, parentLI);
					//returning because while unarhive need not to show prompt
					return;
				}
				if(self.customFieldOptions.customAttachmentEnabled && parentLI.hasClass('attachment')) {
					ItilUtil.showFDPrompt(jQuery("#attachment-archival-confirm"));
				} else {
					ItilUtil.showFDPrompt(jQuery("#confirm-field-archival"));
				}
				//archive prompt submit handler
				self.archiveFieldHandler(parentLI, sourceData);
			});

			this.formContainer.find('.itil-custom-field-accordion').on(this.nsEvents.click, "li .delete-section:not('.disabled')", function (event) {
				event.stopPropagation();
				var sectionDiv = $(this).parents(".wrap_sec");
				if(sectionDiv.find(".custom-field:visible").length){
					ItilUtil.showFDPrompt(jQuery("#delete_section_confirm"));
					self.deleteSection(sectionDiv);
				}else{
					self.sectionDeletion(sectionDiv);
				}
				// CHECK FOR ISSECTION CLASS AND REMOVE IF NO SECTION
				// CHECK FOR STUFFED CLASS AND REMOVE
			});

			this.formContainer.find('.itil-custom-field-accordion').on(this.nsEvents.mouseenter + ' ' + this.nsEvents.mouseleave, "li ul.section_body li.section_field", function (event) {
				if(jQuery('#srcustom_fields_container').length > 0) {
					$(this).find('.delete_wrapper, .archive-icon-wrapper').css('display', event.type === "mouseenter"? 'block' : '');
				}
			});

			// Delegate on click event for field type elements in the bar
			this.formContainer
				.find("#custom_fields")
				.on(this.nsEvents.click, 'li', function () {
					const $el = $(this);
					if ($el.hasClass('ui-sortable-helper') &&  $el.parent().hasClass('sort-started')) return;

					const data = {
						type: $el.data('type'),
						fieldType: $el.data('fieldType')
					};
					self.handleFieldClick(self, data);
				});

			this.formContainer.find('.itil-custom-field-accordion').on(this.nsEvents.click,"li.custom-field .add_section",function(ev,isCodeTriggered){
				ev.stopPropagation();
				var newSectionOptions = {}
				var parentField = $(this).parent("li.dropdown.custom-field");
				var sourceData = parentField.data("raw");
				parentField.find(".sr_sect_line").show()
				newSectionOptions.raw_data = sourceData;
				newSectionOptions.hide_delete_btn = self.customFieldOptions.hideDeleteButtonInCustomizer || false;
				newSectionOptions.raw_data.field_options.isSection = "true";
				var newSectionTemplate = HBSUtils.getTemplate('custom_field_customizer/new_section');
				var newSection = $(newSectionTemplate(newSectionOptions));
				parentField.append(newSection);
				if(!isCodeTriggered)
					newSection.find(".section_select").focus();
				parentField.addClass("is_section");
				parentField.data("isSection", true);
				parentField.find("> .delete-field").addClass("disabled").twipsy("hide").attr('title', "This field can't be deleted as it has Dynamic Sections configured").twipsy('fixTitle');

				//section Archive or restore or disabled archive icon handling in initialization
				if(self.supportSharedFields) {
					self.sectionFieldHandlingInInitialization(sourceData, parentField);
				};

				if(jQuery(".is_section").length >= 5){
					self.displayContainer.find("> ul > li:not('.is_section') .add_section").addClass("disabledButton");
				}
				var $sortable = (self.displayContainer.children("ul").length > 0) ? self.displayContainer.find("> ul:last") : self.displayContainer;
				var $sortableSection = $sortable.find(".section_body");
				$sortableSection.smoothSort({
					revert: true,
					distance: 25,
					cancel:".noSRSort",
					items: 'li.ui-draggable,li.custom-field, li:not(".is_section"):not(".select2-search-field")',
					start: function (ev, ui) {
						var eleText = ui.item.data('raw').label;
						var placeholder = $sortableSection.find('.ui-sortable-placeholder');
						ui.item.parents(".is_section").addClass("childDrag");
						$("body").addClass("disabled_popover");
						setTimeout(function () {
							$(".twipsy.fade").removeClass("in").hide();
						}, 500);
						if (eleText == null || eleText === '') {
							eleText = self.strings.move_here;
						}
						placeholder.addClass("child-drag formServeSortPlaceholder");
						placeholder.html('<div class="ui-dragging-text child-drag">'+((eleText.length > 23) ? eleText.substr(0,21)+".." : eleText)+'</div>');
						if(!self.dialogHidden){
							self.SourceField.data("fresh") == true ? jQuery("#Commitfieldtype").trigger("click") : jQuery("#cancel-button").trigger("click");
			 			}
						ui.item.data("sort",{
							uiItemParent : ui.item.parent(),
							dropdownParent : ui.item.parents(".is_section"),
							prevPosition : ui.item.index(),
							shiftKeyPressed : ev.shiftKey
						});
					},
					receive: function(ev, ui){
						var dataRaw = ui.item.data("raw");
						var elemDuplicationCount = 0;
						var dataSort = ui.item.data("sort");
						var parentSect =ui.item.parent('.section_body');
						var targetIsSection = parentSect.length ? true : false;
						var sameDropdownCheck = ui.item.parents(".is_section").is(dataSort.dropdownParent);
						var dupCondition;
						if(targetIsSection && !sameDropdownCheck){
							$(ui.sender).sortable('cancel');
						}else if(sameDropdownCheck){
							parentSect.find(".custom-field:visible").each(function(i,elem){
								dupCondition = dataRaw.id ? (dataRaw.id === $(elem).data("raw").id) : (dataRaw === $(elem).data("raw"))
								if(dupCondition){
									elemDuplicationCount++;
								}
							});
							if(elemDuplicationCount > 1){
								//field duplication in case of copied fields
								ItilUtil.createConfirmModal({
									title: "Oops!",
									content: "<p>"+I18n.t("js_translations.dynamic_section.field_available")+"</p>",
									submit_label: I18n.t("js_translations.dynamic_section.ok"),
									classes: "dynamic_sections_alert modal-medium"
								});
								$(ui.sender).sortable('cancel');
							}
						}
					},
					change: function(ev, ui) {
						if(self.isDfTargetIsSection) { return; };
						$(".section_drag_wrapper").addClass("hide");
						$(".is_section").removeClass("section_drop_restrict");
						var dataSort = ui.item.data("sort");
						if (dataSort){
							var placeholder = $(".ui-sortable-placeholder:visible");
							var parentSect =placeholder.parent('.section_body');
							var targetIsSection = parentSect.length ? true : false;
							var parentDD = placeholder.parents(".is_section");
							var parentSectionIsArchived = parentDD.hasClass('noSRSort');
							var elemIsSect = ui.item.hasClass('is_section');
							var sameDropdownCheck = parentDD.is(dataSort.dropdownParent);
							placeholder.find("span").remove();
							if(elemIsSect && targetIsSection){
								parentSect.parents(".wrap_sec").find(".section_drag_wrapper").removeClass("hide");
							}
							if(dataSort.dropdownParent && targetIsSection && !sameDropdownCheck){
								parentSect.parents(".wrap_sec").find(".section_drag_wrapper").removeClass("hide");
								placeholder.append("<span class='section_placeholder_warning"+ (placeholder.prevAll("li").length? "" : " place_down")+"' >"+ I18n.t("js_translations.dynamic_section.section_field_dup_msg") + "</span>");
								parentDD.addClass("section_drop_restrict");
							} else if(parentSectionIsArchived) {
								//Showing warning message while dropping a field inside archived section field
								var dropFieldInsideSectionArchivedError = "<span class='section_placeholder_warning"+ (placeholder.prevAll("li").length? "" : " place_down")+"' >"+ I18n.t('js_translations.dynamic_section.section_archived_error') + "</span>";
								placeholder.append(dropFieldInsideSectionArchivedError);
								parentDD.addClass("section_drop_restrict");
							}
						}
						self.checkSectionFieldCount(); // update ui while dragging in-progress
					},
					stop: function (ev, ui) {
						//prevent dropping a field inside archived section field
						self.handleSortRestrictInSectionForArchived(ui, $sortable);
						self.sortCallBack && self.sortCallBack();
						// Reset EOF asset & software dynamic section field, when drag and droppped as first field
						if(ui.item.next().hasClass('eof-default-mandatory-field')) {
							var dataSort = ui.item.data("sort");
							self.insertAtSectionIndex(dataSort.uiItemParent,ui.item,dataSort.prevPosition);
							ui.item.remove();
							self.checkSectionFieldCount();
							return;
						}
						ui.item.addClass('catalog-field-highlight');
						$('.twipsy').remove();
						self.dragdropsection(ev, ui);//handles logic for copy/move of fields inside and outside section.some logic handled in receive callback also
						$("body").removeClass("disabled_popover");
						$(".section_drag_wrapper").addClass("hide");
						$(".is_section").removeClass("section_drop_restrict");
						if (ui.item.data("fresh")) {
							type = ui.item.data('type');
							field_type = ui.item.data('fieldType');
							if (type) {
								var newOptions = $.extend(true, {}, self.customFieldOptions);
								newOptions.container = ui.item;
								newOptions.return_element = true;
								newOptions.replace_container = true;
								var created = generic_form_builder.init_cf(self.getFreshField(type, field_type, 1), self.customFieldTypeMap, newOptions, "");
								self.showFieldDialog(created);
								self.formContainer.trigger('newField', created);
							}
						} else { // simple fields sort action
							setTimeout(function(){self.checkSectionFieldCount()},0); // update ui while dragging stops
						}
						setTimeout(function () { ui.item.removeClass('catalog-field-highlight hideOpts'); }, 2000);
					}
				});
				
				var $sortableSelector =  'ul.itil-custom-field-accordion'
				var $sortableSectionSelector = 'ul.itil-custom-field-accordion .section_body';
				$sortable.sortable('option', 'connectWith', "" + $sortableSelector + "," + $sortableSectionSelector);
				var newSectionBody = parentField.find(".section_wrapper .section_body:last");
				newSectionBody.sortable('option', 'connectWith', "" + $sortableSelector + "," + $sortableSectionSelector);

				// DISABLE APPROPRIATE OPTIONS IN THE NEW SECTION
				var siblingSections = parentField.find(".section_wrapper .section_select:not(:last)");
				parentField.find(".wrap_sec:visible:first").find(".sr_sect_up").show();
				var _self = $(this);
				if(siblingSections.length){
					$.each(siblingSections, function(index,sSec){
						var selectVals= $(sSec).data('select2') ? $(sSec).select2("val") : $(sSec).val();
						if(selectVals !== null){
							$.each(selectVals,function(ind,opt){
								opt = self.handleSpecialChar(opt);
								_self.parents("li.dropdown.custom-field").find(".section_wrapper:last select option[value='"+ opt +"']").addClass("select2-selected");
							});
						}
					});
				}
				self.checkSectionFieldCount();
			});

			this.formContainer.find('.itil-custom-field-accordion').on("select2-selecting select2-removing",".section_choices select",function(ev){
				var parentElem = $(this).parents("li.custom-field");
				var allDropdowns = parentElem.find('.section_choices select');
				var evType = ev.type;
				setTimeout(function(){
					jQuery(".select2-container").removeClass("select2-container-active");
				  },50);
				var requiredOption = self.handleSpecialChar(ev.val);
				if(evType === "select2-selecting"){
					allDropdowns.find("option[value='"+requiredOption+"']").addClass("disabled_choice select2-selected");
				}
				else if(evType === "select2-removing"){
					allDropdowns.find("option[value='"+requiredOption+"']").removeClass("disabled_choice select2-selected");
				}
			});

			this.formContainer.find("#custom_fields").on(this.nsEvents.mousedown + ' ' + this.nsEvents.mouseup, "> div", function () {
				$(this).addClass("is_dragged");
			});

			$(document).on(this.nsEvents.mouseup, function () {
				//$("#custom_fields > div").removeClass("is_dragged");
				self.formContainer.find("#custom_fields > div").removeClass("is_dragged");
			});
		},

		handleSortRestrictInSectionForArchived(ui, $sortable) {
			var isSectionField = ui.item.parents('li.is_section');
			if(isSectionField.length) {
				var archiveOrUnarchiveIconEl = isSectionField.find('> .archive-icon-wrapper');
				if(isSectionField.hasClass('noSRSort')) {
					$sortable.sortable('cancel');
				} else if(!archiveOrUnarchiveIconEl.hasClass('disabled')){
					//If all the child fields are archived, we will enable the parent section field icon,
					//incase if use drag and drop a field inside section field, parent section field should be disabled to restrict archive it
					archiveOrUnarchiveIconEl.addClass('disabled');
					this.updateTooltipContent(archiveOrUnarchiveIconEl, I18n.t('js_translations.catalog.items.archive_field_warning'));
				}
			}
		},

		dragdropsection: function(ev, ui){
			var self = this;
			var dataSort = ui.item.data("sort");
			var dataRaw = ui.item.data("raw");
			dataSort.dropdownParent.removeClass("childDrag");
			var targetIsSection = ui.item.parent('.section_body').length ? true : false;
			var sameDropdownCheck = ui.item.parents(".is_section").is(dataSort.dropdownParent);
			var sameSectionCheck = ui.item.parent().is(dataSort.uiItemParent);

			if(targetIsSection){ //Drag and drop a field inside a section
				ui.item.addClass('section_field');
				if(!ui.item.hasClass("tooltip")){
					ui.item.attr("title",I18n.t("js_translations.dynamic_section.shift_msg"));
					ui.item.addClass("tooltip");
				}
				if(sameDropdownCheck && !sameSectionCheck && dataSort.shiftKeyPressed){
					// Copy field
					setTimeout(function(){
						self.insertAtSectionIndex(dataSort.uiItemParent,ui.item,dataSort.prevPosition);
					},0);
				}
			}
			else{//drag a section field outside section
				$("#move_out_section_confirm").trigger("click");
				$(document).off(".section_out_events");
				$(document).on("click.section_out_events","#confirmMoveSectionModal-cancel,#confirmMoveSectionModal .close",function(e){
					self.insertAtSectionIndex(dataSort.uiItemParent,ui.item,dataSort.prevPosition);
					ui.item.remove();
					self.checkSectionFieldCount();
				});

				$(document).on("click.section_out_events","#confirmMoveSectionModal-submit",function(e){
					var dupCondition;
					dataSort.dropdownParent.find(".custom-field").each(function(i,elem){
						dupCondition = dataRaw.id ? (dataRaw.id === $(elem).data("raw").id) : (dataRaw === $(elem).data("raw"))
						if(dupCondition){
							$(elem).remove();
						}
					});
					dataRaw.parent_id = null;
					dataSort.dropdownParent = null;
					ui.item.removeClass('section_field tooltip');
					ui.item.removeAttr("data-original-title");
					self.checkSectionFieldCount();
				});
				}
		},
		sectionFieldHandlingInInitialization: function (sourceData, parentField) {
			var sectionArchived = sourceData.field_options.archived === 'true';
			var allSubFieldsAreArchived = sourceData.fields.every(field => field.field_options.archived === 'true');
			var archiveUnarchiveIconEl = parentField.find("> .archive-field");

			//If section field and all the fields inside section are archived , enable the restore icon in the section header
			if (allSubFieldsAreArchived && sectionArchived) {
				this.updateTooltipContent(archiveUnarchiveIconEl, I18n.t('js_translations.common.restore'));
			}
			//If section field is not archived and all the fields inside section are archived , enable the archive icon in the section header
			else if (allSubFieldsAreArchived && !sectionArchived) {
				this.updateTooltipContent(archiveUnarchiveIconEl, I18n.t('js_translations.workflows.states.archive'));
			}
			//If any one of the field is unarchived, disable the archive icon in the section header
			else {
				archiveUnarchiveIconEl.addClass("disabled");
				this.updateTooltipContent(archiveUnarchiveIconEl, I18n.t('js_translations.catalog.items.archive_field_warning'));
			}
		},

		handleFieldClick: function (self, data) {
			var type = data.type;
			var field_type = data.fieldType;

			self.displayContainer.find(".itil-custom-field-accordion").append("<li></li>");
			if (type) {
				self.displayContainer.find(".itil-custom-field-accordion li:last").data("fresh", true);
				var newOptions = $.extend(true, {}, self.customFieldOptions);
				newOptions.container = 'ul.ui-form .itil-custom-field-accordion > li:last';
				newOptions.return_element = true;
				newOptions.replace_container = true;

				var appendElement = generic_form_builder.init_cf(
					self.getFreshField(type, field_type, 1, data.sharedFieldData),
					self.customFieldTypeMap,
					newOptions,
					""
				);
				appendElement.data({ fresh: true, empty_id: true });
				self.showFieldDialog(appendElement);
				self.formContainer.trigger('newField', appendElement);
			}
		},

		prepareDragDrop: function () {
			var self = this;
			var $sortable = (this.displayContainer.children("ul").length > 0) ? this.displayContainer.find("> ul:last") : this.displayContainer;
			var $draggable = this.formContainer.find("#custom_fields li"); //$("#custom_fields li")
			$draggable.draggable({
				connectToSortable: $sortable,
				helper: "clone",
				stack: 'ul#custom_fields li', // "#custom_fields > li"
				revert: "invalid",
				appendTo: 'form.generic_custom_fields_form', //".generic_custom_fields_form",
				zIndex: 10000
			});

			$sortable
				.smoothSort({
					revert: true,
					items: 'li.ui-draggable,li.custom-field:not(".notSortable")',
					distance: 25,
					cancel:".noSRSort",
					start: function (ev, ui) {
						var eleText = ui.item.data('drag_info');
						var placeholder = self.displayContainer.find('.ui-sortable-placeholder');
						$("body").addClass("disabled_popover");
						setTimeout(function () {
							$(".twipsy.fade").removeClass("in").hide();
						}, 500);
						if (eleText == null || eleText === '') {
							eleText = self.strings.move_here;
						}
						placeholder.addClass("parent-drag formServeSortPlaceholder");
						placeholder.html('<div class="ui-dragging-text">'+((eleText.length > 23) ? eleText.substr(0,21)+".." : eleText)+'</div>');
						if(!self.dialogHidden){
							self.SourceField.data("fresh") == true ? jQuery("#Commitfieldtype").trigger("click") : jQuery("#cancel-button").trigger("click");
			 			}
					},
					change: function(ev, ui) {
						var placeholder = $(".ui-sortable-placeholder:visible");
						var parentSect = placeholder.parent('.section_body');
						var targetIsSection = parentSect.length ? true : false;
						var parentDD = placeholder.parents(".is_section");
						var elemIsSect = ui.item.hasClass('is_section');
						var parentSectionIsArchived = parentDD.hasClass('noSRSort');
						$(".section_drag_wrapper").addClass("hide");
						$(".is_section").removeClass("section_drop_restrict");
						placeholder.find("span").remove();
						self.isDfTargetIsSection = false;
						var sfAndTargetIsSection = elemIsSect && targetIsSection;
						var dfAndTargetIsSection = self.restrictDefaultFieldDropInsideDySection && targetIsSection && ui.item.hasClass('default-field');
						if(sfAndTargetIsSection || dfAndTargetIsSection) {
							parentSect.parents(".wrap_sec").find(".section_drag_wrapper").removeClass("hide");
							placeholder.append("<span class='section_placeholder_warning"+ (placeholder.prevAll("li").length? "" : " place_down")+"' >"+ I18n.t("js_translations.dynamic_section."+ (sfAndTargetIsSection ? "section_into_section_msg" : "default_field_section_msg")) + "</span>");
							parentDD.addClass("section_drop_restrict");
							if(dfAndTargetIsSection) {
								self.isDfTargetIsSection = true;
							}
						} else if(parentSectionIsArchived) {
							//Showing warning message while dropping a field inside archived section field
							var dropFieldInsideSectionArchivedError = "<span class='section_placeholder_warning"+ (placeholder.prevAll("li").length? "" : " place_down")+"' >"+ I18n.t('js_translations.dynamic_section.section_archived_error') + "</span>";
							placeholder.append(dropFieldInsideSectionArchivedError);
							parentDD.addClass("section_drop_restrict");
						}
						self.checkFieldCount(); // update ui while dragging in-progress
					},
					stop: function (ev, ui) {
						//prevent dropping a field inside archived section field
						self.handleSortRestrictInSectionForArchived(ui, $sortable);
						self.sortCallBack && self.sortCallBack();
						ui.item.addClass('catalog-field-highlight');
						if(ui.item.hasClass("is_section") && ui.item.parent('.section_body').length){
							jQuery(".draggingfield").parent().sortable("cancel");
							self.checkSectionFieldCount();
						}
						$("body").removeClass("disabled_popover");
						jQuery(".section_drag_wrapper").addClass("hide");
						jQuery(".is_section").removeClass("section_drop_restrict");
						if (ui.item.data("fresh")) {
							ui.item.data("empty_id", true);
							type = ui.item.data('type');
							field_type = ui.item.data('fieldType');
							if (type) {
								var newOptions = $.extend(true, {}, self.customFieldOptions);
								newOptions.container = ui.item;
								newOptions.return_element = true;
								newOptions.replace_container = true;
								var created = generic_form_builder.init_cf(self.getFreshField(type, field_type, 1), self.customFieldTypeMap, newOptions, "");
								self.showFieldDialog(created);
								self.formContainer.trigger('newField', created);
							}
						} else {
							// simple fields sort action
							self.checkFieldCount();
							self.checkSectionFieldCount();
						}
						if(ui.item.parent('.section_body').length){ //Drag and drop a field inside a section
							ui.item.addClass('section_field');
							if (!ui.item.data("empty_id"))
								ui.item.data('raw').parent_id = ui.item.parents('.is_section').data('raw').id || ItilUtil.generateUniqueId(16,true);
							if(!ui.item.hasClass("tooltip")){
								ui.item.attr("title",I18n.t("js_translations.dynamic_section.shift_msg"));
								ui.item.addClass("tooltip");
							}
						}
						setTimeout(function () { ui.item.removeClass('catalog-field-highlight hideOpts'); }, 2000);
						if(self.restrictDefaultFieldDropInsideDySection && self.isDfTargetIsSection && ui.item.hasClass('default-field')) {
							self.isDfTargetIsSection = false;
							$sortable.sortable('cancel');
						}
						// Restrict EOF asset & software default dy section field sorting
						if(ui.item.hasClass('restrict-field-sort') || ui.item.next().hasClass('eof-default-mandatory-field')) {
							$sortable.sortable('cancel');
						}
					}
				});

			var OP1 = 0,
				ddTop = 0,
				ddHeight = 0,
				ddSHeight = 0;

			this.dialogContainer.find(".customchoices").sortable({
				items: 'fieldset',
				handle: ".ficon-reorder1",
				scroll: true,
				tolerance: "pointer",
				sort: function (event, ui) {
	                var $customChoices = self.dialogContainer.find(".customchoices");
					ddTop = $customChoices.scrollTop();
					ddHeight = $customChoices.height();
					ddSHeight = $customChoices[0].scrollHeight;
					if (OP1 < ui.position.top && ddSHeight >= ddTop + ddHeight)
						$(".customchoices").scrollTop(ddTop + 2);
					else if (OP1 > ui.position.top && ddTop > 0)
						$(".customchoices").scrollTop(ddTop - 2);
					OP1 = ui.position.top;
				},
				stop: function (ev) {
					self.saveAllChoices();
				}
			});

			this.dialogContainer.draggable({
				cancel: '.lookup-source,#FieldLabels,input,textarea,select,div#bulkDropdownInlineEditor, #formula_field_config'
			});
		},

		constructSectionData: function(customField, data, isClone){
			var sectionDivs = customField.find(".section_div");
			data.field_options.section_info = [];

			// Resetting dependent IDs for choices
			var choices = data.choices;
			var fieldPosition = 0;
			_.each(choices, function(ch){
				delete ch.dependent_ids.field;
			})
			if(sectionDivs.length){
				data.fields=[];
				sectionDivs.each(function(index,sectionDiv){
					sectionDiv = $(sectionDiv);

					//CREATE IDs FOR DYNAMIC FIELDS IF THERE IS NO ID
					var dynamicFields = sectionDiv.find("li.custom-field");
					var dynamicFieldIDs = [];
					var fieldDuplicate;
					dynamicFields.each(function(indexD, field){
						fieldDuplicate = false;
						fieldObject = $(field).data('raw');
						if(fieldObject.id === null){
							fieldObject.id = ItilUtil.generateUniqueId(16,true);
						}
						fieldObject.position = fieldPosition;
						fieldPosition++;
						if($(field).is(":visible")){
							dynamicFieldIDs.push(fieldObject.id);
						}
						data.fields.each(function(val,i){
							if(val.id === fieldObject.id)
								fieldDuplicate = true;
						});
						if(!(isClone && fieldObject.action == "delete") && !fieldDuplicate)
							data.fields.push(fieldObject);
					});

					var selectElement = sectionDiv.find(".section_choices select");
					var selectedChoices = selectElement.data('select2') ? selectElement.select2("val") : selectElement.val();

					var secObj = {}
					secObj.sectionFields = dynamicFieldIDs;
					secObj.sectionChoices = [];
					if(dynamicFields.length && dynamicFieldIDs.length){
						_.filter(choices,function(ch){
							if(_.indexOf(selectedChoices,ch.value) != -1){
								ch.dependent_ids.field = dynamicFieldIDs;
								secObj.sectionChoices.push(ch.value);
							}
						});
					data.field_options.section_info.push(secObj);
					}

				});

				if(!data.field_options.section_info.length){
					delete data.field_options.section_info;
					delete data.field_options.isSection;
				}else{
					data.field_options.section_info = JSON.stringify(data.field_options.section_info); //Stringifying because Fromserv doesn't support formats other than "string" for "field_options"
				}
			}
			else{
				delete data.field_options.section_info;
				delete data.field_options.isSection;
			}
		},

		constructSections: function(fieldjson,secField, secFieldSelector){
			if(fieldjson.field_options.isSection === "true" && fieldjson.field_options.section_info.length){
				if(_.isString(fieldjson.field_options.section_info)) {
					fieldjson.field_options.section_info = JSON.parse(fieldjson.field_options.section_info);
				}
				fieldjson.field_options.section_info.each(function(secOpt , ind){
					var add_section =	secField.find("> .add_section");
					var secChoices = secOpt.sectionChoices;
					add_section.trigger("click",true);
					secChoices.each(function(ch){
						ch = ch.replace(/[!"#$%&'()*+,\\./:;<=>?@[\]^`{|}~]/g, '\\$&');
						secField.find(".section_choices select:last").find("option[value='" + ch + "']").prop("selected", true);
						secField.find(".section_choices select").find("option[value='" + ch + "']").addClass("disabled_choice select2-selected");
					});
					add_section.toggleClass("disabledButton",!secField.find(".section_choices option:not(.select2-selected)").length);

					var reqFields = []
					secOpt.sectionFields.each(function(sectionField){
						fieldjson.fields.each(function(field){
							if(field.id === sectionField){
								reqFields.push(field);
								return false;
							}
						});
					});
					dynamicFieldOptions = jQuery.extend(true, custom_field_options);
					dynamicFieldOptions.container = (secFieldSelector || '.is_section.active') +  ' .section_body:last';
					dynamicFieldOptions.parent_div_class += "section_field";
					dynamicFieldOptions.return_element = true;
					reqFields.each(function(reqField){
					var newSectionField = generic_form_builder.init_cf(reqField,catalog_field_type_map,dynamicFieldOptions,"");
					secField.find(".section_body").addClass("stuffed");
					newSectionField.attr("title",I18n.t("js_translations.dynamic_section.shift_msg"));
					newSectionField.addClass("tooltip");
					//If section field is archived, disable the archive/restore icon inside each field
					if(fieldjson.field_options.archived === 'true') {
						newSectionField.find('.archive-icon-wrapper').addClass('disabled');
					}
					})
				});
			}
			
			// If this is a child field inside an archived section, disable its archive icon
			// This handles the case when a child field is edited and saved individually
			var parentSection = secField.parents('li.is_section');
			if(parentSection.length && parentSection.data("raw") && parentSection.data("raw").field_options.archived === 'true') {
				secField.find('.archive-icon-wrapper').addClass('disabled');
			}
		},

		removeUnnecessarySections: function(customField){
			var sectionDivs = customField.find(".section_div:visible");
			var self = this;
			if(sectionDivs.length){
				sectionDivs.each(function(index,sectionDiv){
					sectionDiv = $(sectionDiv);
					//Removing empty divs
					if(!sectionDiv.find(".section_header select").select2("val").length){
						var dynamicFields = sectionDiv.find("li.custom-field:visible");
						if(dynamicFields.length == 0){
							self.sectionDeletion(sectionDiv);
						}
					}
				});
			}
		},

		getCustomFieldJson: function (noSubmit, includeDynamicFields) {
			var allfields = $A();
			var _self = this;
			var parentLiPosition = 0; // setting position here becasue dynamic section child li affecting parent li position; 
			this.displayContainer.find(".ui-sortable > li.custom-field").each(function (index, domLi) {
				//Handle Section fields
				var customField = $(domLi);
				var data = $(domLi).data("raw");
				if(customField.find(".section_wrapper").length && !noSubmit){
					//If section field
					_self.removeUnnecessarySections(customField); //Remove unnecessary sections - should handle in DELETE SECTION
					_self.constructSectionData(customField, data);
				}
				if (typeof data != "undefined") {
					_self.setAction(data, "edit");
					delete data.dom_type;
					delete data.levels;
					if(includeDynamicFields || !customField.parents(".section_div").length){
						data.position = ++parentLiPosition;
						data.parent_id = null;
						allfields.push(data);
					}
				}
			});
			return allfields;
		},

		showNestedTextarea: function (dialog) {
			dialog.find('#nestedTextarea-error').hide();
			dialog.find("#nestedEdit").slideDown();
			dialog.find("#nested-selectboxs").slideUp();
		},

		hideNestedTextarea: function (dialog) {
			if (!dialog.find("#nestedTextarea").hasClass("error")) {
				dialog.find("#nestedEdit").slideUp();
				dialog.find("#nested-selectboxs").slideDown();
			}
		},
		
		initLookupChange: function (sourceData, emptyid) {
			setTimeout(jQuery.proxy(function () {
				var D42_DATA_SOURCES = D42Util.INVENTORY_LOOKUP_DATA_SOURCES;
				if (!emptyid) {
					//render data for fresh feild
					if (typeof (sourceData.field_options.data_source) !== 'undefined') {
						this.lookupFilterEditData = sourceData.field_options.conditions;
					}
				}
				if (typeof (sourceData.field_options.data_source) !== 'undefined') {
					var dataSource = sourceData.field_options.data_source;

					if(D42_DATA_SOURCES.includes(dataSource)) {
						this.dialogContainer.find("select.data-source").select2('val', 'd42_inventory');
						this.dialogContainer.find("select.sub-data-source").select2('val', sourceData.field_options.data_source);

						this.dialogContainer.find("select.data-source").trigger('change');
					} else {
						this.dialogContainer.find("select.data-source").select2('val', sourceData.field_options.data_source).trigger('change');
					}
				}
				//Need to enable the data source for new fields and non shared fields
				this.dialogContainer.find(".data-source").select2("enable", (emptyid && !sourceData.derived ? true : false));
				var subDataSource = this.dialogContainer.find(".sub-data-source");
				if(subDataSource && subDataSource.length) {
					subDataSource.select2("enable", Boolean(emptyid && !sourceData.derived));
				}

			}, this), 50);
		},


		  getFullCustomFieldJson :function (){
			var allfields = $A();
			allfields = allfields.concat(this.getCustomFieldJson(true));
			return allfields;
		  },

			checkLookupLimit: function (isLookup) {
				// Function to check if a field is of type 501 (lookup) and not deleted
				var isValidLookUpField = function (field) {
					return field.type === 501 && (field.deleted === false || typeof field.deleted === 'undefined');
				};
		
				// Count total fields of type 501 and nested fields inside 1003 fields
				var totalLookUpFields = 0;
				this.getFullCustomFieldJson().forEach(function (el) {
					// Count top-level fields of type 501
					if (isValidLookUpField(el)) {
						totalLookUpFields++;
					} else if (el.type === 1003 && el.fields) { // If type is dropdown (1003) and it has dynamic dependent fields, count them
						totalLookUpFields += _.filter(el.fields, isValidLookUpField).length;
					}
				});
	
				return isLookup ? (totalLookUpFields - 1) : totalLookUpFields;
			},
	
		getFreshField: function (type, field_type, level, sharedFieldData = false) {
			if (level > 3)
				return;
			var freshField = $.extend(true, {}, this.fieldTemplate, {});
			// freshField.field_type = field_type; 						// Do we need this or not 
			freshField.type = this.customFieldTypeMapInverse[field_type];
			freshField.fields = [];

			/* 
				sharedFieldData is provided, => case when shared field is added to the custom fields area 
				Copy the necessary cascading attributes to the new field
			*/
			var isSharedField = sharedFieldData;
			if(isSharedField) {
				freshField.field_options = $.extend(true, freshField.field_options, sharedFieldData.field_options);

				var {
					choices = [],
					label,
					placeholder = "",
					required = false,
				} = sharedFieldData;
	
				Object.assign(freshField, {
					choices,
					label,
					placeholder,
					required,
					derived: true,
				});

				//For nested fields, the shared field id needs to be set to the new field since the nested fields aren't technically new fields in the catalog item form
				if([2,3].includes(level)) {
					freshField.id = sharedFieldData.id;
				}

				// Remove reference_attributes from field options as this will be the shared(derived) field
				delete freshField.field_options.reference_attributes;
				// Todo : Delete imapi from field options after sandbox code is merged

				freshField['reference'] = {
					field_id: sharedFieldData.id,
					form_id: sharedFieldData.service_form_id,
					field_options: sharedFieldData.field_options
				}

				/*
				 This allows conditions to be properly formatted and used in the field options
				 We are unable to rely on BE to give a formatted JSON for conditions since 
				 public api is already built with stringified format
				*/
				if (sharedFieldData.field_options.conditions) {
					try {
						freshField.field_options.conditions = JSON.parse(sharedFieldData.field_options.conditions);
					} catch (error) {
						console.error('Failed to parse field_options.conditions:', error);
					}
				}

				/* 
					Shared field details are derived from API V2 resp - contents will be as-is provided by the user without being escaped
				 	But normal content field details derived from V1 endpoints will an escaped content(as-is in DB)
				 	Since the legacy catalog item page and its components are reliant on the escaped content,
				 	we need to escape the content for static rich text fields
				*/
				if(type === 'static_rich_text') {
					freshField.label = escapeHtml(freshField.label);
				}

			}

			if (type != "date") {
				delete freshField.field_options.date_only;
			}

			if (type == 'nested_field') {
				freshField.field_options.dependent = "true";
				text = "category 1 \n" +
					"\tsubcategory 1\n" +
					"\t\titem 1\n" +
					"\t\titem 2\n" +
					"\tsubcategory 2\n" +
					"\t\titem 1\n" +
					"\t\titem 2\n" +
					"\tsubcategory 3\n" +
					"category 2 \n" +
					"\tsubcategory 1\n" +
					"\t\titem 1\n" +
					"\t\titem 2\n";
				var childField;
				if(isSharedField && sharedFieldData.fields) {
					childField = this.getFreshField(type, field_type, level + 1, sharedFieldData.fields[0]);
				} else {
					childField = this.getFreshField(type, field_type, level + 1);
				}
				
				if (childField)
					freshField.fields.push(childField);
				if (level == 1) {
					if(!isSharedField) {
						DependentSelect.toTreeObject(text, freshField);
					}
					freshField.levels = [{
						level: 2
					}, {
						level: 3
					}];
				}
			} else if (type == 'dropdown') {
				if(!isSharedField) {
					var choice = {
						value: this.strings.first_choice,
						id: this.strings.first_choice + "0",
						position: 1,
						dependent_ids : {}
					}
					if(this.blockChoiceIdGeneration){
						delete choice['id'];
					}
					else if(!this.trimChoiceIds) {
						choice["id"] = this.strings.first_choice + "0";
					} else {
						// For Vendor Custom Fields - ID constructed should be an Integer Value
						choice["id"] = level;
						this.maxChoiceValue = level;  // Saving the choice id so that for the future in adding multiple choices - we can increment this counter
					}
					
					freshField.choices = [choice];
				}
				freshField.field_options.section_info = null;
			} else if (type === 'attachment') {
				freshField.placeholder = this.strings.attachment_placeholder;
			} else if (type === 'formula') {
				freshField.field_options.formula = "true";
			}
			freshField.field_options.pdf = "true";
			freshField.field_options.visible_in_portal = "true";
			freshField.field_options.visible_in_public = false;
			return freshField;
		},

		changeLookup: function (selfContainer, radio) {
			if ($(radio).val() === "1") {
				selfContainer.find('.lookup-source,.is_visible_public').show();
				if(this.canShowLookupInfoBanner) {
					this.showLookupInfoBanner(jQuery('select.data-source').val());
				}
				selfContainer.find("#addchoice,.look-DropFieldChoices").hide(); // hide unwanted for drop down
			} 
			else {
				selfContainer.find('.lookup-source,.is_visible_public').hide();
				selfContainer.find('.look-DropFieldChoices,#addchoice').show();
			}

			if (this.openFieldPropsInASlider && this.show_field_limit) {
				var fieldType = this.customFieldTypeMap[this.SourceField.data('raw').type]
				if (fieldType === 'custom_dropdown' || fieldType === 'custom_lookup_bigint') {
					// Check if the radio button value is "1" (indicates lookup field is selected)
					var isLookupField = $(radio).val() === "1";

					selfContainer.find('#field-type-limit-custom_dropdown').text(I18n.t('js_translations.fields_left', { 'count': this.fieldsMaxCount[isLookupField ? 'custom_lookup_bigint' : 'custom_dropdown'] }));
					if(isLookupField) {
						selfContainer.find('#dropdown_title .field-count-info').hide();
					} else {
						selfContainer.find('#dropdown_title .field-count-info').show();
					}
				}
			}

		},

		// innerLevelExpand: function(checkbox){
		//   if(typeof checkbox !== 'undefined' && checkbox !== null)
		//     if(checkbox.checked){
		//       dialogContainer.find("#"+checkbox.getAttribute("toggle_ele"))
		//         .children("label")
		//         .removeClass("disabled")
		//         .children("input:checkbox")
		//         .attr("disabled", false);
		//     }else{
		//       dialogContainer.find("#"+checkbox.getAttribute("toggle_ele"))
		//         .find("label")
		//         .addClass("disabled")
		//         .children("input:checkbox")
		//         .prop("checked", false)
		//         .prop("disabled", true);
		//     }
		// },

		addChoiceinDialog: function (data, prepend, dom, field, loadedChoice) {
			var self = this;
			dom = dom || self.dialogDOMMap.choices;
			data = data || {
				"value": "",
				"id": "",
				"position": 1
			};
			if(!self.blockChoiceIdGeneration){
				// For vendor custom fields, Never do the check - since the ID will be Integer value only
				data.id= (prepend && (!self.trimChoiceIds)) ? data.id.replace(/\ /g, '_') : data.id; //Correcting ids with spaces
			}
			prepend = prepend;
			var isDisabled = ($.isEmptyObject(data.dependent_ids) || typeof(data.dependent_ids.field) === "undefined")  ? "" : "disabled";
			var $element = $("<input type='text' autocomplete='off' "+isDisabled+" />");
			var $wrapper = $("<div class='dd_choice_field'></div>");
			var value = data.translated_value ? data.translated_value : data.value;
			var inputData = $element
				.val(self.htmlDecode(value))
				.attr("data_id", data.id)
				.attr("data_position", data.position)
				.change(function () {
					$("#ChoiceListValidation").next("label").hide();
					$("input.duplicate-value-indicator").removeClass("duplicate-value-indicator");
					$("#dropdown-choice-duplicate").hide();
				});
			var olaTimer;
			
			if(self.customFieldOptions.restrictChoiceLength) {
				inputData.attr('maxlength', 255)
			}
			if(self.isStatusFieldWithCustomChoice){
				inputData.attr('maxlength', 50)
				if(loadedChoice && !data.editable) {
					//for default choice, user can't change the value
					isDisabled = 'disabled';
					inputData.attr(isDisabled, true);
				} else if(!loadedChoice || data.newChoice) {
					inputData.attr('new-choice', true);
				}

				//new choice ola timer wil be on
				olaTimer = loadedChoice ? data.choice_options && data.choice_options.ola_timer === "true" : true;
				isDisabled = loadedChoice ? isDisabled : '';
			}


			var dropSpan = $("<span class='dropchoice' />")
				.append("<span class='ficon-reorder1' />")
				.append(inputData)
				.append("<i class=\"rounded-minus-icon delete "+isDisabled+" deleteChoice\"></i>");
			
			if(self.isStatusFieldWithCustomChoice){
				var tooltipTitle =  isDisabled ? I18n.t('js_translations.ola_policy.ola_toggle_tooltip') : '';
				dropSpan.append('<div class="toggle-container tooltip '+ isDisabled +'" title="' + tooltipTitle +'"><input type="checkbox" class="toggle_status_field"' + (olaTimer ? " checked " : " ") + isDisabled + '/></div');
			}

			$wrapper.append(dropSpan);
			var _field = $("<fieldset />").append($wrapper);
			if (typeof (data._destroy) != "undefined" || (data.choice_options && data.choice_options.deleted === true)) {
				_field.addClass("hide");
			}
			prepend ? _field.prependTo(dom) : _field.appendTo(dom);
		},

		htmlDecode: function (input) {
			var doc = new DOMParser().parseFromString(input, "text/html");
			return doc.documentElement.textContent;
		},

		disableSectionDelete: function(sectionWrapper) {
			var deleteIconDiv = sectionWrapper.find(".section_div .section_header #delete-section-icon");
			var deleteIcon = $(deleteIconDiv).find("> i")
				
			if (sectionWrapper.find("ul.section_body li.section_field:visible").length > 0) {
				deleteIconDiv.addClass('disabled');
				deleteIconDiv.attr('title', translate.get('section_has_fields'));
				deleteIcon.removeClass('icon-trash').addClass('ficon-trash-strike-thru');
			} else {
				if(deleteIconDiv.hasClass('disabled')) {
						deleteIconDiv.removeClass('disabled');
						deleteIconDiv.attr('title', translate.get('delete'));
						deleteIcon.addClass('icon-trash').removeClass('ficon-trash-strike-thru');
				}
			}
		},

		getAllChoices: function (dom) {
			var self = this;
			var choices = $A();
			if (dom.parent().parent().find('#custom_dynamic').prop("checked")) {
				choices = [];
			} else {
				dom.find('fieldset').each(function (choiceset) {
					var temp = {
							"value": "",
							"id": "",
							"dependent_ids": {}
						},
					inputBox = $(this).find("span.dropchoice input");
					temp.value = (self.escapeDropdownChoice ? escapeHtml(inputBox.val()) : inputBox.val()).trim();
					temp.id = inputBox.attr("data_id");

					if(self.isStatusFieldWithCustomChoice){
						temp.choice_options = {
							ola_timer: String($(inputBox[1]).prop('checked'))
						}
						temp.editable = !($(inputBox[1]).is(":disabled"));
						temp.newChoice = $(inputBox).attr('new-choice');
					}

					if (jQuery(this).is(":visible")) {
						temp.position = choiceset + 1;
					} else if(self.isStatusFieldWithCustomChoice){
						if(!temp.choice_options) {
							temp.choice_options = {};
						}
						temp.choice_options.deleted = true;
					} else {
						temp._destroy = true;
					}
					if (jQuery.trim(temp.value) !== '') {
						choices.push(temp);
					}
				});
			}
			return choices;
		},

		saveAllChoices: function () {
			var sourceFieldData = $(this.SourceField).data("raw");
			var sourceData = $.extend(true, {}, sourceFieldData);
			sourceData.choices = this.getAllChoices(this.dialogDOMMap.choices);
			if (this.moduleName === 'service_catalog' && sourceFieldData && sourceFieldData.choices) {
				this.mergeCatalogPicklistChoiceMetadata(sourceData.choices, sourceFieldData.choices);
			}
			this.getChoiceValues(sourceData, sourceData.choices);
			this.setAction(sourceData, "edit");
			sourceData.field_options.section_info = sourceFieldData.field_options.section_info ? (sourceFieldData.field_options.section_info.length ? sourceFieldData.field_options.section_info : null) : null;
			this.constructSectionData(this.SourceField, sourceData);
			var newOptions = $.extend(true, {}, this.customFieldOptions);
			newOptions.container = this.SourceField;
			newOptions.replace_container = true;
			generic_form_builder.init_cf(sourceData, this.customFieldTypeMap, newOptions, "");
			this.constructSections(sourceData , $(this.SourceField));
			if(this.isStatusFieldWithCustomChoice) {
				var choicesVisible = this.dialogDOMMap.choices.children(":visible");
				$('#bottom-level-addchoice').toggleClass('disabled', choicesVisible.length >= 50);
			}
		},

		setAction: function (obj, action) {
			obj.action = obj.id ? (obj.action != "delete" ? "edit" : "delete") : "create";
		},

		removeStatusBackDrop: function() {
			if(this.isStatusFieldWithCustomChoice) {
				$('.task-field-side-modal-open #task_fields .dialog-panel').addClass('sidepanel').removeClass('side-modal');
				$('.task-field-side-modal-open #task_fields .alignright').removeClass('modal-footer');
				$('.task-field-side-modal-open .toggle_status_field, .task-field-side-modal-open #bottom-level-addchoice, .task-field-side-modal-open #DropFieldChoices .toggle-timer').addClass('hide');
				$('body').removeClass("task-field-side-modal-open");
				$('.modal-backdrop').remove();
				$('#task_fields #dropdown_title .pull-right ').removeClass('ficon-close-pane').addClass('ficon-close1');
				this.trimChoiceIds = true;
				this.blockChoiceIdGeneration = false;
			}
		},

		removeSidePaneBackDrop: function() {
			$('.expression-builder-modal').removeAttr('style');
			$('.expression-builder-modal #place-dialog').remove();
			this.dialogContainer.find('.dialog-panel').addClass('sidepanel').removeClass('side-modal expression-builder-modal expand has-test-results');
			$('.side-modal-open #dependent_title .ficon-close1').removeClass('ficon-close-pane');
			$('body').removeClass('task-field-side-modal-open side-modal-open');
			$('body').removeClass('new-custom-field-side-modal-open side-modal-open');
			$('.sidepane-modal-backdrop').remove();
			$(document).off('click.dialog-events')
				.off('keyup.dialog-events')
				.off('change.dialog-events')
				.off('click.nested-column');
			this.dialogContainer.off('click.nested-column');
			this.dialogContainer.find('.ui-dialog-form .enhance-nested-field-footer').removeClass('ctrlHolder enhance-nested-field-footer');
			this.dialogContainer.removeClass('nested_field_dialog_open');
			if(this.customFieldOptions.customAttachmentEnabled) {
				this.clearAttachmentFileTypeValidation();
			}
		},

		hideDialog: function () {
			// Check if current field is derived before resetting disabled elements
			if (this.SourceField) {
				var sourceData = $(this.SourceField).data("raw");
				if (sourceData && (sourceData.derived || sourceData.field_options.archived === 'true')) {
					this.resetDialogElements();
				}
			}
			
			this.checkFieldCount();
			this.dialogContainer.css({
				"visibility": "hidden"
			});
			this.dialogContainer.find("#nestedTextarea").prop("rows", 6);
			this.dialogHidden = true;
			this.displayContainer.find("li").removeClass("active");
			jQuery(document).off("change",'.data-source');
			this.closePrefillPlaceholderDialog();
			this.removeStatusBackDrop();
			this.removeSidePaneBackDrop();
			this.outdate_translation = false;
			this.fieldValidationService.hideContainer();
		},
		resetDialogElements: function () {
			this.dialogContainer.find("#same-as-agent, #visible_in_requester_portal, #visible_in_agent_portal, #NestedFieldLabels input[type='text'], input[name='formula-hint']")
				.prop('disabled', false);

			var attachmentElements = [
				this.dialogDOMMap.attachment.all_file_types_radio, 
				this.dialogDOMMap.attachment.specific_file_types_radio, 
				this.dialogDOMMap.attachment.allowed_file_types, 
				this.dialogDOMMap.attachment.max_files
			]
			attachmentElements.forEach(function(element) {
				if (element) {
					element.removeAttr('disabled');
				}
			});

			this.dialogContainer.find(".expr-body").removeClass('disabled')
			// Reset content field (Redactor editor)
			var $contentDetail = this.dialogContainer.find(".content-details-sr");
			$contentDetail.removeClass('disabled');
			$contentDetail.find('.redactor_editor').attr('contenteditable', true);
		},
		showLookupInfoBanner: function(value) {
			var sharedCatalogBannerInfo = this.dialogContainer.find('.lookup-banner-info');
			var isRequestedForField = this.SourceField.find('.requested_for_config').length;
			var lookupDataSourceBannerValue = isRequestedForField ? '2' : value;
			
			if(this.dataSourceBannerInfo[lookupDataSourceBannerValue]) {
				sharedCatalogBannerInfo.fsBanner({
					content: this.dataSourceBannerInfo[lookupDataSourceBannerValue],
					canClose: false,
					type: 'info'
				});
			}
			else {
				sharedCatalogBannerInfo.html('');
			}
		},

		checkFieldCount: function () {
			var $ui_form = this.displayContainer.find("ul.itil-custom-field-accordion");
			if ($ui_form.find("p").length == 0) {
				$ui_form.append('<div class="drg_drp_placeholder"><span class="ficon-drag_drop"></span><p class="drgndrp_label_txt">' + I18n.t('js_translations.catalog.items.drag_drop_custom_field') + '</p></div>');
			}
			($ui_form.children('li:visible').length > 0) ? $ui_form.addClass('stuffed'): $ui_form.removeClass('stuffed');
			this.checkFieldCountCallBack && this.checkFieldCountCallBack($ui_form);
			this.handleAttachmentFieldMaxLimit();
		},

		checkSectionFieldCount: function(){
			var $section = this.displayContainer.find("ul.section_body.ui-sortable");
			var _self = this;
			$section.each(function(ind,sec){
				$sec = $(sec);
				if ($sec.find("p").length == 0) {
					$sec.append('<div class="section_drg_drp_placeholder"><p class="drgndrp_label_txt">' + I18n.t('js_translations.catalog.items.drag_drop_custom_field') + '</p></div>');
				}
				($sec.children('li:visible').length > 0) ? $sec.addClass('stuffed'): $sec.removeClass('stuffed');
			})
			_self.checkSectionFieldCountCallBack && _self.checkSectionFieldCountCallBack($section);
		},

		handleAttachmentFieldMaxLimit: function() {
			if (this.attachmentFieldEnabled) {
				var count = 0;
				var setAttachmentFieldCount = function(fields) {
					fields.forEach(function(field){
						if (field.deleted === false || typeof (field.deleted) === 'undefined') {
							if (field.type === 1014) {
								count += 1;
							}
						}
					});
				};
				setAttachmentFieldCount(this.getCustomFieldJson(true, true));
				this.formContainer.find('#custom_fields [data-field-type="custom_attachment"]').toggleClass('disabled', count >= this.maxAttachmentLimit);
			}
		},

		showFieldDialog: function (element) {
			var elemDuplicationCount = -1;
			var curelem = $(element);
			var dupCondition;
			var isEofAssetOrSoftwareDefaultField = (curelem.hasClass('eof-default-mandatory-field') || curelem.closest('li.is_section').hasClass('eof-default-mandatory-field'));
			if(!this.dialogHidden){
 				jQuery("#cancel-button").trigger("click");
			}
			curelem.parents("li.custom-field.is_section").find(".custom-field:visible").each(function(i,elem){
				dupCondition = curelem.data("raw").id ? (curelem.data("raw").id === $(elem).data("raw").id) : (curelem.data("raw") === $(elem).data("raw"))
				if(dupCondition){
					elemDuplicationCount++;
				}
			});
			$(".sectionFieldEditImpactBanner").toggleClass("hide",!(elemDuplicationCount>0));
			curelem.siblings().removeClass("active");
			curelem.addClass("active");
			curelem.parents("li.custom-field").removeClass("removeHover");
			this.dialogOnLoad(element);
			var offset = curelem.offset();
			offset.left += (curelem.width());
			offset.top -= 50;
			var TOP_OFFSET_REDUCTION = 150;// Due to sticky header
			$("html, body").animate({
				scrollTop: (offset.top - TOP_OFFSET_REDUCTION) + "px"
			});
			this.dialogContainer.css("top", (offset.top - TOP_OFFSET_REDUCTION) + "px");
			var animateObject, dialogContainerLeftorRightCss;
			if(isEofAssetOrSoftwareDefaultField) {
				dialogContainerLeftorRightCss = {from: "500px", to: "300px"};
			} else {
				dialogContainerLeftorRightCss = {from: "100px", to: "0px"};
			}
			if(jQuery('html').attr('dir') === 'rtl'){
				this.dialogContainer.css("right", dialogContainerLeftorRightCss.from);
				animateObject= {"right" : dialogContainerLeftorRightCss.to };
			}
			else{
				this.dialogContainer.css("left", dialogContainerLeftorRightCss.from);
				animateObject= {"left" : dialogContainerLeftorRightCss.to };
			}
			this.dialogContainer.show().css("visibility", "visible");
			this.dialogContainer.animate(animateObject ,{"duration" : "slow","easing": "easeOutExpo"});
			this.dialogContainer.find("#FieldLabels input:first,#NestedFieldLabels input:first").trigger("focus").select();
			this.dialogHidden = false;
			
			this.dialogContainer.toggleClass('disable-options-edit', jQuery(element).hasClass('restrict-options-edit'));
		},

		deleteField: function (sourcefield) {
			var self = this;
			$("#confirmModal [data-submit], #confirmAttachmentModal [data-submit]").off("click").on("click", {
				sourcefield: $(sourcefield)
			}, function (event) {
				self.deleteFieldHandler(event);
			});
		},

		// This function is used to archive the field
		// It will show the confirmation modal and on confirmation, it will archive the field
		archiveFieldHandler: function (sourcefield, sourceData) {
			var self = this;
			$(" #archiveConfirmModal [data-submit], #archiveAttachmentConfirmModal [data-submit]").off("click").on("click", {
				sourcefield: $(sourcefield)
			}, function () {
				self.archiveField(sourcefield, sourceData);
			});
		},

		// Helper method to update archive/restore icon UI
		// @param {jQuery} $fieldElement - The field element
		// @param {boolean} archive - true for archive, false for unarchive
		updateArchiveIconUI: function($fieldElement, archive) {
			if (archive) {
				var archiveIconWrapper = $fieldElement.find('> .archive-field');
				archiveIconWrapper
					.find('i.ficon-archive-active')
					.removeClass('ficon-archive-active')
					.addClass('ficon-reload');
				this.updateTooltipContent(archiveIconWrapper, I18n.t('js_translations.common.restore'));
			} else {
				var archivalIconWrapper = $fieldElement.find('> .archive-icon-wrapper');
				archivalIconWrapper
					.find('i.ficon-reload')
					.removeClass('ficon-reload')
					.addClass('ficon-archive-active');
				this.updateTooltipContent(archivalIconWrapper, I18n.t('js_translations.workflows.states.archive'));
			}
		},

		// Helper method to update field archive state (data + UI)
		// @param {jQuery} $fieldElement - The field element
		// @param {boolean} archive - true for archive, false for unarchive
		// @param {Object} fieldData - The field data object
		updateFieldArchiveState: function($fieldElement, archive, fieldData) {
			if (!fieldData) return;
			
			// Update data state
			fieldData.field_options.archived = archive ? 'true' : 'false';
			$fieldElement.toggleClass('noSRSort', archive);
			
			// Add/remove pill
			if (archive) {
				var archiveIconPill = '<span class="archived-pill">'+ I18n.t('js_translations.portal.archived') +'</span>';
				var targetElement = $fieldElement.hasClass('checkbox') 
					? $fieldElement.find('> .control-label') 
					: $fieldElement.find('> .control-element');
				targetElement.after(archiveIconPill);
			} else {
				$fieldElement.find('> .archived-pill').remove();
			}
			
			// Update icon UI
			this.updateArchiveIconUI($fieldElement, archive);
			if(fieldData){
				fieldData.modified = true;
			}
		},

		// Common function to update duplicate field instances when archiving/unarchiving
		updateDuplicateFieldsArchiveState: function(currentField, sectionField, archive) {
			var self = this;
			var currentFieldData = currentField.data("raw");
			var currentFieldId = currentFieldData && currentFieldData.id;
			if(!currentFieldId) return;
			
			sectionField.find(".custom-field:visible").each(function(i,childField){
				var $childFieldEl = $(childField);
				if($childFieldEl[0] === currentField[0]) return;
				
				var childFieldData = $childFieldEl.data("raw");
				if(childFieldData && childFieldData.id === currentFieldId){
					self.updateFieldArchiveState($childFieldEl, archive, childFieldData);
				}
			});
		},

		// Show archive/restore icon in section field and its child based on the child fields
		handleArchiveForSectionField: function(sourcefield) {
			var isFieldInsideSection = sourcefield.hasClass('section_field');
			var isSectionField = sourcefield.hasClass('is_section');

			//if user tries to archive the child field inside section
			if(isFieldInsideSection) {
				var sectionField = sourcefield.parents('.is_section');
				
				// Update all duplicate field instances
				this.updateDuplicateFieldsArchiveState(sourcefield, sectionField, true);
				
				var archivedFieldsInsideSection = sectionField.find('ul.section_body li.section_field.noSRSort');
				var fieldsInsideSection = sectionField.find('ul.section_body li.section_field');
				var archiveIconWrapper = sectionField.find('> .archive-icon-wrapper');

				//if all the child fields are archived, we will enable the archive icon in section field
				if(sectionField.length && archivedFieldsInsideSection.length === fieldsInsideSection.length){
					archiveIconWrapper.removeClass('disabled');
					this.updateTooltipContent(archiveIconWrapper, I18n.t('js_translations.workflows.states.archive'));
				}
			} 
			//if user tries to archive the section field, need to disable the restore button in all child fields of it
			else if(isSectionField) {
				var archiveIcon = sourcefield.find('i.ficon-archive-active');
				var childFieldsIconWrapperInsideSectionField = sourcefield.find('.wrap_sec .archive-icon-wrapper');

				archiveIcon.removeClass('ficon-archive-active').addClass('ficon-reload');
				childFieldsIconWrapperInsideSectionField.addClass('disabled');
			}
		},

		//method to handle unarchive for section field
		//handling disabled based on section field or its child fields
		handleUnArchiveForSectionField: function(parentLI) {
			var isFieldInsideSection = parentLI.hasClass('section_field');
			var isSectionField = parentLI.hasClass('is_section');

			//is_section class present for section field
			//section_field class present for fields inside section field
			if(isSectionField) {
				parentLI.find('.wrap_sec .archive-icon-wrapper').removeClass('disabled');
			} else if(isFieldInsideSection) {
				var sectionField = parentLI.parents('.is_section');
				
				// Update all duplicate field instances
				this.updateDuplicateFieldsArchiveState(parentLI, sectionField, false);
				
				var archiveIconWrapper = sectionField.find('> .archive-icon-wrapper');

				archiveIconWrapper.addClass('disabled');
				this.updateTooltipContent(archiveIconWrapper, I18n.t('js_translations.catalog.items.archive_field_warning'));
			}
		},

		// After clicking confirmation button in archive modal, this function will be called
		// It will archive the field and update the UI accordingly
		archiveField: function(sourcefield, sourceData) {
			var addSection = sourcefield.find('.add_section');

			// Update field archive state (data + UI)
			this.updateFieldArchiveState(sourcefield, true, sourceData);
			
			// disabling add dynamic section button, which present for dropdown or multi dropdown or section field
			addSection.addClass('disabled');
			this.handleArchiveForSectionField(sourcefield);
			$(this.formContainer).trigger('fieldModified', sourcefield);
		},

		// After clicking restore button, this function will be called
		// It will unarchive the field and update the UI accordingly
		unarchiveField: function(sourceData, parentLI) {
			var addSection = parentLI.find('.add_section');

			// Update field archive state (data + UI)
			this.updateFieldArchiveState(parentLI, false, sourceData);
			
			//removing disabled for add dynamic section button, it will be present for dropdown or multi dropdown or section field
			addSection.removeClass('disabled');

			//handle section field
			this.handleUnArchiveForSectionField(parentLI);
			$(this.formContainer).trigger('fieldModified', parentLI);
		},

		// This function will handle the archive icon in section field when deleting a child field
		handleArchiveIconInSectionWhenDeleting: function(sectionField) {
			var archivalIconWrapper = sectionField.find('> .archive-icon-wrapper');
			var visibleChildFieldInsideSection = sectionField.find('ul.section_body li.section_field').filter(':visible');
			var visibleArchivedChildFieldsInsideSection = visibleChildFieldInsideSection.filter('.noSRSort').length;

			//if all the child fields are archived, we will enable the archive icon in section field
			if(visibleArchivedChildFieldsInsideSection === visibleChildFieldInsideSection.length){
				archivalIconWrapper.removeClass('disabled');
				this.updateTooltipContent(archivalIconWrapper, I18n.t('js_translations.workflows.states.archive'));
			}
		},

		deleteFieldHandler: function(event){
			sourcefield = (typeof event.data == "object" ) ? event.data.sourcefield : event;
			var parentSectionField = sourcefield.parents('.is_section');
			this.fieldDeletion(sourcefield);
			if($(".is_section").length < 5){
				this.displayContainer.find("> ul > li:not('.is_section') .add_section.hide").removeClass("disabledButton");
			}
			$sec = $(sourcefield).parent();
			jQuery(".twipsy.fade").removeClass("in").hide();
			($sec.children('li:visible').length > 0) ? $sec.addClass('stuffed'): $sec.removeClass('stuffed');

			//While deleting the field, if all other child items are archived, we need to show archive icon in parent section field
			parentSectionField && parentSectionField.length && this.handleArchiveIconInSectionWhenDeleting(parentSectionField); 
		},

		deleteSection: function(sectionDiv){
			var self = this;
			$("#confirmSectionModal [data-submit]").off("click").on("click", {
				sourceSection: $(sectionDiv)
			}, function (event) {
				sourceSection = event.data.sourceSection;
				self.sectionDeletion(sourceSection);
			});
		},
		insertAtSectionIndex: function(parent,element,i) {
			var elem = $(element[0].outerHTML);
			$(parent).children().eq(i-1).after(elem);
			elem.data("raw",element.data("raw"));
			elem.data("empty_id",element.data("empty_id"));
			elem.data("drag_info",element.data("drag_info"));
			elem.data("fresh",false);
		},

		sectionDeletion: function(sectionDiv){
			var self = this;
			var selectOptionsClose = sectionDiv.find(".section_choices .select2-search-choice-close");
			var secFieldsDel = sectionDiv.find("li.custom-field");
			if(selectOptionsClose.length){
				selectOptionsClose.each(function(ind,secClose){
					$(secClose).trigger("click");
				});
			}
			if(secFieldsDel.length){
				secFieldsDel.each(function(ind,secDel){
					self.fieldDeletion(secDel);
				});
			}
			sectionDiv.find(".required").removeClass("required");
			sectionDiv.hide();
			sectionDiv.siblings(".wrap_sec:visible:last").find(".sr_sect_line").hide();
			sectionDiv.siblings(".wrap_sec:visible:first").find(".sr_sect_up").show();
			if(sectionDiv.siblings(".wrap_sec:visible").length == 0){
				var parentField = sectionDiv.parent();
				parentField.removeClass("is_section");
				parentField.data("isSection", false);
				var $deleteField = parentField.find("> .delete-field");
				$deleteField.removeClass("disabled").attr('title', I18n.t("js_translations.delete"));
				var deleteFieldEl = $deleteField[0];
				if (deleteFieldEl._tippy) {
					deleteFieldEl._tippy.setContent(deleteFieldEl.getAttribute("title"));
					deleteFieldEl._tippy.hide();
				}
				self.displayContainer.find("> ul > li:not('.is_section') .add_section").removeClass("disabledButton");
			}
		},

		fieldDeletion: function(sourcefield){
			var sourceData = $(sourcefield).data("raw");
			var elemDuplicationCount = -1;
			var dupCondition;
			$(sourcefield).parents("li.custom-field.is_section").find(".custom-field:visible").each(function(i,elem){
				dupCondition = sourceData.id ? (sourceData.id === $(elem).data("raw").id) : (sourceData === $(elem).data("raw"))
				if(dupCondition){
					elemDuplicationCount++;
				}
			});
			if (sourceData.id === '' || sourceData.id === null || (elemDuplicationCount>0)) {
				sourcefield.remove();
			} else {
				sourceData.action = "delete";
				if(this.moduleName === 'service_catalog') {
					delete sourceData.modified;
				}
				sourceData.deleted = true;
				sourcefield.hide();
			}
			this.checkFieldCount();
			this.checkSectionFieldCount();
			$(this.formContainer).trigger('fieldDeleted', sourcefield);
		},

		setupSideModal: function(modalClass) {
			$('body').addClass(`${modalClass} side-modal-open`).append(`<div class='modal-backdrop sidepane-modal-backdrop fade in'></div>`);
			$('.side-modal-open #dependent_title .ficon-close1').addClass('ficon-close-pane');
			this.dialogContainer.find('.dialog-panel').addClass('side-modal').removeClass('sidepanel');
			this.dialogContainer.find('.params-samples').removeClass('side-modal').addClass('sidepanel');
		},

		dialogOnLoad: function (sourceField) {
			var self = this;
			self.modified = false;
			self.outdate_translation = false;
			// Dialog Population Method
			this.checkFieldCount();
			try {
				this.propertiesContainer.find(':input').each(function () {
					switch (this.type) {
					case 'text':
					case 'textarea':
						$(this).val('');
						break;
					}
				});

				this.dialogContainer.find("#ChoiceListValidation").next("label").hide();
				this.SourceField = sourceField;
				
				sourceDomMap = {
					"label": $(sourceField).find("label")
				};
				var sourceData = $.extend(true, {}, $(sourceField).data("raw"));
				
				// Check if this is a formula field - store as instance variable to use across the class
				this.isFormulaField = sourceData.field_options && sourceData.field_options.formula === "true";
				
				this.dialogContainer.toggleClass("shared-field", !!sourceData.derived);
				this.dialogContainer.toggleClass("archived-field", sourceData.field_options.archived === 'true');
				
				this.isStatusFieldWithCustomChoice = sourceData.name === 'status';
				this.fieldValidationService.initContainer(sourceData);
				if(this.isStatusFieldWithCustomChoice) {
					this.trimChoiceIds = false;
					this.blockChoiceIdGeneration = true;
				}

				// Find the max value choice ID so that if the user adds extra choice, it'll get incremented from this value
				if(sourceData.choices) {
					jQuery.each(sourceData.choices, function(index, data) {
						var currentValue = Number(data.id);
						if(self.maxChoiceValue < currentValue)
							self.maxChoiceValue = currentValue;
					})
				}
				if(!sourceData.cachedChoices){
					$.extend(true, $(sourceField).data("raw"), { cachedChoices: this.getChoiceValues(sourceData, sourceData.choices) });
				}

				sourceData.editable = (sourceData.editable === undefined) ? true : sourceData.editable;
				var fieldType = this.isFormulaField ? "custom_formula" : this.customFieldTypeMap[sourceData.type];
				var ddFieldList = ["custom_dropdown", "custom_auto_complete", "custom_lookup_bigint"];
				this.nestedFieldCheck = ($.inArray(fieldType, ddFieldList) !== -1)
				&& sourceData.field_options.dependent != undefined 
				&& sourceData.field_options.dependent == "true" && sourceData.field_options.isSection  !== "true";

				// field limit count will be shown only for TPCR and timesheets module
				if(this.show_field_limit) {
					var fieldTypeName = this.fieldTypeLimitPairMap[fieldType] || fieldType;
					if(this.openFieldPropsInASlider) {
						var isDefaultField = sourceData.default;
						fieldTypeName = this.nestedFieldCheck ? "custom_dependent" : this.isFormulaField ? "custom_formula" : fieldTypeName;
						var fieldLimitElement = this.dialogContainer.find("#field-type-limit-" + (fieldTypeName == "custom_lookup_bigint" ? "custom_dropdown" : fieldTypeName));
						fieldLimitElement.text(isDefaultField ? '' : I18n.t('js_translations.fields_left', {'count': this.fieldsMaxCount[fieldTypeName]}) );
						if(isDefaultField && this.is_task_fields) {
							this.dialogContainer.find(".default-tag").show();
							this.dialogContainer.find(".cf_heading").addClass('default-field-heading');
						} else {
							this.dialogContainer.find(".default-tag").hide();
							this.dialogContainer.find(".cf_heading").removeClass('default-field-heading');
						}
					} else {
						this.dialogContainer.find("#field-type-limit-"+ fieldTypeName).text(sourceData.default ? '' : I18n.t('js_translations.fields_left', {'count': this.fieldsMaxCount[fieldTypeName]}) );
					}
					if ( !sourceData.default && this.formSimilarFields.includes(fieldTypeName) ) {
						this.dialogContainer.find(".field-count-info").show().addClass('ficon-info_icon tooltip').attr({'data-original-title': this.fieldLimitInfoText});
					}
					else{
						this.dialogContainer.find(".field-count-info").hide();
					}
				}

				this.dialogContainer.find(".dialog_heading_wrapper").hide();
				this.dialogContainer.find("#choice-reached-maxlength").hide();

				if($.inArray(fieldType, ddFieldList) !== -1){
					this.nestedFieldCheck ? this.dialogContainer.find("#dependent_title").show() : this.dialogContainer.find("#dropdown_title").show();
				}
				else if(fieldType === "custom_multi_select_dropdown" || fieldType === "custom_multi_lookup") {
					this.dialogContainer.find("#multi_select_dropdown_title").show();
				}
				else{
					this.dialogContainer.find(this.dialogBannerMap[fieldType]).show();
				}
				if (fieldType == "custom_date_time" || (this.is_time_entry_fields && fieldType == "custom_date")) {
					this.dialogContainer.find("#time_req").prop("checked", true).show();
					if(!(typeof (page_action) !="undefined" && page_action=="clone")){
						this.dialogContainer.find("#time_req #date_only").prop("disabled", !sourceField.data("empty_id"));
					}
				} else {
					this.dialogContainer.find("#time_req").hide();
				}

				if (this.hasPrePopulateFeature) {
					if (this.supportedPrePopulateFields.includes(fieldType)) {
						this.dialogContainer.find("#prefill-field-placeholder-container").show();
						this.dialogDOMMap.prepopulation_value.val(
							unescapeHtml(sourceData.field_options.prepopulation_value || '')
						);
					} else {
						this.dialogContainer.find("#prefill-field-placeholder-container").hide();
					}
				}

                // Hide 'Request time information' checkbox in the modal
                if(sourceData["field_options"]["date_only_strict"]) {
                    this.dialogContainer.find("#time_req").hide();
				}
				
				this.dialogContainer.find(".default_value").toggleClass("hide",!(this.is_time_entry_fields && sourceData.name === "billable"));

				if ($.inArray(fieldType, ["custom_date_time", "custom_date", "custom_lookup_bigint", "custom_checkbox", "custom_dropdown",
					"custom_auto_complete", "custom_multi_select_dropdown", "custom_multi_lookup", "custom_static_rich_text", "custom_formula"]) !== -1) {
					this.dialogContainer.find("#custom_fields_placeholder_container").hide(); // Hiding placeholder field
				} else {
					this.dialogContainer.find("#custom_fields_placeholder_container").show(); // Showing placeholder field
				}
                if(this.customFieldTypeMap[sourceData.type] === "custom_static_rich_text"){
                	this.dialogContainer.find(".visible_in_portal").hide();
					this.dialogContainer.find(".content-details-sr, .visible_in_requester_portal, .visible_in_agent_portal").show();
					this.dialogContainer.find(".agent_required").hide();
					this.dialogContainer.find('.displayed_to_requester, .requester_can_edit, .displayed-to-approver').hide(); //service request edit feature checkbox
					if(this.customFieldOptions['hide_visible_in_portal']) {
					  this.dialogContainer.find("#cf_behavior").hide();
				   }
				  }
				else{
					var toggleBehaviorFieldsMethod = this.is_sam_fields && sourceData.name === 'workspace_id' ? 'hide' : 'show';
					this.dialogContainer.find("#cf_behavior, .agent_required, .visible_in_portal")[toggleBehaviorFieldsMethod]();
					this.dialogContainer.find(".content-details-sr, .visible_in_requester_portal, .visible_in_agent_portal").hide();
				}
                if(this.customFieldOptions['hide_visible_in_portal']) {
					this.dialogDOMMap.visible_in_portal.parent().hide();
				} else{
				   if(this.customFieldTypeMap[sourceData.type] !== "custom_static_rich_text") {
					this.dialogDOMMap.visible_in_portal.parent().show(); 
				  }
				}
				if(!this.customFieldOptions['pdf']) { // hide pdf label in other pages
					this.dialogDOMMap.pdf.parent().hide();
				}
				if(fieldType === "custom_static_rich_text"){
					if(sourceData.field_options.content_name.empty()){
						sourceData.field_options.content_name = this.strings.untitled;
					}
					this.dialogDOMMap.field_type.val(fieldType);
					this.dialogDOMMap.label.val(unescapeHtml(sourceData.field_options.content_name || ''));
					jQuery('.content-details-sr .redactor_editor').html(DOMPurify.sanitize(unescapeHtml(sourceData.label || '')));
				}
				else{
					if(sourceData.label.empty()){
						sourceData.label = this.strings.untitled;
					}

					this.dialogDOMMap.field_type.val(fieldType);
					this.dialogDOMMap.label.val(unescapeHtml(sourceData.label));
					this.dialogDOMMap.placeholder.val(unescapeHtml(sourceData.placeholder));
				}

				if (fieldType === "custom_attachment") {
					this.dialogContainer.find('#attachment_field_config, #FieldLabels .field-name .required_star').removeClass('hide');
					if (typeof sourceData.field_options.formserv_maximum_number_of_files === 'undefined' && typeof sourceData.field_options.max_attachment_limit === 'undefined') {
						this.dialogDOMMap.placeholder.val(this.strings.attachment_placeholder);
						if(this.customFieldOptions.customAttachmentEnabled) {
							this.dialogDOMMap.attachment.all_file_types_radio.prop('checked', true).trigger('change');
							this.dialogDOMMap.attachment.allowed_file_types.select2('val', '');
						} else {
							this.dialogDOMMap.attachment.hint.val(unescapeHtml(this.dialogDOMMap.attachment.hint[0].dataset['defaultValue']));
							this.dialogDOMMap.attachment.formats.val(this.dialogDOMMap.attachment.formats[0].dataset['defaultValue'].split(',')).select2();
						}
						this.dialogDOMMap.attachment.max_files.val('1').select2();
					} else {
						if (this.customFieldOptions.customAttachmentEnabled) {
							this.dialogDOMMap.attachment.all_file_types_radio.prop('checked', !sourceData.field_options.allowed_file_types.length)
							this.dialogDOMMap.attachment.specific_file_types_radio.prop('checked', Boolean(sourceData.field_options.allowed_file_types.length));
							this.dialogDOMMap.attachment.allowed_file_types.select2('val', sourceData.field_options.allowed_file_types);
							this.dialogDOMMap.attachment.max_files.val(sourceData.field_options.max_attachment_limit).select2();
							this.dialogDOMMap.attachment.file_types_autocomplete.toggle(this.dialogDOMMap.attachment.specific_file_types_radio.is(':checked'));
							var errorMessage = sourceData.derived ? I18n.t('js_translations.custom_fields.shared_field_invalid_allowed_file_types') : I18n.t('js_translations.custom_fields.invalid_allowed_file_types')
							this.dialogDOMMap.attachment.attachment_file_types_error.html(errorMessage);
							this.toggleAttachmentSecurityInfoBanner();
							this.validateAttachmentFileTypes();
						} else {

							this.dialogDOMMap.attachment.hint.val(unescapeHtml(sourceData.hint || ''));
							this.dialogDOMMap.attachment.formats.val((sourceData.field_options.formserv_accepted_file_types || '').split(',')).select2();
							this.dialogDOMMap.attachment.max_files.val(sourceData.field_options.formserv_maximum_number_of_files).select2();
						}
						
					}
					jQuery('input[name="customplaceholder"]').closest('.row-fluid').hide();
				} else {
					this.dialogContainer.find('#attachment_field_config').addClass('hide');
					this.dialogContainer.find('#attachment_field_config, #FieldLabels .field-name .required_star').addClass('hide');
				}

				if (this.SourceField.hasClass('notSortable')) {
					this.dialogContainer.find('.reorder-info').removeClass('hide');
				} else {
					this.dialogContainer.find('.reorder-info').addClass('hide');
				}

				if (this.is_task_fields) {
					if (this.isFormulaField) {
						this.dialogContainer.find('#cf_behavior, .required_for_create, .required_for_closure').hide();
					} else {
						this.dialogContainer.find('#cf_behavior, .required_for_create, .required_for_closure').show();
					}
				}

				var fields = [ this.dialogDOMMap.label, this.dialogDOMMap.required, this.dialogDOMMap.placeholder, this.dialogDOMMap.prepopulation_value, this.dialogDOMMap.displayed_to_approver ];
				var bypassEditable = this.customFieldOptions && this.customFieldOptions.editablePropIndependentModule;
				fields.each(function(field){ (sourceData.editable || bypassEditable) ? jQuery(field).removeAttr('disabled') : jQuery(field).prop('disabled', 'true'); });

				// For Vendor fields form, enable the mandatory field check options clickable for default fields
				if((this.enableVendorFieldsCheckOption || this.enableSamFieldsCheckOption || this.is_time_entry_fields || this.is_task_fields) && !sourceData.editable && !(sourceData.name === "name" || sourceData.name === "workspace_id") && !(sourceData.name === "application_type") && !(this.is_time_entry_fields && (sourceData.name=="user_id" || sourceData.name=="executed_at"))
					&& !(this.is_task_fields && sourceData.name == 'title')) {
					jQuery(this.dialogDOMMap.required).removeAttr('disabled');
				}

				// Disable time_spent, executed_at and end_time fields in MSP mode
				if (this.is_time_entry_fields && this.is_msp_mode_enabled && ['time_spent', 'executed_at', 'end_time'].includes(sourceData.name)) {
					jQuery(this.dialogDOMMap.required).prop('disabled', true);
				}

				// Disable PO fields Display in PDF checkbox
				if(this.disablePDFFieldsList) {
					if(this.disablePDFFieldsList.indexOf(sourceData.name) != -1){
						jQuery(this.dialogDOMMap.pdf).prop('disabled', 'disabled');
					}
					else{
						jQuery(this.dialogDOMMap.pdf).removeAttr('disabled');
					}
				}
					
				if(this.customFieldOptions.is_po_fields || this.is_task_fields){
		        	if(sourceData.default){
						this.dialogContainer.find('#dropdown-choices').removeClass('add_bulk_class');
						this.dialogContainer.find('.bulk_btns').hide();
						//Enable mandatory field for department field in Purchase Orders
						if(sourceData.name === 'department_id') {
							jQuery(this.dialogDOMMap.required).removeAttr('disabled');
						}
					}
					else{
						this.dialogContainer.find('#dropdown-choices').addClass('add_bulk_class');
						this.dialogContainer.find('.bulk_btns').show();
					}
			  }					

				this.dialogDOMMap.choices.empty();
				this.dialogContainer.find("#nestedContainer,#nested-selectboxs,#nestedEdit,#NestedFieldLabels").hide();
				// this.dialogContainer.find("#nested-selectboxs").hide();
				// this.dialogContainer.find("#nestedEdit").hide();
				// this.dialogContainer.find("#NestedFieldLabels").hide();
				// this.dialogContainer.find("#StatusFieldChoices").hide();
				// this.dialogContainer.find("#statuschoices").empty();

				if (this.nestedFieldCheck) {
					this.dialogContainer.find("#nestedContainer,#NestedFieldLabels,#nestedEdit").show();
					this.custNestedField = new CustomNestedField(sourceData, {});

					//This will render the free text area for nested field
					if(($(sourceField).data('fresh') && !$(sourceField).data('raw').derived) || !this.enhanceNestedSectionInSR) {
						$('#enhanced-nested-section').html(JST['itil/custom-form/template/nested_field_edit'](sourceData));
						this.escape_unescape_dependent_field
							? this.dialogContainer.find("#nestedTextarea").val(unescapeHtml(DependentSelect.toTreeString(sourceData)))
							: this.dialogContainer.find("#nestedTextarea").val(DependentSelect.toTreeString(sourceData));
					} else {//This will render the nested field in column view with pills
						if(!sourceData.admin_choices) {
							//sourceData will have admin_choices for existing field on load
							//below lines is required for new field when user opens dependent field from wrapper and click done and then try to open it again.
							serviceItemDependencies.normalizeResponse(sourceData);
						}
						$('#enhanced-nested-section').html(JST['itil/custom-form/template/nested_field_column']({
							'obj': sourceData, 
							'modalSelector': '#NewCustomFieldsDialog',
							'modalClass': 'serviceCatCustomFieldsDialog',
							'disableChoiceEdit': sourceData.derived || sourceData.field_options.archived === 'true',
						}));
					}
					$('#enhanced-nested-section').append(JST['itil/custom-form/template/nested_field'](sourceData));

					if(this.enhanceNestedSectionInSR) {
						this.setupSideModal('task-field-side-modal-open');

						var formSubmit = $('#NewCustomFieldsDialog .ui-dialog-form .alignright');
						if(!formSubmit.hasClass('ctrlHolder')) {
							//In nested field, after filling choices, when you click outside, blur event is not triggered, it works when we have ctrlHolder class
							formSubmit.addClass('ctrlHolder enhance-nested-field-footer');
						}
					} else {
						//add choice button is not required in flag disabled case
						$('#nestedEdit #add-new-nested-choices').remove();
					}

					//need to add at the bottom to add events and tab function should work inside textarea
					this.custNestedField.attachEvents();

					this.setnestedFieldLabels(sourceData.fields[0], 2);
					this.dialogContainer.addClass('nested_field_dialog_open');
				} else {
					var choices = sourceData.choices || [];
					self.constructSectionData(this.SourceField, sourceData);
					if ((fieldType === "custom_lookup_bigint" || fieldType === "custom_multi_lookup") && sourceData.choices.length === 0) {
						choices = [{
							value: this.strings.first_choice,
							id: this.strings.first_choice + "0",
							position: 1
						}];
					}
					choices.each(function (item) {
						self.addChoiceinDialog(item, false, self.dialogDOMMap.choices, sourceData, true);
					});
				}
				// this.dialogContainer.find("#NestedFieldLabels").toggle(this.nestedFieldCheck);
				this.dialogContainer.find("#FieldLabels").toggle(!this.nestedFieldCheck);
				this.dialogDOMMap.required.prop("checked", sourceData.required);
				this.dialogDOMMap.pdf.prop("checked", sourceData.field_options.pdf === "true");
				this.dialogDOMMap.visible_in_portal.prop("checked", sourceData.field_options.visible_in_portal === "true");
				this.dialogDOMMap.visible_in_requester_portal.prop("checked", sourceData.field_options.visible_in_portal === "true");
                this.dialogDOMMap.visible_in_agent_portal.prop("checked", sourceData.field_options.visible_in_agent_portal === "true");
				this.dialogDOMMap.visible_in_public.prop("checked", sourceData.field_options.visible_in_public === true);
				this.dialogDOMMap.default_value.prop("checked", !(sourceData.field_options.default_value === "false"));
				this.dialogDOMMap.required_for_create.prop("checked", sourceData.field_options.required_for_create === "true");
				this.dialogDOMMap.required_for_closure.prop("checked", sourceData.field_options.required_for_closure === "true");
				//new checkbox fields for sr item
				this.dialogDOMMap.displayed_to_requester.prop("checked", ( this.editReqItems && sourceData.name == 'requested_for') || sourceData.field_options.displayed_to_requester === "true");
				this.dialogDOMMap.requester_can_edit.prop("checked", sourceData.field_options.requester_can_edit === "true");
				if(this.isDisplayToApproverEnabled && this.customFieldTypeMap[sourceData.type] !== "custom_static_rich_text") {
					this.dialogDOMMap.displayed_to_approver.prop("checked", sourceData.field_options.displayed_to_approver === "true").parent().show();
				}

				if(this.editReqItems && fieldType !== "custom_static_rich_text") { //sr edit erm flag check
					this.dialogDOMMap.displayed_to_requester.prop('disabled', sourceData.name == 'requested_for').parent().show();
					this.dialogDOMMap.requester_can_edit
						.prop("disabled", sourceData.field_options.displayed_to_requester !== "true")
						.parent().show();
					this.dialogDOMMap.visible_in_portal.parent().hide();
				}

				var allLookupFields = ["custom_lookup_bigint", "custom_multi_lookup"];
				if ($.inArray(fieldType, allLookupFields) !== -1) {
					this.dialogDOMMap.look_up_src.parent().find(":radio[value='1']").prop("checked",true)
				}else{
					this.dialogDOMMap.look_up_src.parent().find(":radio[value='0']").prop("checked",true)
				}

				if (this.isFormulaField) {
					var module = 'service_item';
					if (this.is_task_fields) {
						module = 'task';
					}
					FORM_FIELD_UTILS.initializeFormulaFieldConfig({
						dialogContainer: this.dialogContainer,
						sourceData: sourceData,
						sourceField: sourceField,
						fieldTypeToOutputTypeMap: this.fieldTypeToOutputTypeMap,
						formulaPlaceholders: this.formulaPlaceholders,
						unescapeHtml: unescapeHtml,
						module: module
					});
				} else {
					FORM_FIELD_UTILS.hideFormulaFieldConfig(this.dialogContainer);
				}

				//	this.dialogDOMMap.look_up_src.attr("checked", sourceData.field_options.visible_in_public === "true");
				this.dialogDOMMap.date_only.prop("checked", !(sourceData.field_options.date_only == "true"));
				// this.dialogDOMMap.required_for_closure.attr("checked", sourceData.required_for_closure); Need to check whether we need this
				this.dialogContainer.find("#DropFieldChoices, #dropdown-choice-duplicate").hide();
				// this.dialogContainer.find("#AgentMandatory").hide();
				// this.dialogContainer.find("#AgentMandatory").parent().parent().siblings("h3").hide();
				// this.dialogContainer.find("#CustomerConditions").hide();
				// this.dialogContainer.find("#req_field_options").show();
				// this.dialogContainer.find("#agent_cc_field").show();
				// this.dialogContainer.find("#AssetStateFieldChoices").hide();
				// this.dialogContainer.find("#AssetStateFieldChoices #addchoice").hide();

				// if(this.customFieldTypeMap[sourceData.type] != "default_requester"){
				//    this.dialogContainer.find("#AgentMandatory").show();
				//    //this.dialogContainer.find("#AgentMandatory").parent().parent().siblings("h3").show();
				//    this.dialogContainer.find("#CustomerConditions").show();
				//    this.dialogContainer.find("#req_field_options").hide();
				//    this.dialogContainer.find("#agent_cc_field").hide();
				// }

				// if (/^default/.test(customFieldTypeMap[sourceData.type])){
				//   this.dialogDOMMap.label.attr("disabled", true);
				//   this.dialogDOMMap.label.addClass("disabled");
				//   this.dialogContainer.find('#DeleteField').hide();
				// } else {
				//   this.dialogDOMMap.label.attr("disabled", false);
				//   this.dialogDOMMap.label.removeClass("disabled");
				//   this.dialogContainer.find('#DeleteField').show();
				// }
				// if(this.customFieldTypeMap[sourceData.type] == "default_asset_state" || this.customFieldTypeMap[sourceData.type] == "default_product")  {
				//   this.dialogDOMMap.required.attr("disabled", true);
				//   this.dialogDOMMap.required.addClass("disabled");
				// } else  {
				//   this.dialogDOMMap.required.attr("disabled", false);
				//   this.dialogDOMMap.visible_in_portal.attr("disabled", false);
				//   this.dialogDOMMap.date_only.attr("disabled", false);
				//   this.dialogDOMMap.required.removeClass("disabled");
				//   this.dialogDOMMap.visible_in_portal.removeClass("disabled");
				//   this.dialogDOMMap.date_only.removeClass("disabled");
				// }
				//if((sourceData.col_type == 'dropdown' && !this.nestedFieldCheck ) || customFieldTypeMap[sourceData.type] == "custom_dropdown") {
				this.dialogContainer.find(".lookup-wrapper,.lookup-source,.is_visible_public").hide();

				if (($.inArray(fieldType, ddFieldList) !== -1 || fieldType === "custom_multi_select_dropdown" || fieldType === "custom_multi_lookup")
						&& !this.nestedFieldCheck) {
					this.initLookupChange(sourceData, $(sourceField).data('empty_id'));
					var $dropChoices = this.dialogContainer.find("#DropFieldChoices");

					// Updating the data-attribute to skip empty-choices validation while saving the dropdown
					if(sourceData.field_options.allow_empty_choices === "true") {
						$dropChoices.find("#ChoiceListValidation").data('allow_empty_choices', "true");
					}else {
						$dropChoices.find("#ChoiceListValidation").data('allow_empty_choices', null).removeData('allow_empty_choices');
					}
					var $dropdownText = $dropChoices.find("input[type='text']");
					var $dropdownEdits = $dropChoices.find(".addchoice, .deleteChoice, .ficon-reorder1, #addchoice, #bottom-level-addchoice");

					if(sourceField.data("isSection") !== true && !this.isStatusFieldWithCustomChoice){
						if(sourceData.editable) {
							$dropdownText.removeAttr("disabled");
							$dropdownEdits.removeClass("disabled").removeAttr("disabled");
						} else {
							$dropdownText.prop("disabled", "true");
							$dropdownEdits.addClass("disabled").prop("disabled", "true");
						}
					}

					/*check if Lookup or drop down and then checkbox based on type */
					if($.inArray(fieldType, ["custom_lookup_bigint", "custom_multi_lookup"]) !== -1){
						this.dialogContainer.find(".lookup-source,.is_visible_public").show();
						this.dialogContainer.find(".look-DropFieldChoices,#addchoice").hide();
						$("#custom_dynamic").prop("checked", true);
					}
					else if ($.inArray(fieldType, ["custom_dropdown", "custom_multi_select_dropdown"]) !== -1){
						$("#custom_static").prop("checked", true);
						this.dialogContainer.find(".lookup-source,.is_visible_public").hide();
						if(!(this.is_sam_fields && sourceData.default == true)) {
							this.dialogContainer.find(".look-DropFieldChoices,#addchoice").show();
						}
					}

					if ($(sourceField).data('empty_id')) {
						//populate create condtion to show both lookup and drop down
						this.dialogContainer.find(".lookup-wrapper").show();
						this.dialogContainer.find(".lookup_chkbox").prop('disabled', this.checkLookupLimit($.inArray(fieldType, allLookupFields) !== -1) >= this.maxLookupLimit);

						//only trigger if condtions are empty
						if (typeof (sourceData.field_options.conditions) === 'undefined') {
							jQuery('select.data-source').select2('val', '1').trigger('change');
						}

					}

					var chkSameAsAgent = this.dialogContainer.find('select.data-source').closest('.lookup-source').find('#same-as-agent');
					if( sourceData.field_options.same_as_agent === 'true' ||
						Array.isArray(sourceData.field_options.conditions) ||
						(sourceData.field_options.same_as_agent === undefined && sourceData.action === 'create') ) {
						chkSameAsAgent.prop('checked', true);
					} else if(sourceData.field_options.same_as_agent === 'false') {
						chkSameAsAgent.prop('checked', false);
					}

					if (fieldType === "custom_lookup_bigint" || fieldType === "custom_dropdown" ||  fieldType === "custom_multi_select_dropdown" || fieldType === "custom_multi_lookup") {
						this.lookupFilterEditData = $(sourceField).data('empty_id') ? sourceData.field_options.conditions : {};
						FORM_FIELD_UTILS.initLookupFiter(this.dialogContainer, this.lookupFilterEditData, this.loadedLookupFilters, { 'module': this.moduleName, 'is_sr_lookup': true, 'isSharedCatalog': this.isSharedCatalog, 'searchableFieldsResultsKeyMap': this.searchableFieldsResultsKeyMap, 'catalogItemId': this.catalogItemId, 'fieldName': $(sourceField).data('raw').name}, function() {this.disableLookupFiltersEdit(sourceData.derived || sourceData.field_options.archived === 'true');}.bind(this));
					}
					this.dialogContainer.find('select').select2("destroy");
					this.dialogContainer.find(".data-source").select2();
					this.dialogContainer.find(".sub-data-source").select2();
					jQuery(document).off("change",'.data-source').on("change",'.data-source', jQuery.proxy(function (e) {
								if(this.canShowLookupInfoBanner) {
									this.showLookupInfoBanner(jQuery('select.data-source').val());
								}
								FORM_FIELD_UTILS.initLookupFiter(this.dialogContainer, this.lookupFilterEditData, this.loadedLookupFilters, { 'module': this.moduleName, 'is_sr_lookup': true, 'isSharedCatalog': this.isSharedCatalog, 'searchableFieldsResultsKeyMap': this.searchableFieldsResultsKeyMap, 'catalogItemId': this.catalogItemId, 'fieldName': this.SourceField && this.SourceField.data('raw') && this.SourceField.data('raw').name }, function() {this.disableLookupFiltersEdit(sourceData.derived || sourceData.field_options.archived === 'true');}.bind(this));
							},this));
					}
					this.dialogContainer.off("change",'.sub-data-source').on("change",'.sub-data-source', jQuery.proxy(function (e) {
						FORM_FIELD_UTILS.initLookupFiter(this.dialogContainer, this.lookupFilterEditData, this.loadedLookupFilters, { 'module': this.moduleName, 'is_sr_lookup': true, 'isSharedCatalog': this.isSharedCatalog, 'searchableFieldsResultsKeyMap': this.searchableFieldsResultsKeyMap, 'catalogItemId': this.catalogItemId, 'fieldName': this.SourceField && this.SourceField.data('raw') && this.SourceField.data('raw').name }, function() {this.disableLookupFiltersEdit(sourceData.derived);}.bind(this));
					}, this));

					if(this.moduleName == 'employee_offboarding' && this.customDisabledFields.length) {
						if(this.customDisabledFields.includes(sourceData.name)) {
							this.dialogDOMMap.label.removeAttr('disabled');
						}
					}

					// Show source field options for default field if field_options.internal key exist and custom flag is false
					if(!sourceData.custom && sourceData.field_options.internal !== undefined) {
						this.dialogDOMMap.label.removeAttr('disabled');
						this.dialogContainer.find(".lookup-source").hide();
						this.dialogContainer.find(".sub-data-source-container").hide();
						this.dialogContainer
							.find('#default-field-source')
							.show()
							.find(":radio[value='"+ sourceData.field_options.internal +"']").prop("checked",true);
					} else {
						this.dialogContainer.find('#default-field-source').hide();
					}

					// disable Label/checkbox and show API config for service item default requester_for field
					if (!sourceData.custom && sourceData.module && sourceData.module == 'catalog_item' && fieldType == "custom_lookup_bigint" && sourceData.name == "requested_for"){
						API_LOOKUP_UTILS.editEvents({
							container: this.dialogContainer,
							sourceData: sourceData
						});
						if(this.openFieldPropsInASlider && this.show_field_limit) {
							this.dialogContainer.find("#field-type-limit-custom_dropdown").text(I18n.t('js_translations.fields_left', {'count': this.fieldsMaxCount[fieldType]}) );
							this.dialogContainer.find('#dropdown_title .cf_heading_label').text(sourceData.label);
						}
					}else{
						jQuery('#Commitfieldtype').removeClass('disabled');
						jQuery('.resp-dropdown').find(':input.required').removeClass('required')
						this.dialogContainer.find('.data-source').removeClass('disabled');
						this.dialogContainer.removeClass('requested-for-dialog');
						this.dialogContainer.find("#FieldLabels").toggle(!this.nestedFieldCheck);
						this.dialogContainer.find(".agent_required, .visible_in_portal, input[name|='customlabel']").removeClass('disabled');
						this.dialogContainer.find('#cf_behavior').removeClass('requested-for-behaviour');
						this.dialogContainer.find(".requested-for-helptext, #rest_config_btn, .api-rest-btn, #rest_api_container, .requested-for-override, #change_secret").hide();
					}
					//Hide drop down options for default currency and vendor po fields
					if (sourceData.default  &&
						this.customFieldOptions.is_po_fields &&
						['currency_code','vendor_id','department_id','workspace_id'].indexOf(sourceData.name) > -1) {
						this.dialogContainer.find("#DropFieldChoices").hide();
					}
					//Hide options for default time entry fields
					
					if(this.is_time_entry_fields) {
						var isMSPWorkTypeField = this.is_msp_mode_enabled && sourceData.name === 'work_type';;
						if (isMSPWorkTypeField) {
							this.dialogContainer.find("#DropFieldChoices").show();
							// this.dialogContainer.find("#FieldLabels input").prop("disabled", "true");
				
							var dropdownEdits = $dropChoices.find(".addchoice, .ficon-reorder1, #add_text");
							dropdownEdits.removeClass("disabled").removeAttr("disabled");

							this.dialogContainer.find('#dropdown-choices .customchoices .dd_choice_field input')
								.prop('disabled', false)
								.siblings('.rounded-minus-icon')
								.removeClass('disabled');

						} else if (sourceData.default) {
							this.dialogContainer.find("#DropFieldChoices").hide();
						}
					}
					//Hide dropdown options for group in task custom fields
					if(this.is_task_fields && sourceData.default && ( sourceData.name === 'group_id' || sourceData.name === 'owner_id')){
						this.dialogContainer.find("#DropFieldChoices").hide();
					}
					if(this.is_task_fields) {
						var disableAllOptions = sourceData.name == "title" || sourceData.name == "workspace_id";

						if(this.isStatusFieldWithCustomChoice) {
							$('.toggle_status_field').itoggle({
								checkedLabel: "On",
								uncheckedLabel: "Off"
							});
							$('body').addClass("task-field-side-modal-open").append("<div class='modal-backdrop fade in'></div>");
							$('#task_fields .dialog-panel').addClass('side-modal').removeClass('sidepanel');
							$('#task_fields .alignright').addClass('modal-footer');
							$('.toggle_status_field, #task_fields #bottom-level-addchoice, #task_fields #DropFieldChoices .toggle-timer').removeClass('hide');
							$('#bottom-level-addchoice').toggleClass('disabled', sourceData.choices.length >= 50);
							$('#task_fields #dropdown_title .pull-right').addClass('ficon-close-pane').removeClass('ficon-close1');
						}

						this.dialogContainer.find(".agent_required").hide();
						this.dialogContainer.find("input#required_for_create").prop('disabled', disableAllOptions);
						this.dialogContainer.find("input#required_for_closure").prop('disabled', disableAllOptions);

						if(disableAllOptions) {
							this.dialogContainer.find("#DropFieldChoices").hide();
						}
					}

					if (this.openFieldPropsInASlider) {
						this.setupSideModal('new-custom-field-side-modal-open');
	
						var currentLabel = fieldType === "custom_static_rich_text" ? unescapeHtml(sourceData.field_options.content_name) : unescapeHtml(sourceData.label);
						if (currentLabel) {
							var fieldTypeForTitle = this.isFormulaField ? "custom_formula" : (this.customFieldTypeMap[sourceData.type] || fieldType);
							var fieldTitle = this.nestedFieldCheck ? this.dialogContainer.find("#dependent_title") : this.dialogContainer.find(this.dialogBannerMap[fieldTypeForTitle]);
							if (fieldTitle.length) {
								fieldTitle.find('.cf_heading_label').text(currentLabel);
							}
						}
					}

					var isFieldArchived = sourceData.field_options.archived === 'true';
					if(sourceData.derived || isFieldArchived) {
						var $dropdownContainer = this.dialogContainer.find("#DropFieldChoices");
						var $nestedContainer = this.dialogContainer.find("#enhanced-nested-section");
						var disabledSharedFields = [ 
							this.dialogDOMMap.label,
							this.dialogDOMMap.placeholder,
							this.dialogDOMMap.prepopulation_value,
							this.dialogContainer.find('#NestedFieldLabels input[type="text"]'),// all three labels
							$dropdownContainer.find('input[type="text"]'),
							$nestedContainer.find('.option-input'),
							this.dialogContainer.find('#same-as-agent'),
							this.dialogContainer.find('#nestedTextarea'),
							this.dialogContainer.find('#date_only'),
							this.dialogDOMMap.attachment.all_file_types_radio,
							this.dialogDOMMap.attachment.specific_file_types_radio,
							this.dialogDOMMap.attachment.allowed_file_types,
							this.dialogDOMMap.attachment.max_files
						];
						
						//Disable content field (Redactor editor) for derived fields
						if(this.customFieldTypeMap[sourceData.type] === "custom_static_rich_text") {
							var $contentDetail = this.dialogContainer.find(".content-details-sr");
							$contentDetail.addClass('disabled');
							// Get access to the Redactor instance & Disable the editor contenteditable attribute
							$contentDetail.find('.redactor_editor').attr('contenteditable', false);
						}
						
						disabledSharedFields.each(function(field){ jQuery(field).prop('disabled', 'true'); });
						if(isFieldArchived) {
							this.disablePropsForArchiveFieldEditing();
						}
					}
			} catch (e) {
				alert(e);
				console.error(e);
			}
		},

		disablePropsForArchiveFieldEditing: function() {
			var self = this;
			if(this.dialogDOMMap) {
				['required', 'requester_can_edit', 'displayed_to_requester', 'displayed_to_approver', 'visible_in_portal', 'required_for_create', 'required_for_closure', 'visible_in_portal', 'visible_in_agent_portal', 'visible_in_public', 'visible_in_requester_portal'].forEach(function(field){
					jQuery(self.dialogDOMMap[field]).prop('disabled', 'true');
				});
			}
			this.dialogContainer.find(".expr-body, input[name|='formula-hint']").addClass('disabled');
		},

		disableLookupFiltersEdit: function(shouldDisable) {
			if(!shouldDisable) return;
			this.dialogContainer.find('.lookup-source .lookup-conditions .filter').addClass('disabled');
			this.dialogContainer.find('.lookup-source .lookup-conditions .filter .filter-input').remove();
		},

		setnestedFieldLabels: function (field, level) {
			var $agentLevelLabel = this.dialogContainer.find("#agentlevel" + level + "label");
			((field.action && field.action != "delete") || field.action == undefined ) && field.label ? $agentLevelLabel.val(unescapeHtml(field.label)) : "";
			if (field.fields.length) {
				this.setnestedFieldLabels(field.fields[0], level + 1);
			}
		},

		saveNestedFieldLabels: function (sourceData, level) {
			var label_val = escapeHtml(this.dialogContainer.find("#agentlevel" + level + "label").val());
			sourceData.label = label_val == "" ? sourceData.label	 : label_val;
			sourceData.required = this.dialogDOMMap.required.prop("checked");
			if (sourceData.fields[0])
				this.saveNestedFieldLabels(sourceData.fields[0], level + 1);
		},

		/**
		 * 
		 * @param {*} sourceFieldData raw data from existing/new field data
		 * @param {*} updatedData modified field data which have additional property admin_choices from plugin
		 * 
		 * This function deals with nested field which has only 2 levels so far.
		 * When use adds a 3rd level choice for any of the 1st->2nd level choice, we need to create a fresh field for 3rd level to store in db.
		 * Function loops through all the choices and checks for any new choice entry at the 3rd level
		 * If new choice entry is found, it creates a fresh field entry for 3rd level field and adds it to the updatedData
		 */
		level3FreshFieldProperties: function(updatedFieldData) {
			try {
				var level = 3;
				var thirdLevelFieldCreated = false;
				for(var i = 0; i < updatedFieldData.admin_choices.length && !thirdLevelFieldCreated; i++) {//Loop through the first level choices
					var updatedFieldDataFirstLvlChoice = updatedFieldData.admin_choices[i];

					// Go through all 2nd level choices of the first level choice
					for (var j = 0; j < updatedFieldDataFirstLvlChoice.nested_options.length && !thirdLevelFieldCreated; j++) {
						var updatedFieldDataSecondLvlChoice = updatedFieldDataFirstLvlChoice.nested_options[j];
						// Check for new 3rd level choice addition
						if (updatedFieldDataSecondLvlChoice && updatedFieldDataSecondLvlChoice.nested_options[0]) {
							// create a fresh field entry for 3rd level
							var newField = this.getFreshField('nested_field', 'custom_dropdown', level);
							this.saveNestedFieldLabels(newField, level);
							updatedFieldData.fields[0].fields[0] = newField; //add 3rd level nested field entry
							//Once you create a field entry for the 3rd level field, no need to go through other choices
							thirdLevelFieldCreated = true;
							break;
						}
					}
				}
			} catch (e) {
				console.error("Error while creating a new 3rd level fresh field:", e);
			}
		},
		saveDataObj: function (sourceField) {
			if (sourceField !== null) {
				var sourceFieldData = jQuery(sourceField).data("raw");
				var sourceData = $.extend(true, {}, sourceFieldData);
				// _field_type = customFieldTypeMap[sourceData.get("type")];
				// sourceData.set("name"                  , dialogDOMMap.label.val());
				if(this.customFieldTypeMap[sourceData.type] === "custom_static_rich_text"){
					sourceData.field_options.content_name = escapeHtml(this.dialogDOMMap.label.val());
					var sanitizedHtml = DOMPurify.sanitize(this.dialogContainer.find("div.redactor_editor").html());
					// Adding NBSP for content fields when user wants description to be empty.
					sourceData.label = escapeHtml(sanitizedHtml) || "&amp;nbsp;";
			    }
                else{

				sourceData.label = escapeHtml(this.dialogDOMMap.label.val());
				sourceData.placeholder = escapeHtml(this.dialogDOMMap.placeholder.val());
				sourceData.required = this.dialogDOMMap.required.prop("checked");

				if (this.hasPrePopulateFeature && this.supportedPrePopulateFields.includes(this.customFieldTypeMap[sourceData.type])) {
          sourceData.field_options.prepopulation_value = escapeHtml(this.dialogDOMMap.prepopulation_value.val());
        }

			    	if (this.customFieldTypeMap[sourceData.type] === "custom_attachment") {
						if (this.customFieldOptions.customAttachmentEnabled) {
							var allowedFileTypes = this.dialogDOMMap.attachment.allowed_file_types.select2('val');
							sourceData.hint = generic_form_builder.generateHintMsg(allowedFileTypes, 4);
							sourceData.field_options.allowed_file_types = allowedFileTypes;
							sourceData.field_options.max_attachment_limit = this.dialogDOMMap.attachment.max_files.val();
						} else{
							var acceptedFileTypes = this.dialogDOMMap.attachment.formats.val()
						    if (acceptedFileTypes.indexOf('jpeg') !== -1) {
							  // Add 'jpg' if 'jpeg' is present
							  acceptedFileTypes.push('jpg');
						    }
							sourceData.hint = escapeHtml(this.dialogDOMMap.attachment.hint.val());
							sourceData.field_options.formserv_accepted_file_types = (acceptedFileTypes || []).join(',');
							sourceData.field_options.formserv_maximum_number_of_files = this.dialogDOMMap.attachment.max_files.val();
						}
						
			    	}
			}
				this.setAction(sourceData, "edit");
				//While saving the field, we are actually setting the value for displayed_to_approver
				if(this.isDisplayToApproverEnabled) {
					sourceData.field_options.displayed_to_approver = this.dialogDOMMap.displayed_to_approver.prop("checked").toString();
				}

				if(this.moduleName === 'service_catalog' && sourceData.action === 'edit' && this.modified) {
					sourceData.modified = true;
				}
				if(this.moduleName === 'service_catalog' && this.outdate_translation) {
					$('#outdate_translation').val(true)
				}
				// generic_form_builder.construct_agent_sr_text(sourceData.toObject());
				// var sourceObj = sourceData.toObject();
				if(sourceData && sourceData.cachedChoices){
					delete sourceData.cachedChoices;
				}

				if (this.nestedFieldCheck) {
					// this.setNestedFields(sourceData);
					this.saveNestedFieldLabels(sourceData, 1);
					sourceData.admin_choices = jQuery('#NewCustomFieldsDialog').find('#nested_column_data').data('choices');

					/**
					 * If we have existing nested field with 2 levels, when you tried to edit and add third level, respective field properties won't be there.
					 * We have to add those new field properties under third level
					 * sourceFieldData -> Existing data for the field
					 * sourceData -> Updated data for the field(from side modal field properties)
					 * !sourceData.fields[0].fields[0] -> 3rd level field existence in db
					 */
					if(this.enhanceNestedSectionInSR && sourceFieldData.admin_choices && sourceData.admin_choices && !sourceData.fields[0].fields[0]) {
						this.level3FreshFieldProperties(sourceData);
					}

					//sourceField data will be fresh only when we click dependent section from wrapper
					//sourceData.admin_choices will not have value only when enhanceNestedSectionInSR flag enabled and clicking dependent section from wrapper
					//Below code will process the textarea value and convert it to tree object
					if((!sourceData.admin_choices && $(sourceField).data('fresh') && !$(sourceField).data('raw').derived) || !this.enhanceNestedSectionInSR) {
						this.escape_unescape_dependent_field
							? DependentSelect.toTreeObject(DependentSelect.sanitizeString(escapeHtml(this.dialogContainer.find("#nestedTextarea").val())), sourceData)
							: DependentSelect.toTreeObject(DependentSelect.sanitizeString(this.dialogContainer.find("#nestedTextarea").val()), sourceData);
						// sourceObj.label = escapeHtml(dialogContainer.find("#agentlevel1label").val());
					}
					// sourceData.set("choices", self.nestedTree.toArray());
				} else {
					sourceData.choices = this.getAllChoices(this.dialogDOMMap.choices);
					if (this.moduleName === 'service_catalog' && sourceFieldData && sourceFieldData.choices) {
						this.mergeCatalogPicklistChoiceMetadata(sourceData.choices, sourceFieldData.choices);
					}
					var fieldType = this.customFieldTypeMap[sourceData.type];
					var fTypesList = ["custom_dropdown", "custom_lookup_bigint", "custom_multi_lookup", "custom_multi_select_dropdown"];
					var pairMap = { "custom_dropdown": "custom_lookup_bigint", "custom_multi_select_dropdown": "custom_multi_lookup" };
					var pairMapInvert = _.invert(pairMap);
					if (jQuery.inArray(fieldType, fTypesList) !== -1) {
						if (this.dialogDOMMap.look_up_src.parent().find(":checked").val() === "1") {
							sourceData.type = this.customFieldTypeMapInverse[pairMap[fieldType] || fieldType];
							sourceData.field_options.data_source = this.dialogContainer.find("select.data-source").val();
							if(sourceData.field_options.data_source === 'd42_inventory') {
								var subDataSource = this.dialogContainer.find("select.sub-data-source").val();
								sourceData.field_options.data_source = subDataSource;
							}
							if (sourceData.field_options.data_source !== '1') {
								var $conditionCriteria = this.dialogContainer.find("select.data-source").closest('.lookup-source').find('#condition-criteria');
								sourceData.field_options.conditions = $conditionCriteria.conditionFilter({
									'get_data': true,
									'fieldsJSON': selectedFiltersList,
									'meta_data': [],
									'nestedLocations': ['location_id'],
									'search_urls': FORM_FIELD_UTILS.dataSourcelinks,
									'captureAutocompleteText': true,
									'isLookupFilterMultiSelect': this.isSharedCatalog,
									'searchable_fields': FORM_FIELD_UTILS.autocompleteEnabled,
									'unique_selection': true,
									'multilevel_nested_field': true,
									ops_list: {
										'choicelist': ['is'],
										'nestedlist': ['is']
									}
								});
								var $reqConditionCriteria = this.dialogContainer.find("select.data-source").closest('.lookup-source').find('#req-condition-criteria');
								if($reqConditionCriteria.length > 0 && sourceData.name !== 'requested_for'){
									var agent_conditions = sourceData.field_options.conditions;
									sourceData.field_options.conditions = {};
									sourceData.field_options.conditions["agent"] = agent_conditions;	
									var sameAsAgent = this.dialogContainer.find("select.data-source").closest('.lookup-source').find('#same-as-agent:checked');
									if(sameAsAgent.length > 0){
										sourceData.field_options.conditions["requester"] = sourceData.field_options.conditions["agent"];
										sourceData.field_options["same_as_agent"] = "true";
									}else{
										sourceData.field_options["same_as_agent"] = "false";
										sourceData.field_options.conditions["requester"] = $reqConditionCriteria.conditionFilter({
											'get_data': true,
											'fieldsJSON': selectedFiltersList,
											'meta_data': [],
											'nestedLocations': ['location_id'],
											'search_urls': FORM_FIELD_UTILS.dataSourcelinks,
											'captureAutocompleteText': true,
											'isLookupFilterMultiSelect': this.isSharedCatalog,
											'searchable_fields': FORM_FIELD_UTILS.autocompleteEnabled,
											'unique_selection': true,
											'multilevel_nested_field': true,
											ops_list: {
												'choicelist': ['is'],
												'nestedlist': ['is']
											}
										});
									}
								}
							}
							sourceData.choices = [];
						} else if (this.dialogDOMMap.look_up_src.parent().find(":checked").val() === "0") {
							sourceData.type = this.customFieldTypeMapInverse[pairMapInvert[fieldType] || fieldType];
						}
					}

				}

				sourceData.field_options.pdf = this.dialogDOMMap.pdf.prop("checked").toString();
				sourceData.field_options.visible_in_portal = this.dialogDOMMap.visible_in_portal.prop("checked").toString();
				sourceData.field_options.visible_in_public = this.dialogDOMMap.visible_in_public.prop("checked");
				sourceData.field_options.required_for_create = this.dialogDOMMap.required_for_create.prop("checked").toString();;
				sourceData.field_options.required_for_closure = this.dialogDOMMap.required_for_closure.prop("checked").toString();;

				if (this.customFieldTypeMap[sourceData.type] === "custom_static_rich_text") {
				  sourceData.field_options.visible_in_portal = this.dialogDOMMap.visible_in_requester_portal.prop("checked").toString();
				  sourceData.field_options.visible_in_agent_portal = this.dialogDOMMap.visible_in_agent_portal.prop("checked").toString();
				  if(this.editReqItems) {
					sourceData.field_options.displayed_to_requester = sourceData.field_options.visible_in_portal;
					sourceData.field_options.requester_can_edit = sourceData.field_options.visible_in_portal;
				  }
				}
				if(this.is_time_entry_fields && sourceData.name === "billable"){
					sourceData.field_options.default_value = this.dialogDOMMap.default_value.prop("checked");
				}
				
				if (!sourceData.custom && sourceData.field_options.internal !== undefined) {
					sourceData.field_options.internal = this.dialogContainer.find('#default-field-source input[type=radio]:checked').val();
				}

				if (!this.dialogDOMMap.date_only.prop("checked")) {
					sourceData.field_options.date_only = true.toString();
				} else {
					delete sourceData.field_options.date_only;
				}

				if (this.isFormulaField) {
					sourceData.field_options.formula = "true";
					sourceData.field_options.help_text = escapeHtml(this.dialogContainer.find('input[name="formula-hint"]').val()).trim();
					sourceData.field_options.expr = this.dialogContainer.find('textarea[name="exp_body"]').val();
					
					var outputType = this.dialogContainer.find('select[name="output_type"]').val();
					var fieldType = this.outputTypeToFieldTypeMap[outputType];

					if(outputType === 'date_time' || outputType === 'date') {
						// Task: custom_date (1018); SR/Catalog: custom_date_time (1007) with date_only
						fieldType = this.is_task_fields ? this.customFieldTypeMapInverse['custom_date'] : this.customFieldTypeMapInverse['custom_date_time'];
					}

					if (outputType === 'date') {
						sourceData.field_options.date_only = "true";
					} else {
						delete sourceData.field_options.date_only;
					}

					sourceData.type = fieldType;
				}

				if(this.editReqItems && this.customFieldTypeMap[sourceData.type] !== "custom_static_rich_text") { //erm flag check for service request
					sourceData.field_options.displayed_to_requester = this.dialogDOMMap.displayed_to_requester.prop("checked").toString();
					sourceData.field_options.requester_can_edit = this.dialogDOMMap.requester_can_edit.prop("checked").toString();
					sourceData.field_options.visible_in_portal = sourceData.field_options.displayed_to_requester;
				}

				sourceData.field_options.section_info = sourceFieldData.field_options.section_info ? sourceFieldData.field_options.section_info : null;
				this.constructSectionData(sourceField, sourceData);

				var newOptions = $.extend(true, {}, this.customFieldOptions);
				newOptions.container = sourceField;
				newOptions.replace_container = true;
				this.fieldValidationService.updateFieldOptions.call(this.fieldValidationService, sourceData);
				generic_form_builder.init_cf(sourceData, this.customFieldTypeMap, newOptions, "");
				this.constructSections(sourceData , $(sourceField));
				var customEventType = ($(sourceField).data("fresh"))?"fieldAdded":"fieldModified";
				$(sourceField).data("fresh", false);
				if (sourceData.module && sourceData.module == 'catalog_item' && sourceData.name == 'requested_for'){
					var obj = {
							"conditions": ItilUtil.jsonStringifyWrapper(sourceData.field_options.conditions),
							"data_source": "5",
							'override_config': this.dialogContainer.find('input[name|="override_config"]').is(':checked'),
							'api_config': {}
						}
					var extLookup = jQuery('.requested-for-dialog :visible').serializeObject();
					if(extLookup['end_point'] !== undefined && extLookup['end_point'] !== ''){
						var headersHash = {},
							testParams = {};
						jQuery('.list-header-rows .header_data_row').each( function(index, element){
							headersHash[jQuery(element).find('.header_key_specific').val()] = jQuery(element).find('.header_value_specific').val();
						});
						obj['api_config'] = {
							'domain': extLookup['end_point'],
							'credential_id': extLookup['credential'],
							'credential_display_name': jQuery('#credential').select2('data') && jQuery('#credential').select2('data')['name'],
							'authentication':{
								'auth_type': extLookup['auth_type'],
								'auth_key': extLookup['auth_key'],
								'auth_value': extLookup['auth_value']
							},
							'headers': headersHash,
							'external_map_attr': jQuery('input.resp_fields').select2('data'),
							'fs_map_attr': jQuery('input.user_fields').select2('data'),
							'display_attr': jQuery('input.display_values').select2('data')
						}
					}
					jQuery.extend(sourceData.field_options, obj);
					jQuery('#requested_for_config').data({'raw': sourceData, 'raw_data': obj});
					jQuery('#requested_for-placeholder-close').click();
				}
				$(this.formContainer).trigger(customEventType, sourceField);
			}
		},
		
		destroy: function() {
			this.detachEvents();
			this.displayContainer.find('.ui-form li').empty().remove();
		},

		removeFields: function() {
			this.displayContainer.find('.ui-form li').empty().remove();
		},
		
		updateOptions: function(options) {
			for(var opt in options)
				if(this[opt] != undefined && typeof this[opt] != 'function') this[opt] = options[opt];
		},

		/**
		 * After getAllChoices(), copy internal_name (and field_id) from the prior payload by choice id.
		 * The DOM only has labels/ids; omitting internal_name makes formserv regenerate api_names and
		 * breaks catalog sync when choices needed suffixes (e.g. __1). We key off id, not label, so
		 * renames still count as updates.
		 */
		mergeCatalogPicklistChoiceMetadata: function (newChoices, previousChoices) {
			if (!newChoices || !previousChoices || !previousChoices.length) {
				return;
			}
			var prevById = {};
			previousChoices.forEach(function (ch) {
				if (ch && ch.id != null && ch.id !== '') {
					prevById[String(ch.id)] = ch;
				}
			});
			newChoices.forEach(function (choice) {
				if (!choice || choice.id == null || choice.id === '') {
					return;
				}
				var prev = prevById[String(choice.id)];
				if (!prev) {
					return;
				}
				if (prev.internal_name) {
					choice.internal_name = prev.internal_name;
				}
				if (prev.field_id) {
					choice.field_id = prev.field_id;
				}
			});
		},

		getChoiceValues: function(sourceData, cachedChoices) {
			var availChoices = cachedChoices || this.getAllChoices(this.dialogDOMMap.choices) || [];
			var choiceHash = {};
			availChoices.forEach(function (choice) {
				if (choice._destroy === undefined)
				   choiceHash[choice.value] = true;
			});
			if(sourceData){
				sourceData.cachedChoices = choiceHash;
			}
			return choiceHash;
		},

		hideDeleteIconForDefaultFields: function(listItem) {
			var deleteIcon = listItem.find('.delete-field');
			if(!deleteIcon.length) {
				listItem.append("<div class='delete_wrapper options-wrapper tooltip delete-field options disabled' data-offset='-10' title='"+(I18n.t("js_translations.default_field_delete_disabled_msg"))+"' ><i class='icon-trash'></i></div>")
			}
		},
		toggleInlineFroalaEditor: function() {
			this.dialogContainer.find('#dp-bulk-edit-btn').toggleClass('hide');
			this.dialogContainer.find('#dp-hide-bulk-edit-btn').toggleClass('hide');
			this.dialogContainer.find('.bulkDropdownInlineEditor').toggleClass('hide');
		}
	};
})(jQuery);
