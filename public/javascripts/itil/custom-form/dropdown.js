(function($) {
	window.CustomDropdown = function(element, options) {
		var defaults = {
			customMessages : {
				untitled:         'Untitled',
				firstChoice :     'One',
				secondChoice :    'Two', 
				noChoiceMessage : 'No Choice',
				confirmDelete :   'Are you sure you want to delete this?',
                choiceEmpty:   I18n.t("js_translations.change_lifecycle.empty_error")
			},
			addChoice :         '#addchoice',
			bulk_add_button:    '#bulk_add_button',
			deleteChoice:       '.delete_choice_btn', 
			maxNoOfChoices:     '1000',
			dropdownChoiceDiv:  '.custom-choices',
			dropParentDiv:      '.dropdown-choices',
      requesterChoice:    '.requester-custom-choice',
			dropdown_rearrange: '.rearrange-icon',
			dialogContainer:    '#CustomFieldsPropsDialog',
			field_type:         'custom-type',
			loadedLookupFilters: {},
			lookupFilterEditData: {}
		}

		options = $.extend({}, defaults, options);
		CustomField.call(this, element, options);
		this.initialize();
		return this;
	}

	CustomDropdown.prototype = {
		getProperties: function() {
			if($(this.element).data('fresh')) {
				var freshField = this.settings.fieldTemplate;
					freshField.field_type  = $(this.element).data('field-type');
					freshField.dom_type    = $(this.element).data('type');
		 			freshField.admin_choices = [
							{'value' : this.settings.customMessages.firstChoice,
							 'name' : this.settings.customMessages.firstChoice,
							 'new_added_choice': true,
							 'choice_enabled': true
							}, 
							{'value' : this.settings.customMessages.secondChoice,
							 'name' : this.settings.customMessages.secondChoice,
							 'new_added_choice': true,
							 'choice_enabled': true
							}
						];
				this.settings.currentData = $.extend({}, freshField);
			}
			return this.settings.currentData;
		},
		getChangeTypes: function(dom) {
            var choices = $A();
            dom.find('fieldset').each(function(choiceset){
                var temp = {'value' : ''};
				temp['value'] = escapeHtml($(this).find("#value").val());
				temp['enabled'] = $(this).find("#state").is(':checked');
                temp['option_id'] = parseInt($(this).find("#option_id").val());
                temp['name'] = temp['value'];
                if($.trim(temp['value']) !== '') choices.push(temp);
            });
            return choices;
		},
		getAllChoices: function(dom, field_type) {

			var choices = $A(),
			 		position = 0,
					field_type = dom.parents(".modal").data("fieldType");

			 dom.find('fieldset').each(function(choiceset){
					var temp = {'value' : ''},
						choiceElem = $(this),
						value_elem = choiceElem.find("span.dropchoice input[name^='choice_']"),
						cust_disp_elem = choiceElem.find("input[name='customer_display_name']"),
						sla_elem = choiceElem.find("input[name='stop_sla_timer']"),
						change_status_sla_timer = choiceElem.find("input[name='sla_timer']"),
						enabled = choiceElem.find("input[name='src-visibility-toggle']"),
						choice_enabled = choiceElem.find("input[name='choice-enable-toggle']"),
						group_elem = choiceElem.find("span.dropchoice select[rel='shared_ownership']"),
						data = choiceElem.data(),
						new_added_choice = data['wsChoice'],
						isDestroyed = data['destroy'],
						choice_id = data['choiceId'],
						moduleName = data['defaultMod'],
					    defaultName = data['defaultName'];
					
					temp['value'] = escapeHtml(value_elem.val());
                    if(moduleName == "ticket" && (field_type === "default_source" || field_type === "default_status")){
                        temp['default_name'] = defaultName;
                    }
					if( choice_id != "undefined" && choice_id != 0) {
						temp['id'] = choice_id;
					}
					if( cust_disp_elem.length ) {
						temp['customer_display_name'] = escapeHtml(cust_disp_elem.val());
					}
					if( sla_elem.length ) {
						temp['stop_sla_timer'] = sla_elem.prop('checked');
					}
					if(group_elem.length) {
						temp['group_ids'] = group_elem.val();
					}
					if(field_type === "default_source") {
					     temp["choice_id"] = choice_id;
					     temp['save_pending'] = !!value_elem.data('save-pending');
					     temp['visible'] = enabled.prop('checked');
					     temp['default'] = value_elem.data('default');
					}
					if(field_type === "default_ticket_type"){
						temp['new_added_choice'] = (new_added_choice == 'new_added_choice');
						temp['choice_enabled'] = choice_enabled.prop('checked') || field_type !== "default_ticket_type" && (global_workspace || (!choice_enabled.length && !global_workspace));
					}
					temp['position'] = isDestroyed ? -1 : (++position);
					temp['_destroy'] = isDestroyed ? 1 : 0;
					temp['name'] = temp['value'];
					 if (show_status_sla_timer && (["change", "problem"].includes(moduleName)) && field_type === "default_status") {
						temp['sla_timer'] = change_status_sla_timer.prop('checked') ? 'on' : 'off';
					}
					
					if($.trim(temp['name']) !== '') choices.push(temp);
			 });
			 return choices;
		},
		deleteChoiceItem: function($element){
			CustomField.prototype.initialize.call(this);
			var item 		= this.settings.currentData,
				choice_id 	= $element.parent().data('choice-id');

			//Checking delete disabled items	
			var itil_default_status = {
				ticket : [2,3,4,5],
				problem: [1,2,3],
				change : [1,2,3,4,5,6],
				release: [1,2,3,4,5]
			};

			if(item.field_type == 'default_status' && (itil_default_status[item.custom_form_type].indexOf(choice_id) != -1)){
				return false;
			}

			if($element.parent().siblings(':visible').length !== 0) {
				var choice_id 	= $element.parent().find('input').attr('data_id');
				if(choice_id != 0 && choice_id != "undefined") {
					$element.parent().fadeOut(150).data('destroy', '1');
				} 
				else {
					$element.parent().remove();
				}
				this.triggerSourceCheck(item);
				this.toggleMaxLimitErrorMsg();
				this.toggleAddChoice();
			}
		},
		addChoiceItem: function(data, dom, choice){
			CustomField.prototype.initialize.call(this);
			dom	= dom  || this.dialogDOMMap.admin_choices;
			var item = this.settings.currentData;
			data = $.extend(data, {
				value : choice || '',
				name : choice || '',
				customer_display_name: '',
				stop_sla_timer : false,
				choice_enabled: true,
				new_added_choice: true,
				field_type: this.settings.currentData['field_type'],
				custom_form_type : this.settings.currentData['custom_form_type']
			});
			if(item.field_type === "default_source"){
				data = $.extend(data, { save_pending: true, visible: true });
			}
			if(!this.isMaxLimitReached()) {
				var globalField = item.disabled_global_field || false;
				var dropdownChoice = JST['itil/custom-form/template/custom_dropdown_choice']({
					item: data,
					shared_groups: sharedGroups,
					shared_ownership_enabled: shared_ownership_enabled,
          			global_workspace: (typeof global_workspace !== 'undefined') && global_workspace,
					globalField: globalField,
					is_single_ws_mode: window.is_single_ws_mode
				});
				var $fieldSet = $(dropdownChoice);
				$fieldSet.addClass("fadeIn").appendTo(dom).find("input[name^='choice_']").focus();
				this.triggerSourceCheck(item);
			}
			this.toggleAddChoice();
			this.toggleMaxLimitErrorMsg($fieldSet);
		},
		triggerSourceCheck: function(item) {
			if(item && item.field_type === "default_source") {
				setTimeout($.proxy(function() {
					this.dialogDOMMap.admin_choices
						.closest(".custom-fields-props-dialog.modal")
						.trigger("validateVisibleSrcCount");
				}, this), 250);
			}
		},
		isMaxLimitReached: function(dom) {
			dom = dom || this.dialogDOMMap.admin_choices;
			var no_choices = dom.find('fieldset:visible').length;
			
			return (no_choices >= this.settings.maxNoOfChoices);
		},
		toggleAddChoice: function() {
			$(this.settings.addChoice).toggle(!this.isMaxLimitReached());
		},
		toggleMaxLimitErrorMsg: function(element) {
			if(this.isMaxLimitReached()) {
				element = element || $(this.dialogDOMMap.admin_choices).find('fieldset').last();
				$('<div>').addClass('max-item-error error')
					.text(translate.get('maxItemsReached'))
					.appendTo(element);
			} else {
				$(this.dialogDOMMap.admin_choices).find('.max-item-error').remove();
			}
		},
		attachEvents: function() {
			CustomField.prototype.attachEvents.call(this);
			this.initLookupChange();
			let wsId = typeof current_workspace_id !== 'undefined' ? current_workspace_id : null;
			$(document).on('click.dialog-events', this.settings.deleteChoice, $.proxy(function(e) {
				this.deleteChoiceItem($(e.currentTarget));
				return false;
			}, this));
			$(document).on('click.dialog-events', this.settings.addChoice, $.proxy(function(e) {
				e.preventDefault(); 
				this.addChoiceItem();
				return false;
			}, this)); 

			$(document).on('click.dialog-events', "#addbulkchoice, #removebulkchoice", $.proxy(function(e) {
                e.preventDefault();
                FORM_FIELD_UTILS.toggleBulkDropdown(".dropdown-choices");
                $('.custom-itil-modal').scrollTop(200);
                return false;
           	}, this));
	
			$(document).on('click.dialog-events', ".dropdown-sort-btn-container .sort-choices-btn-wrapper", $.proxy(function (e) {
				e.preventDefault();
				var sortButton = document.querySelector('.dropdown-sort-btn-container .sort-choices-btn-wrapper');
				var asc = sortButton.querySelector('#is-asc-btn');
				var desc = sortButton.querySelector('#is-desc-btn');
				var choicesContainer = document.querySelector('#custom_choices');

				FORM_FIELD_UTILS.toggleSortOrder(asc, desc, sortButton);
				FORM_FIELD_UTILS.sortDropdownChoices(choicesContainer, asc);
				return false;
			}, this));

			$(document).on('click.dialog-events', this.settings.bulk_add_button, $.proxy(function(e) {
		        $('#removebulkchoice').trigger('click');
		        txtbulkadd = $('textarea#bulk-add');
				choices = txtbulkadd.val().split('\n');
				self = this;
				choices = choices.uniq();
				for (var i = 0; i < choices.length; i++) {
					self.addChoiceItem(null, null, choices[i]);
                 }
			    txtbulkadd.val('');
			return false;
			}, this));

			if(['custom_lookup', 'custom_dropdown', 'custom_multi_select_dropdown', 'custom_multi_lookup'].includes(this.settings.currentData.field_type)) {
                FORM_FIELD_UTILS.initLookupFiter($(this.settings.dialogContainer), this.settings.lookupFilterEditData, this.settings.loadedLookupFilters, { 'module': this.settings.fieldTemplate.custom_form_type, 'workspaceId': wsId });
            }
 
		    $(document).on('change', ".lookup-wrapper input:radio", $.proxy(function(e) {
				var fieldCountData = {show_field_limit : self.show_field_limit, fieldsMaxCount : self.fieldsMaxCount };
		    	FORM_FIELD_UTILS.changeLookup(this.settings.dialogContainer, e.currentTarget, fieldCountData);
		    	return false;
		    }, this));

       		$(document).off("change",'.data-source').on("change",'.data-source', jQuery.proxy(function (e) {
       			FORM_FIELD_UTILS.initLookupFiter($(this.settings.dialogContainer), this.settings.lookupFilterEditData, this.settings.loadedLookupFilters, { 'module': this.settings.fieldTemplate.custom_form_type, 'workspaceId': wsId });
			},this));

			this.initializeChoicesSort();
		},
		initLookupChange: function(){
			var $dialogContainer = $(this.settings.dialogContainer)
			if($("[name=custom-type]").val() === "custom_lookup" || $("[name=custom-type]").val() === "custom_multi_lookup") {
				if(this.settings.currentData.position){ 
				  	$('.lookup-wrapper').addClass('hide');
				  	$('.data-source').attr('disabled', true);
				}
				$('.dropdown-wrapper').addClass('hide');
			    $('.lookup-source').removeClass('hide');
			    $dialogContainer.find('input[name|="source"]').parent().find(":radio[value='1']").attr("checked",true);
                $dialogContainer.find('input[name|="source"]').parent().find(":radio[value='0']").attr("checked",false);
				if (typeof (this.settings.currentData['field_options'].data_source) !== 'undefined') {
	                $dialogContainer.find("select.data-source").val(this.settings.currentData.field_options.data_source);
					$dialogContainer.find("select.data-source").select2('val', this.settings.currentData.field_options.data_source);
				}
				this.settings.lookupFilterEditData = this.settings.currentData.field_options.conditions;
				FORM_FIELD_UTILS.initLookupFiter($dialogContainer, this.settings.lookupFilterEditData, this.settings.loadedLookupFilters, { 'module': this.settings.fieldTemplate.custom_form_type });
		    }
		    if(($("[name=custom-type]").val() === "custom_dropdown" || $("[name=custom-type]").val() === "custom_multi_select_dropdown") && this.settings.currentData.position){
                 $('.lookup-wrapper').addClass('hide');
		    }
	    },
		initializeChoicesSort: function() {
			// Choices in dropdown properites box
			$(this.settings.dropdownChoiceDiv)
				.sortable({
					items: 	'fieldset',
					scroll: true,
					handle: this.settings.dropdown_rearrange,
					sort: function(e){
						var scrollParent = $('.custom-choices').parents('.modal-body');
						var offsetTop = scrollParent.scrollTop();
						var modalHeight = scrollParent.height();
						var scrollHeight = scrollParent[0].scrollHeight;
						var topScrollableHeight= 125 // 90(dialog header height) + 45
						//scrollHeight >= offsetTop + modalHeight -> indicating you reached the end of overall scroll height
						//e.clientY > modalHeight -> near to the end of visible modal height to scroll further on bottom
						if(e.clientY > modalHeight && scrollHeight >= offsetTop + modalHeight) {
							scrollParent.scrollTop(offsetTop + 10)
						}
						// offsetTop > 0 -> there is no more to scroll on top
						// e.clientY < topScrollableHeight ->  near to the top of visible modal height to scroll further on top
						else if(e.clientY < topScrollableHeight && offsetTop > 0) {
							scrollParent.scrollTop(offsetTop - 10)
						}
					}
				});
		},
		getValidationRules: function() {
			var rules = CustomField.prototype.getValidationRules.call(this),
				choiceValidationRules = {
					rules: {
						choicelist: {
							"required":{
								depends: $.proxy(function(element) {
									if($(this.settings.dropdownChoiceDiv).css("display") == "block" && $(this.settings.dropParentDiv).is(':visible') && $(this.settings.requesterChoice).is(':visible')){
										choiceValues = "";
										$.each( $(this.settings.dropdownChoiceDiv)
													.find("fieldset:visible")
													.find('input[name^=customer_display_name]')
														,function(index, item){
															choiceValues += item.value;
														}
										);
										return ($.trim(choiceValues) == "");
									}else{
										return false;
									}
							 	}, this)
							},
							"checkCustomerLabelRequester": true
						},
						choicelistAgent: {
                            "required":{
                                depends: $.proxy(function(element) {
									if($(this.settings.dropdownChoiceDiv).css("display") == "block" && $(this.settings.dropParentDiv).is(':visible')){
                                        choiceValues = "";
                                        $.each( $(this.settings.dropdownChoiceDiv)
													.find("fieldset:visible")
													.find('input[name^=choice_]')
                                                        ,function(index, item){
                                                            choiceValues += item.value;
                                                        }
                                        );
                                        return ($.trim(choiceValues) == "");
                                    }else{
                                        return false;
                                    }
                                }, this)
                            },
							"checkCustomerLabelAgent": true
						},
					},
					messages: {
						choicelist: {
							required: this.settings.customMessages.noChoiceMessage
						},
						choicelistAgent: {
                            required: this.settings.customMessages.noChoiceMessage
                        }
					}
				}
			

			$.validator.addMethod("checkCustomerLabelAgent", $.proxy(function (value, element, param) {
				_condition = true;
				$.each($(this.settings.dropdownChoiceDiv)
							 .find("fieldset:visible")
							 .find('input[name^=choice_]')
							 ,function(){
								//Agent custom choice input validation
								if($.trim($(this).val()) == ""){
									_condition = false;
								}
							});
				return _condition;
			}, this),this.settings.customMessages.choiceEmpty);

			$.validator.addMethod("checkCustomerLabelRequester", $.proxy(function (value, element, param) {
				_condition = true;
				$.each($(this.settings.dropdownChoiceDiv)
							 .find("fieldset:visible input[name=customer_display_name]")
							 ,function(){
								//Requester custom choice input validation
								if($.trim($(this).val()) == ""){
									_condition = false;
								}
							});
				return _condition;
			}, this),this.settings.customMessages.choiceEmpty);
			return $.extend(true, {}, rules, choiceValidationRules);
		}
	};

	CustomDropdown.prototype = $.extend({}, CustomField.prototype, CustomDropdown.prototype);
	
})(window.jQuery);
