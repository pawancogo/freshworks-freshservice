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

		/* Constants */
		this.customFieldTypeMap        = options.custom_field_type_map;
		this.customFieldTypeMapInverse = options.custom_field_type_map_inverse;

		/* Optional callback to be called after checkFieldCount() */
		this.checkFieldCountCallBack = options.checkFieldCountCallBack;

		this.custom_fields_container_class = options.custom_fields_container_class || '';

		/* This callback will be called during sorting in the stop callback to show any confirm modal etc.. */
		this.sortingConfirmModalCallback = options.sortingConfirmModal;

	/* Dialog elements config */
		this.dialogDOMMap = {
			field_type			: this.dialogContainer.find('input[name|="customtype"]'),
			label				: this.dialogContainer.find('input[name|="customlabel_agent"]'),
			label_in_portal	: this.dialogContainer.find('input[name|="customlabel_requester"]'),
			visible_in_portal   : this.dialogContainer.find('input[name|="visible_in_portal"]'),
			required_for_agent: this.dialogContainer.find('input[name |= "agentrequired"]'),
			required_in_portal: this.dialogContainer.find('input[name |= "requester_required"]'),
			editable_in_portal: this.dialogContainer.find('input[name |= "make_it_editable"]'),
			editable_in_signup: this.dialogContainer.find('input[name |= "make_it_editable_signup"]'),
			choices				: this.dialogContainer.find('div[name|="customchoices"]'),
			date_only			: this.dialogContainer.find('input[name|="date_only"]')
		};

		this.strings = {
			untitled		  : I18n.t("js_translations.custom_fields.untitled"),
			first_choice	  : I18n.t("js_translations.custom_fields.first_choice"),
			no_choice_message : I18n.t("js_translations.custom_fields.no_choice_message"),
			confirm_delete    : I18n.t("js_translations.custom_fields.confirm_delete"),
			label_req_level3  : I18n.t("js_translations.custom_fields.label_req_level3"),
			move_here		  : I18n.t("js_translations.custom_fields.move_here")
		};

		this.nestedFieldCheck = null;
		this.dialogHidden = true;
		this.SourceField = null;
		this.nestedTree = new NestedField("");
		this.dialogBannerMap = {
			"custom_text" 		: "#text_title",
			"custom_email"		: "#text_title",
			"custom_paragraph"  : "#para_title",
			"custom_big_number" : "#number_title",
			"custom_checkbox"   : "#checkbox_title",
			"custom_decimal"    : "#decimal_title",
			"custom_date_time"  : "#date_title",
			"custom_phone_number": "#phone_number_title",
			"custom_date"				: "#date_title",
			"custom_number"			: "#number_title",
			"custom_attachment"	: "#attachment_title",
			"custom_url"				: "#url_title",
			"custom_url_set"		: "#url_title",
			"custom_dropdown"		: "#dropdown_title"
		};
		
		this.eventNamespace = 'ITIL_DRAG_DROP_CUSTOM_FIELDS';
		this.freshIdFieldArr = ["default_first_name", "default_last_name", "default_job_title", "default_phone", "default_mobile"];

	};

	GenericCustomFields.prototype = {

		// To be called explicitly on the class instance, to get started
		init: function (detachPropertiesPopupEvents) {
			var self = this;
			if(this.customFieldOptions.form_name === 'requester'){
				this.freshIdFieldArr = this.freshIdFieldArr.concat(["default_time_zone", "default_language"]);
			}
			// event namespacing
			var events = ['click', 'focusin', 'change', 'blur', 'hover', 'submit', 'mouseup', 'mousedown'];
			var nsEvent = function(e) { return e + '.' + self.eventNamespace; };
			this.nsEvents = {};
			events.forEach(function(e){ self.nsEvents[e] = nsEvent(e); });
			
			this.detachEvents(detachPropertiesPopupEvents);
			this.addValidators();
			this.attachEvents();
			this.prepareDragDrop();
			this.checkFieldCount();
			this.addReorderBanner();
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
						if (current_level === i || !_condition) return;
						_condition = (jQuery("#agentlevel" + i + "label").val().strip().toLowerCase() != jQuery(element).val().strip().toLowerCase())
					});
				}
				return _condition;
			}, I18n.t("js_translations.custom_fields.errors.nested_same_label_error"));
		},

		isCorrectDisplayContainerEvent: function () {
			return this.propertiesContainer.data('field-container-id') === '#' + this.displayContainer.attr('id');
		},

		addSubmitValidator: function () {
			var self = this;
			this.propertiesContainer.validate(this.propertiesFormValidatorRules());
			this.propertiesContainer.on(this.nsEvents.submit, function () {
				if(self.isCorrectDisplayContainerEvent() && jQuery(this).valid()) {
					var duplicateValues = self.findDuplicateChoices();
					if (duplicateValues.length) {
						self.dialogContainer.find("#dropdown-choice-duplicate").text(I18n.t('js_translations.catalog.items.duplicate_choices')).show();
						self.dialogContainer.find(".dropchoice input").each(function () {
							if (duplicateValues.indexOf(this.value) >= 0)
								$(this).addClass("duplicate-value-indicator");
						});
						return false;
					};
					self.saveDataObj();
					self.hideDialog();
					self.displayContainer.find("li:last").data("fresh",null); //removing fresh attribute for fields created using button click and not by dragging
				}
				return false;
			});
		},


		propertiesFormValidatorRules: function () {
			var self = this;
			return {
				rules: {
					choicelist: {
						"required": {
							depends: function (element) {
								self.dialogContainer.find("#ChoiceListValidation").val("");
								if (self.dialogContainer.find("#DropFieldChoices:visible").length) {
									choiceValues = "";
									// 'allow-empty-choices' : allow dropdown to save with empty choices, whose value will be filled later while actual rendering.
									$.each(self.dialogContainer.find("#DropFieldChoices").find("input"), function (index, item) {
										choiceValues += ($(item).data('allow_empty_choices') ? true : item.value);
									});
									return ($.trim(choiceValues) === "");
								} else {
									return false;
								}
							}
						}
					},
					customlabel_agent: {
						"required": {
							depends: function (element) {
								return (self.dialogContainer.find("#FieldLabels").css("display") != "none")
							}
						}
					}, 
					customlabel_requester: {
					  "required":{
						depends: function(element){ return (self.dialogContainer.find("#FieldLabels").css("display") != "none") }
					  }
					},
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
								return ((self.dialogContainer.find("#NestedFieldLabels").css("display") != "none") && self.nestedTree.third_level);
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
			};
		},

		/*
			This method detaches all the events that are attached.
			The flag 'detachPropertiesPopupEvents' is passed from the init() method in the instance.
			If 'detachPropertiesPopupEvents' is true, it means this is the first instance and events attached to the properties popup should be detached.
			We won't pass this flag from any other place the detachEvents method was called.
		*/
		detachEvents: function (detachPropertiesPopupEvents) {
			this.dialogContainer.find("#nestedTextarea").off(this.nsEvents.focusin);
			this.dialogContainer.find("#nestedDoneEdit").off(this.nsEvents.click);
			this.dialogContainer.find("#nest-category").off(this.nsEvents.change);
			this.dialogContainer.find("#nest-subcategory").off(this.nsEvents.change);
			this.dialogContainer.find("#nested-edit-button").off(this.nsEvents.click);
			this.dialogContainer.off(this.nsEvents.click, "#addbulkchoice, #removebulkchoice");
			this.dialogContainer.find(".ficon-close1, #cancel-button").off(this.nsEvents.click);

			this.formContainer.find('.accordion').off(this.nsEvents.click, "li .delete-field");
			this.formContainer.find("#custom_fields").off(this.nsEvents.click);
			this.formContainer.find("#custom_fields").off(this.nsEvents.mousedown + ' ' + this.nsEvents.mouseup);
			
			$(document).off(this.nsEvents.mouseup);

			if(detachPropertiesPopupEvents) {
				this.detachEventsAtttachedForFieldProperties();
			}

			this.isFormModified = false;
			localStorage.removeItem("isFormModified");
		},

		/* The events mentioned in this function are attached for each field group,
			so multiple event will be attached to same element based on number of field group,
			So we will be detaching all the events attached to field groups
		*/
		detachEventsAtttachedForFieldProperties: function () {
			this.displayContainer.off(this.nsEvents.click, "li");
			this.dialogContainer.find("input").off(this.nsEvents.change);
			this.formContainer.find('.accordion').off(this.nsEvents.click);
			this.dialogContainer.find("#DropFieldChoices").off(this.nsEvents.click);
			this.dialogContainer.off(this.nsEvents.click, "#addchoice")
			this.propertiesContainer.off(this.nsEvents.submit);
		},
		dropAddChoices: function (choice, field) {
			var self = this;
			var add_choice = jQuery(field);
			var inputEle = choice || add_choice.siblings("input").val();
			var filteredChoices = self.getChoiceValues();
			if(filteredChoices.indexOf(inputEle) < 0) {
				self.dialogContainer.find("#dropdown-choice-duplicate").hide();
					self.addChoiceinDialog({
						"value": DOMPurify.sanitize(inputEle),
						"id": "",
						"position": 1
					}, true);
					add_choice.siblings("input").val('');
					self.saveAllChoices();		
			}
			else {
			self.dialogContainer.find("#dropdown-choice-duplicate").text(I18n.t('js_translations.catalog.items.duplicate_choice')).show();
		   }		
		},

		attachEvents: function () {
			var self = this;
			
			// Map any document related actions here
			jQuery(document).keyup(function (e) {
				if (e.keyCode === ItilUtil.KEYS.ESC) {
					self.dialogContainer.find("#cancel-button").trigger(self.nsEvents.click);
				} // Capturing ESC keypress event to make dialog hide after it becomes open
			});

			// Init for Dropdown textarea
			this.dialogContainer.find("#nestedTextarea").bind(this.nsEvents.focusin, function (ev) { $(this).prop("rows", 18); }).tabby();

			this.dialogContainer.find("#nestedDoneEdit").on(this.nsEvents.click, function (ev) {
				ev.preventDefault();
				self.nestedTree.readData(self.dialogContainer.find('#nestedTextarea').val());
				self.dialogContainer.find("#nestedTextarea").trigger(self.nsEvents.blur);
				self.dialogContainer.find("#nest-category").html(self.nestedTree.getCategory()).trigger(self.nsEvents.change);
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
				if (self.isCorrectDisplayContainerEvent() && $(this).parents("fieldset").siblings(":visible").length !== 0) {
					$(this).parents("fieldset").hide();
					self.saveAllChoices();
				}
			});

			this.dialogContainer.on(this.nsEvents.click, "#visible_in_portal", function () {
				var uneditable_fields = [self.dialogDOMMap.editable_in_portal];
				if(jQuery(this).is(':checked')) {
						jQuery(self.dialogDOMMap.editable_in_portal).removeAttr('disabled').parent('label').removeClass('disabled');
				} else {
					uneditable_fields.push(self.dialogDOMMap.required_in_portal, self.dialogDOMMap.editable_in_signup);
					uneditable_fields.each(function(field){ 
						jQuery(field).attr({'checked': false, 'disabled':'true'}).parent('label').addClass('disabled');
					});
				}

			});

			this.dialogContainer.on(this.nsEvents.click, "#make_it_editable", function () {
				var _this = this;
				var nested_uneditable_fields =	[ self.dialogDOMMap.editable_in_signup, self.dialogDOMMap.required_in_portal ];																				
				nested_uneditable_fields.each(function(field){ 
					self.isFieldDisabled( _this, field );
				});

			});

			this.dialogContainer.on(this.nsEvents.click, "#addchoice", function (e) {
				if(self.isCorrectDisplayContainerEvent()) {
					e.stopImmediatePropagation(); // This will skip all other events attached to it
					self.dropAddChoices(false, this);
				};
			});


			this.dialogContainer.on(this.nsEvents.click, "#addbulkchoice, #removebulkchoice", function (e) {
			  e.preventDefault();
			  var user_type = $(this).attr('user-type');
					  $('.drop_'+user_type).toggleClass('hide');
					  $('.'+user_type+' #addbulkchoice').toggleClass('hide');
					  $('.'+user_type+' #removebulkchoice').toggleClass('hide');
					  $('.bulk_'+user_type).toggleClass('hide');
					  $('.'+user_type+' .bulk-sub-content').toggleClass('hide');
					  var bulk_add_textarea = $('.bulk_'+user_type).find('textarea#bulk-add');
					  bulk_add_textarea.focus();
					  if(!bulk_add_textarea.next().hasClass('hide')){
					  	bulk_add_textarea.next().addClass('hide');
					  }
			});

			this.dialogContainer.on(this.nsEvents.click, "#bulk_add_button", function (e) {
				if(!self.isCorrectDisplayContainerEvent()) {
					return false;
				}
				e.preventDefault();
				e.stopImmediatePropagation();
				var user_type = $(this).parent().attr('user-type');
				var target = jQuery(this).parent().find("textarea#bulk-add");
				var choices = target.val().split('\n');
				if(choices.length){
					var cachedChoices = $(self.SourceField).data("raw").admin_choices;
					var filteredChoices = self.getChoiceValues(cachedChoices);
					choices.uniq().each(function (choice) {
						if(filteredChoices.indexOf(choice) < 0) {
							self.addChoiceinDialog({
								"value": DOMPurify.sanitize(choice),
								"id": "",
								"position": 1
							}, true);
						}
				   });
				}
				target.val('');
				$('.'+user_type+' #removebulkchoice').trigger('click');
				choices.length && self.saveAllChoices();

			});

			this.dialogContainer.find("textarea#bulk-add").on('paste, input', _.debounce(function(e) {
				var choices_count = $(this).val().split('\n').length,
					count_info_elm = $(this).next();
				if(choices_count > 5000){
					count_info_elm.removeClass('hide');
				}
				else if(!count_info_elm.hasClass('hide')){
					count_info_elm.addClass('hide');
				}
			}, 200));


			this.dialogContainer.on(this.nsEvents.click, '.ficon-close1, #cancel-button', function (e) {
				if(self.isCorrectDisplayContainerEvent()) {
					e.stopImmediatePropagation();
					if ($(self.SourceField).data("fresh")) {
						$(self.SourceField).remove();
						self.SourceField = null;
					}
					self.hideDialog();
					self.checkBoxReset();
				}
			});

			this.displayContainer.on(this.nsEvents.click, "li", function (e) {
				if(jQuery(e.target).hasClass('icon-info')) { return false; }
				var sourceData = $(this).data('raw');
				// We won't show the field dialog for default agent fields, as they are not editable, Otherwise show the dialog
				if( !sourceData.agent_default_field ) {
					self.showFieldDialog($(this));
				}
			});

			jQuery(".ui-custom-form li").on(this.nsEvents.hover,
				function () { jQuery(this).addClass("hover"); }, 
				function () { jQuery(this).removeClass("hover"); }
			);	

			this.dialogContainer.find("input").on(this.nsEvents.change, function (e) {
				if(!self.isCorrectDisplayContainerEvent()) {
					return false;
				}
				e.stopImmediatePropagation();
				var sourceData = $.extend(true, {}, $(self.SourceField).data("raw"));
				switch (this.name) {
				case 'choice':
					sourceData.admin_choices = self.getAllChoices(self.dialogDOMMap.choices);
					break;

				case 'visible_in_portal':
					sourceData.field_options.visible_in_portal = jQuery(this).prop("checked");
					break;

				case 'date_only':
					sourceData.field_options.date_only = jQuery(this).prop("checked");
					break;
				
				}
				self.setAction(sourceData, "update");
			});
			
			this.formContainer.find('.accordion').last().children('li').show();
			this.formContainer.find('.accordion').last().prev().children().html('-');

			this.formContainer.find('.accordion')
			.on(this.nsEvents.click, "li .delete-field", function (event) {
				event.stopPropagation();
				var parentLI = $(this).parents("li.custom-field");
				ItilUtil.showFDPrompt(jQuery("#delete_confirm"));
				self.deleteField(parentLI);
			});

			this.formContainer.find("#custom_fields").on(this.nsEvents.click, 'li', function () {
				var target = $(this);
				self.displayContainer.closest('li.fg-container').removeClass('collapsed');
				if (!target.hasClass('ui-sortable-helper') && !target.parent().hasClass('sort-started')) { // to ignore if its being dragged
					var type = target.data('type');
					var field_type = target.data('fieldType');
					self.displayContainer.append("<li></li>");
					if (type) {
						self.displayContainer.find("li:last").data("fresh", true);
						var newOptions = $.extend(true, {}, self.customFieldOptions);
						newOptions.container = "#" + self.displayContainer.attr('id') + " > li:last";
						newOptions.return_element = true;
						newOptions.replace_container = true;
						var appendElement = users_generic_form_builder.init_cf(self.getFreshField(type, field_type, 1), self.customFieldTypeMap, newOptions, "");
						appendElement.data("fresh", true);
						self.showFieldDialog(appendElement);
						self.formContainer.trigger('newField', appendElement);
					}
				}
			});

			this.propertiesContainer.on(this.nsEvents.submit, function (event) {
				if ($(document.activeElement).attr("id") === "add_text") {
					event.preventDefault();
					$("#addchoice").trigger("click");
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

		// Skip this method for non sortab;e group like basic information
		prepareDragDrop: function () {
			var self = this;
			var $sortable = this.displayContainer;
			var formID = '#' + this.formContainer.attr('id');
			var draggableSelector = '#custom_fields li';
			var $draggable = this.formContainer.find(draggableSelector);

			// Don't make the fields sortable if it was unsortable fields container
			if($sortable.closest('li.fg-container').data('fg-info').unsortableFields) {
				// Make the sortable container droppable to show the error message when we try to add a new field inside field group
				$sortable.droppable({
					drop: function( event, ui ) {
						ItilUtil.showToastr(I18n.t('js_translations.user_field_groups.can_not_add_fields_to_basic'), 'error');
					}
				});
				return;
			};

			$draggable.draggable({
				connectToSortable: this.custom_fields_container_class+':not(.unsortable)',
				helper: "clone",
				stack: formID + ' ' + draggableSelector,
				revert: "invalid",
				appendTo: formID,
				zIndex: 10000,
				stop: function( event, ui ) {
					// When the draggable field like text or other field is dropped in undropable area, remove the tooltip which was not removed automatically
					var $visibleTooltip = jQuery('.twipsy.in')
					if($visibleTooltip.length) $visibleTooltip.removeClass('in').hide();
				}
			});

			$sortable
				.smoothSort({
					revert: true,
					items: 'li:not(.freshid-field, .agent-default-field)',
					scroll: true,
					connectWith: this.custom_fields_container_class,
					start: function (ev, ui) {
						var eleText = ui.item.data('drag_info');
						$("body").addClass("disabled_popover");
						setTimeout(function () {
							$(".twipsy.fade").removeClass("in").hide();
						}, 500);
						if (eleText === null || eleText === '') {
							eleText = self.strings.move_here;
						}
						var ph = self.displayContainer.find('.ui-sortable-placeholder');
						ph.addClass("parent-drag formServeSortPlaceholder");
						ph.html(jQuery('<div class="ui-dragging-text"></div>').text(((eleText.length > 23) ? eleText.substr(0,21)+".." : eleText)));
						if(!self.dialogHidden){
							self.SourceField.data("fresh") === true ? jQuery("#Commitfieldtype").trigger("click") : jQuery("#cancel-button").trigger("click");
			 			}
			 			self.isFormModified = localStorage.setItem("isFormModified", true);
					},
					receive: function() {
						/* 
							This event is triggered when a field from a group has been dropped into another group.
							We need to check the field count in the group where the field is dropped.
						*/
						self.checkFieldCount();
					},
					stop: function (ev, ui) {
						$("body").removeClass("disabled_popover");
						if (ui.item.data("fresh")) {
							type = ui.item.data('type');
							field_type = ui.item.data('fieldType');
							if (type) {
								var newOptions = $.extend(true, {}, self.customFieldOptions);
								newOptions.container = ui.item;
								newOptions.return_element = true;
								newOptions.replace_container = true;
								var created = users_generic_form_builder.init_cf(self.getFreshField(type, field_type, 1), self.customFieldTypeMap, newOptions, "");
								self.showFieldDialog(created);
								self.formContainer.trigger('newField', created);
							}
						} else { // simple fields sort action
							setTimeout(function () { self.checkFieldCount(); });
							self.sortingConfirmModalCallback && self.sortingConfirmModalCallback(ui, $sortable, self);
						}
					}
				})
				.droppable();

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

			this.dialogContainer.draggable();
		},

		getCustomFieldJson: function (nextPosition, $formContainer, fieldsToSkip) {
			var allfields = $A();
			var _self = this;
			// delete fields which is not required to send to post call
			var deleteFields = ['dom_type', 'levels', 'custom', 'required', 'editable', 'visible','required_for_closure', 'type', 'admin_choices', 'type_as_token', 'agent_default_field', 'custom_dom_type', 'fields'];		
			$formContainer.find("li").each(function (index, domLi) {
				var data = $(domLi).data("raw");
				if(fieldsToSkip.includes(data.name)) return;
				if (typeof data != "undefined") {
					_self.setAction(data, "update");
					deleteFields.forEach(function(key){
						delete data[key];
					});
					data.position = nextPosition + 1;
					data.user_field_group_id = $formContainer.closest('li.fg-container').data('fg-info').id;
					allfields.push(data);
					nextPosition++;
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

		getFreshField: function (type, field_type, level) {
			if (level > 3)
				return;
			var freshField = $.extend(true, {}, this.fieldTemplate, {});
			if(window.location.hash === "#agentsField" ) {
				freshField.field_options.agent_field = true;
			}
			freshField.field_type = field_type;
			freshField.type = this.customFieldTypeMapInverse[field_type];
			freshField.fields = [];
			if (type != "date") {
				delete freshField.field_options.date_only;
			}
			if (type === 'nested_field') {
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
				var childField = this.getFreshField(type, field_type, level + 1);
				if (childField)
					freshField.fields.push(childField);
				if (level === 1) {
					DependentSelect.toTreeObject(text, freshField);
					freshField.levels = [{
						level: 2
					}, {
						level: 3
					}];
				}
			} else if (type === 'dropdown') {
				freshField.admin_choices = [{
					value: this.strings.first_choice,
					id: "",
					position: 1
				}];
			}
			freshField.field_options.visible_in_portal = "true";
			return freshField;
		},

		addChoiceinDialog: function (data, prepend, dom) {
			dom = dom || this.dialogDOMMap.choices;
			data = data || {
				"value": "",
				"id": "",
				"position": 1
			};
			prepend = prepend;
			var $element = $("<input class= 'user_text' type='text' autocomplete='off'/>");
			var $wrapper = $("<div class='dd_choice_field'></div>");
			var inputData = $element
				.val(unescapeHtml(data.value))
				.attr("data_id", data.id)
				.attr("data_position", data.position)
				.change(function () {
					$("#ChoiceListValidation").next("label").hide();
					$("input.duplicate-value-indicator").removeClass("duplicate-value-indicator");
					$("#dropdown-choice-duplicate").hide();
				});
			var dropSpan = $("<span class='dropchoice' />")
				.append("<span class='ficon-reorder1' />")
				.append(inputData)
				.append("<i class=\"rounded-minus-icon user-icon delete deleteChoice\"></i>");
			$wrapper.append(dropSpan);
			var _field = $("<fieldset />").append($wrapper);
			// if (typeof (data._destroy) != "undefined") {
			// 	_field.addClass("hide");
			// }
			prepend ? _field.prependTo(dom) : _field.appendTo(dom);
		},

		getAllChoices: function (dom) {
			var choices = $A();
			dom.find('fieldset').each(function (choiceset) {
				var temp = {
						"value": "",
						"id": ""
				},
				inputBox = $(this).find("span.dropchoice input");
				temp.value = escapeHtml(inputBox.val());
				if(inputBox.attr("data_id")){
					temp.id = inputBox.attr("data_id");
				}
				if (jQuery(this).is(":visible")) {
					temp.position = choiceset + 1;
				} else {
					temp._destroy = true;
				}
				if (jQuery.trim(temp.value) !== '') {
					choices.push(temp);
				}
			});
			return choices;
		},

		saveAllChoices: function () {
			var sourceData = $.extend(true, {}, $(this.SourceField).data("raw"));
			sourceData.admin_choices = this.getAllChoices(this.dialogDOMMap.choices);
			sourceData.custom_field_choices_attributes = sourceData.admin_choices;
			this.setAction(sourceData, "update");
			var newOptions = $.extend(true, {}, this.customFieldOptions);
			newOptions.container = this.SourceField;
			newOptions.replace_container = true;
			users_generic_form_builder.init_cf(sourceData, this.customFieldTypeMap, newOptions, "");
		},

		setAction: function (obj, action) {
			obj.action = obj.id ? (obj.action != "delete" ? "update" : "delete") : "create";
		},

		hideDialog: function () {
			this.checkFieldCount();
			// if the popup appears at the bottom it takes unwanted white space at the bottom after hidden, so setting the top to 0
			this.dialogContainer.css({
				"visibility": "hidden",
				"top": 0
			});
			this.dialogContainer.find("#nestedTextarea").prop("rows", 6);
			this.dialogHidden = true;
			this.displayContainer.find("li").removeClass("active");
		},

		/*
			This method is used to check the fields count in the field group container to check whether to show the empty state or not.
		*/
		checkFieldCount: function (displayContainer) {
			var $displayContainer = displayContainer || this.displayContainer;
			if ($displayContainer.parent().find(".empty-field-group").length === 0) {
				$displayContainer.after(HBSUtils.getTemplate('user_fields/empty_fields'));
			}
			var isDisplayContainerHasField = $displayContainer.find('> li').filter(function(index, li){ return jQuery(li).css('display') != 'none' }).length > 0;
			isDisplayContainerHasField ? $displayContainer.addClass('stuffed'): $displayContainer.removeClass('stuffed');
			this.checkFieldCountCallBack && this.checkFieldCountCallBack($displayContainer);
		},

		showFieldDialog: function (element) {
			if(!this.dialogHidden){
 				jQuery("#cancel-button").trigger("click");
 			}
 			jQuery(this.custom_fields_container_class).find('>li').removeClass("active");
 			jQuery(element).addClass("active");
			this.dialogOnLoad(element);
			var offset = $(element).offset();
			offset.left += ($(element).width());
			offset.top -= 50;
			var TOP_OFFSET_REDUCTION = 150;// Due to sticky header
			$("html, body").animate({
				scrollTop: (offset.top - TOP_OFFSET_REDUCTION) + "px"
			});
			this.dialogContainer.css("top", (offset.top - TOP_OFFSET_REDUCTION) + "px");
			var animateObject;
			if(jQuery('html').attr('dir') === 'rtl'){
				this.dialogContainer.css("right", "100px");
				animateObject= {"right" : "0px" };
			}
			else{
				this.dialogContainer.css("left", "100px");
				animateObject= {"left" : "0px" };
			}
			this.dialogContainer.show().css("visibility", "visible");
			this.dialogContainer.animate(animateObject ,{"duration" : "slow","easing": "easeOutExpo"});
			this.dialogContainer.find("#FieldLabels input:first,#NestedFieldLabels input:first").trigger("focus").select();
			this.dialogHidden = false;
			this.dialogContainer.find('#customlabel_agent').focus().select();

			// Used to find which field group container dialog was open
			this.propertiesContainer.data('field-container-id', '#' + this.displayContainer.attr('id'));
		},

		deleteField: function (sourcefield) {
			var self = this;
			$("#confirmModal [data-submit]").off("click").on("click", {
				sourcefield: $(sourcefield),
				displayContainer: $(sourcefield).closest('ul.accordion')
			}, function (event) {
				sourcefield = event.data.sourcefield;
				var sourceData = sourcefield.data("raw");
				if (sourceData.id === '' || sourceData.id === null) {
					sourcefield.remove();
				} else {
					sourceData.action = "delete";
					sourceData.deleted = true;
					sourcefield.hide();
				}
				self.checkFieldCount(event.data.displayContainer);
				$(self.formContainer).trigger('fieldDeleted', sourcefield);
				self.isFormModified = localStorage.setItem("isFormModified", true);
			});
		},

		dialogOnLoad: function (sourceField) {
			var self = this;
			// Dialog Population Method
			this.checkFieldCount();
			this.checkBoxReset();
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
				sourceData.editable = (sourceData.editable === undefined) ? true : sourceData.editable;
				var field_type = self.getFieldType(sourceData);

				this.nestedFieldCheck = (field_type === "custom_dropdown" || field_type === "custom_auto_complete") 
											&& sourceData.field_options.dependent != undefined 
											&& sourceData.field_options.dependent === "true";
				this.dialogContainer.find(".dialog_heading_wrapper").hide();

				var hideFields =  [	
														this.dialogDOMMap.editable_in_portal,
														this.dialogDOMMap.editable_in_signup,
														this.dialogDOMMap.required_in_portal
												  ];
				var $signupEditable = this.dialogDOMMap.editable_in_signup.parent('label');
				if($signupEditable.hasClass('hide')) {
					hideFields.each(function(field){ field.parent('label').removeClass('hide'); });
				}
				
				if(field_type === "custom_dropdown" || 
						field_type === "custom_auto_complete"){
					this.nestedFieldCheck ? this.dialogContainer.find("#dependent_title").show() : this.dialogContainer.find("#dropdown_title").show();
				}
				else{
					this.dialogContainer.find(this.dialogBannerMap[field_type]).show();
				}

				// Hide 'Request time information' checkbox in the modal
				if(sourceData["field_options"]["date_only_strict"]) {
					this.dialogContainer.find("#time_req").hide();
				}

				if (field_type === "custom_date_time" ||
					field_type === "custom_checkbox" ||
					field_type === "custom_dropdown" || 
					field_type === "custom_auto_complete") {
					this.dialogContainer.find("#FieldLabels .row-fluid:last-child").hide(); // Hiding placeholder field
				} else {
					this.dialogContainer.find("#FieldLabels .row-fluid:last-child").show(); // Showing placeholder field
				}
				if(this.customFieldOptions['hide_visible_in_portal']) {
					this.dialogDOMMap.visible_in_portal.parent().addClass('hide');
				} else {
					this.dialogDOMMap.visible_in_portal.parent().removeClass('hide'); 
				}

				this.dialogDOMMap.field_type.val(field_type);
				
				var label, labelInPortal;
				if(sourceData.name === "email" && this.customFieldOptions.form_name === 'requester') {
					label =  I18n.t("js_translations.secondary_emails");
					labelInPortal = I18n.t("js_translations.secondary_emails");
				} else {
					label = ItilUtil.unEscapeSpecialChars(sourceData.label)
					labelInPortal = ItilUtil.unEscapeSpecialChars(sourceData.label_in_portal);
				}
				this.dialogDOMMap.label.val(label);
				this.dialogDOMMap.label_in_portal.val(labelInPortal);

				var lablel_fields = [	this.dialogDOMMap.label, 
															this.dialogDOMMap.label_in_portal
										  			];
				var isEditable = sourceData.editable;	
				var $dialodHeadContainer = this.dialogContainer.find(this.dialogBannerMap[sourceData.custom_dom_type]);
				this.dialogContainer.find('.dialog_heading_wrapper').removeClass('default-field');
				if(!isEditable) { $dialodHeadContainer.addClass('default-field') }
				//Disabling popup label fields for default field
				lablel_fields.each(function(field){ isEditable ? field.removeAttr('disabled').parent('label').removeClass('disabled') : field.attr('disabled', 'true').parent('label').addClass('disabled'); });
				//Hiding and disabling fresh-id fields in popup for v2 account
				var fType = sourceData.field_type;
				var isFreshIdFields = this.freshIdFieldArr.indexOf(fType) > -1;
				var fieldsToHide = [this.dialogDOMMap.editable_in_portal, this.dialogDOMMap.visible_in_portal];
				if(isFreshIdFields) {
					$('#cf_behavior_agent').hide();
					$('#ItemFieldProperties_requester .reorder-info').show();
					fieldsToHide.each(function(field){ field.attr('disabled', 'true').parent('label').addClass('hide disabled'); });
				} else {
					fieldsToHide.each(function(field){ 
						field.removeAttr('disabled').parent('label').removeClass('hide disabled');
					});
					$('#ItemFieldProperties_requester .reorder-info').hide();
					$('#cf_behavior_agent').show();
				}
				//Disabling popup fields only for email and background information field 
				var isAllPropsNonEditable = (fType === 'default_email' || fType === 'default_description' || fType === 'default_department_head' || fType === 'default_vip_user' || fType === 'default_ticket_workspace_head');
				var showChoices = !(fType === 'default_language' || fType === 'default_time_zone' || fType === 'default_location_id' || fType === 'default_time_format') && isEditable;
				if( fType === "default_department" || fType === "default_reporting_manager" ) {
					hideFields.each(function(field){ field.attr('disabled', 'true').parent('label').addClass('disabled hide'); });
				};

				if( fType === "default_location_id" ) {
					var hideLocationFields =  [	
															this.dialogDOMMap.editable_in_signup,
															this.dialogDOMMap.required_in_portal
												  	];
					hideLocationFields.each(function(field){ field.attr('disabled', 'true').parent('label').addClass('disabled hide'); });
				};

				if( isAllPropsNonEditable && !isEditable) {
					var fields =  [	this.dialogDOMMap.required_for_agent,
													this.dialogDOMMap.visible_in_portal,
													this.dialogDOMMap.editable_in_portal,
													this.dialogDOMMap.editable_in_signup,
													this.dialogDOMMap.required_in_portal
											  ];
					fields.each(function(field){ field.attr('disabled', 'true').parent('label').addClass('disabled'); });
				};

				var nested_uneditable_fields =	[ this.dialogDOMMap.editable_in_signup,
																					this.dialogDOMMap.required_in_portal
																				];																

				this.dialogDOMMap.choices.empty();
				this.dialogContainer.find("#nestedContainer,#nested-selectboxs,#nestedEdit,#NestedFieldLabels").hide();
				

				if (this.nestedFieldCheck) {
					this.dialogContainer.find("#nestedContainer,#NestedFieldLabels,#nestedEdit").show();
					this.dialogContainer.find("#nestedTextarea").val(DependentSelect.toTreeString(sourceData));
					this.setnestedFieldLabels(sourceData.fields[0], 2);
				
				} else {
					var choices = sourceData.admin_choices || [];
					choices.each(function (item) {
						self.addChoiceinDialog(item, false, self.dialogDOMMap.choices);
					});
				}

				// this.dialogContainer.find("#NestedFieldLabels").toggle(this.nestedFieldCheck);
				this.dialogContainer.find("#FieldLabels").toggle(!this.nestedFieldCheck);

				var fieldCheckboxProps = ["required_for_agent", "required_in_portal", "editable_in_portal", "editable_in_signup", "visible_in_portal" ];
				var fieldCheckboxAgent = {"required_for_agent":"required_for_admin", "required_in_portal":"required_in_agent_portal", "editable_in_portal":"editable_in_agent_portal", "visible_in_portal":"visible_in_agent_portal"};
				var $titleAgent = jQuery('.cf_title.agents');
				var $titleRequester = jQuery('.cf_title.requesters');

				if(sourceData.field_options.agent_field) {

					$titleAgent.removeClass('hide');
					$titleRequester.addClass('hide');

					//Setting value for checkboxs 
					jQuery.each(fieldCheckboxAgent, function(field,fieldVal){
						self.setCheckboxVal(field, sourceData, fieldVal);
					});

					jQuery(this.dialogDOMMap.editable_in_signup).parent('label').hide().attr("disabled");

					//Disabling field based on parent field
					if(isEditable) {
						var editableInPortal = this.dialogDOMMap.editable_in_portal;
						sourceData.visible_in_agent_portal ? editableInPortal.removeAttr('disabled').parent('label').removeClass('disabled') : editableInPortal.attr('disabled', 'true').parent('label').addClass('disabled');
						nested_uneditable_fields.each(function(field){ 
							self.isFieldDisabled(self.dialogDOMMap.visible_in_portal, field );
						});
					}

				} else {

					$titleAgent.addClass('hide');
					$titleRequester.removeClass('hide');

					//Setting value for checkboxs
					fieldCheckboxProps.each(function(field){
						self.setCheckboxVal(field, sourceData);
					});

					//Disabling field based on parent field
					if(!isAllPropsNonEditable) {
						var editableInPortal = this.dialogDOMMap.editable_in_portal;
						if(sourceData.field_options.visible_in_portal) {
							if(!isFreshIdFields) {
								editableInPortal.removeAttr('disabled').parent('label').removeClass('disabled');
							}
						} else {
						  editableInPortal.attr('disabled', 'true').parent('label').addClass('disabled');
						}
						nested_uneditable_fields.each(function(field){
							self.isFieldDisabled(self.dialogDOMMap.editable_in_portal, field );
						});
					}	
					
				}

				this.dialogDOMMap.date_only.prop("checked", !(sourceData.field_options.date_only === "true"));

				// this.dialogDOMMap.required_for_closure.attr("checked", sourceData.required_for_closure); Need to check whether we need this

				this.dialogContainer.find("#DropFieldChoices, #dropdown-choice-duplicate").hide();
				

				if ((field_type === "custom_dropdown" || field_type === "custom_auto_complete") && !this.nestedFieldCheck && showChoices) {
					
					var $dropChoices = this.dialogContainer.find("#DropFieldChoices");
					$dropChoices.find("#addchoice").show();						// show add option button
					$dropChoices.show();										// show dropdown section
					
					// Updating the data-attribute to skip empty-choices validation while saving the dropdown
					if(sourceData.field_options.allow_empty_choices === "true") {
						$dropChoices.find("#ChoiceListValidation").data('allow_empty_choices', "true");
					}else {
						$dropChoices.find("#ChoiceListValidation").data('allow_empty_choices', null).removeData('allow_empty_choices');
					}
					var $dropdownText = $dropChoices.find("input[type='text']");
					var $dropdownEdits = $dropChoices.find(".addchoice, .deleteChoice, .ficon-reorder1");
					if(sourceData.editable) {
						$dropdownText.removeAttr("disabled");
						$dropdownEdits.removeClass("disabled").removeAttr("disabled");
					} else {
						$dropdownText.attr("disabled", "true");
						$dropdownEdits.addClass("disabled").attr("disabled", "true");
					}
				}
				
				this.dialogContainer.find('select').select2("destroy");

			} catch (e) {
				alert(e);
				console.error(e);
			}
		},

		setnestedFieldLabels: function (field, level) {
			var $agentLevelLabel = this.dialogContainer.find("#agentlevel" + level + "label");
			((field.action && field.action != "delete") || field.action === undefined ) && field.label ? $agentLevelLabel.val(unescapeHtml(field.label)) : "";
			if (field.fields.length) {
				this.setnestedFieldLabels(field.fields[0], level + 1);
			}
		},

		saveNestedFieldLabels: function (sourceData, level) {
			var label_val = escapeHtml(this.dialogContainer.find("#agentlevel" + level + "label").val());
			sourceData.label = label_val === "" ? sourceData.label	 : label_val;
			sourceData.required = this.dialogDOMMap.required.prop("checked");
			if (sourceData.fields[0])
				this.saveNestedFieldLabels(sourceData.fields[0], level + 1);
		},

		saveDataObj: function () {
			if (this.SourceField !== null) {
				this.isFormModified = localStorage.setItem("isFormModified", true);
				var sourceData = $.extend(true, {}, jQuery(this.SourceField).data("raw"));
				
				sourceData.label = this.dialogDOMMap.label.val();
				sourceData.label_in_portal = this.dialogDOMMap.label_in_portal.val();

				var $agentReqField 			= this.dialogDOMMap.required_for_agent.prop("checked");
				var $reqInPortal 				= this.dialogDOMMap.required_in_portal.prop("checked");
				var $editableInPortal 	= this.dialogDOMMap.editable_in_portal.prop("checked");
				var $visibleInPortal 		= this.dialogDOMMap.visible_in_portal.prop("checked");


				if(sourceData.field_options.agent_field) {
					sourceData.required_for_admin 			= $agentReqField;
					sourceData.required_in_agent_portal = $reqInPortal;
					sourceData.editable_in_agent_portal = $editableInPortal;
					sourceData.visible_in_agent_portal 	= $visibleInPortal;
				} else {
					sourceData.required_for_agent 	= $agentReqField;
					sourceData.required_in_portal 	= $reqInPortal;
					sourceData.editable_in_portal 	= $editableInPortal;
					sourceData.visible_in_portal 		= $visibleInPortal;
					sourceData.editable_in_signup 	= this.dialogDOMMap.editable_in_signup.prop("checked");
				}

				this.setAction(sourceData, "update");

				if (this.nestedFieldCheck) {
					DependentSelect.toTreeObject(DependentSelect.sanitizeString(this.dialogContainer.find("#nestedTextarea").val()), sourceData);
					this.saveNestedFieldLabels(sourceData, 1);
				} else {
					var allChoices = this.getAllChoices(this.dialogDOMMap.choices)
					sourceData.admin_choices = allChoices;
					sourceData.custom_field_choices_attributes = allChoices;
				}

				sourceData.field_options.visible_in_portal = this.dialogDOMMap.visible_in_portal.prop("checked").toString();
				if (!this.dialogDOMMap.date_only.prop("checked")) {
					sourceData.field_options.date_only = true.toString();
				} else {
					delete sourceData.field_options.date_only;
				}

				var newOptions = $.extend(true, {}, this.customFieldOptions);
				newOptions.container = this.SourceField;
				newOptions.replace_container = true;
				users_generic_form_builder.init_cf(sourceData, this.customFieldTypeMap, newOptions, "");
				var customEventType = ($(this.SourceField).data("fresh"))?"fieldAdded":"fieldModified";
				$(this.SourceField).data("fresh", false);
				$(this.formContainer).trigger(customEventType, this.SourceField);
			}
		},
		
		destroy: function() {
			this.detachEvents();
			this.displayContainer.find('.ui-form li').empty().remove();
		},
		
		updateOptions: function(options) {
			for(var opt in options)
				if(this[opt] != undefined && typeof this[opt] != 'function') this[opt] = options[opt];
		},

		isFieldDisabled: function(check_field, change_field){
			if(jQuery(check_field).is(':checked')) {
					change_field.removeAttr('disabled').parent('label').removeClass('disabled');
				} else {
					change_field.attr({'checked': false, 'disabled':'true'}).parent('label').addClass('disabled');
				}
		},

		setCheckboxVal: function(field, fieldData, fieldVal){
			fieldData.field_options.agent_field ? this.dialogDOMMap[field].prop("checked", fieldData[fieldVal]) : this.dialogDOMMap[field].prop("checked", fieldData[field]);
		},

		checkBoxReset: function(){
			var fields =  [	 
											this.dialogDOMMap.required_for_agent,
											this.dialogDOMMap.visible_in_portal,
											this.dialogDOMMap.editable_in_portal,
											this.dialogDOMMap.editable_in_signup,
											this.dialogDOMMap.required_in_portal
										];
			fields.each(function(field){ field.prop('checked', false).removeAttr('disabled').parent('label').removeClass('disabled') });
		},

	  	getChoiceValues: function(cachedChoices) {
			var availChoices = cachedChoices || this.getAllChoices(this.dialogDOMMap.choices) || [];
			var choiceList = [];
			availChoices.forEach(function (choice) {
				if (choice._destroy === undefined || (cachedChoices && choice._destroy === false))
				   choiceList.push(choice.value);
			});
			return choiceList;
		},
		
		findDuplicateChoices: function() {
			var result = [];
			var choiceList = this.getChoiceValues();
			choiceList.forEach(function (element, index) {
				if ((choiceList.indexOf(element, index + 1) >= 0) && (result.indexOf(element) < 0)) {
						result.push(element);		
				}
			});
			return result;
		},

		// Hack for getting field type for non-formserv fields
		getFieldType: function(field){
			var field_type;
			if (field.type >= 1000) {
				field_type = this.customFieldTypeMap[field.type];
			} else {
				field_type = field.custom_dom_type;
			}
			return field_type;
		},

		addReorderBanner: function() {
			if(this.customFieldOptions.form_name === "requester" && $('#ItemFieldProperties_requester .reorder-info').length === 0) {
				$('<div class="reorder-info"></div>').insertAfter($('#ItemFieldProperties_requester .popup-behaviour-title')).fsBanner({
					content: I18n.t("js_translations.field_cannot_reordered"),
					canClose: false,
					type: 'info',
					multiple: false
				});
			}
		}
		
	};
})(jQuery);
