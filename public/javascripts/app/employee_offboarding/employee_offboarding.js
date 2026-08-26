
/**
* MODULE : NEW EMPLOYEE OFFBOARDING
*/

!(function($){

	/**
	* EmployeeOffboarding Class
	*
	* @param options {Object}
	* @constructor
	*/
	window.EmployeeOffboarding = function(options) {
		this.eventNamespace		= 'employeeOffboarding';
		this.eobStrings        	= I18n.t('js_translations.employee_onboarding');
		this.eofStrings        	= I18n.t('js_translations.employee_offboarding');

		this.templates			= HBSUtils.getSuffixedTemplates('employee_offboarding'); // Templates with name camel-cased and suffixed with 'Template'
		this.partials 			= HBSUtils.getSuffixedPartials('employee_offboarding');  // Partials with name camel-cased and suffixed with 'Partial'

		this.eobTemplates		= HBSUtils.getSuffixedTemplates('employee_onboarding'); // Templates with name camel-cased and suffixed with 'Template'
		this.eobPartials		= HBSUtils.getSuffixedPartials('employee_onboarding');  // Partials with name camel-cased and suffixed with 'Partial'

		// DOM variables
		this.document 			= $(document);
		this.bodyContainer		= $('body.employee-offboarding');
		this.container			= $('#admin-employee-offboarding-page');
		this.elements 			= {
			initiatorGroups: this.container.find('#initiator-groups'),
		};

		this.$checkListItems = $('.employee_offboarding #create-checklist');
		this.$checklistSideModalLink  = this.container.find('#checklist-item-sidepanel-link');

		this.$emailConfigView 	 = this.container.find('.stakeholder-email-config');
		this.$emailSubject       = this.$emailConfigView.find(".notif_form .subject_div #email_subject_1");
		this.$emailRemInterval   = this.$emailConfigView.find('#reminder-interval');
		this.$emailRemCheckbox   = this.$emailConfigView.find('#reminder-checkbox');
		this.$fromEmail          = this.$emailConfigView.find('#from_email');
		this.$emailRemError      = this.$emailConfigView.find('#reminder-error');
		this.$emailConfigView.find('#description_default').redactor(); // Email Message - Redactor Editor

		var self = this;
		// Namespaced events
		this.nsEvents = {};
		['click', 'change', 'blur', 'scroll'].each(function(e){
			self.nsEvents[e] = (e + '.' + self.eventNamespace);
		});

		this.initiator = { name: this.eobStrings.base_actors.hr };
		this.primaryStakeholder = {};
		this.secondaryStakeholder = {};
		this.customFormData   = {};
		this.custom_field_options = {};
		this.custom_field_type_map 		   = options.custom_field_type_map;
		this.custom_field_type_map_inverse = options.custom_field_type_map_inverse;
		this.mspEnabled = options.msp_enabled;
		this.primaryWorkspaceId = options.primary_workspace_id;
		this.isD42Enabled = options.isD42Enabled === true;
		this.fieldTemplate = {
			label			: '',
			custom          : true,
			placeholder		: "",
			required        : false,
			field_options   : {
				visible_in_portal : "true",
				date_only         : "true",
				content_name      : ""
			},
			visible          : true,
			required_for_closure : false,
			id               : null,
			choices          : [],
			levels           : [],
			action           : "create" // delete || edit || create
		};
		this.initiatedWizards = {};
		this.urls = {
			getCheckListItemsPath   : '/offboarding/templates',			// list all the checklist items onload
			getCheckListAgentsGroupsPath   : '/bootstrap/agents_groups',
			deleteCheckListItemPath : '/offboarding/templates/{0}',		// delete the checklist item in-place
			editCheckListItemPath   : '/offboarding/templates/{0}/edit',	// opens the side modal for editing
			newCheckListItemPath    : '/offboarding/templates/new',		// opens the side modal for creating
			createCheckListItemPath : '/offboarding/templates',			// create child ticket
			updateCheckListItemPath : '/offboarding/templates/{0}'			// save checklist item properties
		};
		
		this.custom_fields_type_icon_mapper = {
			"text"      : "sr_text",
			"email"     : "sr_text",
			"para"      : "sr_paragraph",
			"number"    : "sr_numbers",
			"dropdown"  : "sr_dropdown",
			"auto_complete"  : "sr_dropdown",
			"checkbox"  : "sr_checkbox",
			"dependent" : "sr_nested_fields",
			"decimal"   : "sr_decimal",
			"date"      : "sr_calendar",
			"date_time" : "sr_calendar",
			"date_only" : "sr_calendar",
			"big_number": "sr_numbers",
			"paragraph" : "sr_paragraph",
			"url"       : "sr_url",
			"lookup_bigint"	: "sr_dropdown",
			"static_rich_text": "sr_content",
			"multi_select_dropdown": "sr_multi_select_dropdown",
			"multi_lookup": "sr_multi_select_dropdown",
			"attachment": "sr_attachment"
		};
		this.assetFormFields = {};
		this.softwareFormFields = {};
		this.managedSofwareOptions = [
			{ id: 1, name: 'restricted', text: this.eofStrings.software_advanced_settings.restricted},
			{ id: 2, name: 'ignored', text: this.eofStrings.software_advanced_settings.ignored},
			{ id: 3, name: 'managed', text: this.eofStrings.software_advanced_settings.managed},
			{ id: 4, name: 'discovered', text: this.eofStrings.software_advanced_settings.discovered},
			{ id: 5, name: 'disabled', text: this.eofStrings.software_advanced_settings.disabled},
			{ id: 6, name: 'in_review', text: this.eofStrings.software_advanced_settings.in_review}
		];
		this.stakeholderEmailData = {};
		this.reportingManagerId = 2;
		this.isModernUI = window.mode === 'modern-ui';
	};

	EmployeeOffboarding.prototype = {

		init: function() {
			this.detachEvents();
			this.initiateWizard();
			this.attachEvents();
		},

		getErrorMessage: function(err) {
			var responseText = JSON.parse(err.responseText);
			var errorMessage = responseText.errors && responseText.errors.length && (responseText.errors[0].message || responseText.errors[0]);
			return errorMessage || responseText.message;
		},

		updateActorInfo: function(actor, type, updateInput) {
			this.container.find('[data-update-' + type + '-name="true"]').each(function() {
				this.innerText = this.dataset.localeKey ? I18n.t(this.dataset.localeKey, {stakeholder: actor.name}) : actor.name;
			});
			if (updateInput) {
				this.container.find('[data-update-' + type + '-value="true"]').val(actor.name);	
			}
		},

		initiateWizard: function() {
			var self = this;
			var isEofPageDataLoaded = false;
			var isEofActorLoaded = false;
			this.EofApi = new EofWorker();
			this.EofApi.load().then(function() {
				isEofPageDataLoaded = true;
				window.EOF = self.EofApi;
				self.setupInitiatorGroups(self.EofApi);
				self.setupStickyHeader(self.EofApi.active);
				self.container.find('#main').removeClass('hide');
				$('.shim-loader').remove();
				self.isDependantInitialApisCompleted(isEofPageDataLoaded, isEofActorLoaded);
			});
			this.EofApi.loadActor().then(function() {
				isEofActorLoaded = true;
				if(self.EofApi.UI.shouldShowWizard()) {
					var actor = self.EofApi.getActor(1);
					actor.form.load()
						.then(function(actorFormData) {
								self.customFormData[self.initiator.id] = actorFormData['fields'].length ? actorFormData['fields'] : self.EofApi.initiatorDefaultFields;
								self.renderPlaceholders(actorFormData);
						});
					self.initiator = _.extend(self.initiator, { name: actor.name, id: actor.id });
					self.primaryStakeholder = _.extend(self.primaryStakeholder, { name: actor.name, id: actor.id });
					self.updateActorInfo(actor, 'initiator', true);
					self.container.find('.nav-tabs a[data-toggle="tab"]').removeClass('disabled');
					_.defer(function() {
						self.container.find('.nav-link[data-target="#add-initiator"]').trigger(self.nsEvents.click);
						self.EofApi.loadStakeholder().then(function() {
							var stakeholder = self.getSecondaryStakeholder();
							if (stakeholder) {
								self.secondaryStakeholder = _.extend(self.secondaryStakeholder, { name: stakeholder.name, id: stakeholder.id });
							}
							self.container.find('ul.nav-tabs').removeClass('disabled');
						});
					});
				} else {
					self.updateActorInfo({name: I18n.t('js_translations.employee_onboarding.base_actors.hr')}, 'initiator', true);
					self.container.find('#offboarding-essentials-link').trigger('click');
				}
				self.isDependantInitialApisCompleted(isEofPageDataLoaded, isEofActorLoaded);
			});
		},



		updateBtnState: function(btn, state){
			switch(state) {
				case 'saving':
					$(btn).text(this.eobStrings.saving).addClass('disabled');
					break;
				default:
					$(btn).text(this.eobStrings.continue).removeClass('disabled');
			}
		},

		saveAssetOrSoftwareFields: function(self, meta, btn, formType) {
			var actor = self.getActiveActor();
			self.updateBtnState(btn, 'saving');
			actor.form.fields = self.genericCustomFields.getCustomFieldJson();
			if(!self.hasValidDynamicFields()){
				self.updateBtnState(btn);
				return;
			}
			actor.form.software_statuses = self.softwareFormIds;
			actor.save();
			var msg;
			actor.form.save(actor.name, formType)
			.then(function(res) {
				if(res) {
					msg = { text: self.eobStrings.toaster['save_success'] };
					self.customFormData[actor.id] = res.fields;
					self.EofApi.getStakeholder(actor.id).form.load(formType).then(function(data){
						self[formType+'FormFields'] = data.fields;
					});
					toastr.success(I18n.t('js_translations.custom_translation.form_success'));
					if(formType == 'asset' && !self.EofApi.software_ticket_creation) {
						// navigate to email section directly, since it doesn't have software form
						self.navigateWizard(self, {show: 'stakeholder-email-config', hide: 'asset-software-config'});
					} else {
						self.navigateWizard(self, meta);
					}
				} else {
					msg = { error: true, text: self.eobStrings.error + ': ' + res.error.join('!! ') };
				}
			})
			.catch(function(err) {
				var errorMsg = self.getErrorMessage(err) || self.eobStrings['save_failure'];
				msg = { error: true, text: errorMsg };
			})
			.finally(function() {
				msg && msg.error && toastr.error(msg.text);
				self.updateBtnState(btn);
			});
			this.saveVisibleInitiatorFields(actor);
		},

		saveVisibleInitiatorFields: function(actor) {
			var visibleInitiatorFields = this.container.find(".stakeholder-fields").select2("val");
			privateApiAjax({
				type: 'PUT',
				url: API_V2_PATH+'/offboarding/asset_form/actors/'+actor.id,
				data: ItilUtil.protoJSONStringify({visible_initiator_fields: visibleInitiatorFields, name: actor.name})
			});
		},

		hasValidDynamicFields: function(){
			var $form = this.container.find('form#genericUpdateForm');
			if(!$form.valid()){ 
				$form.find('select.error:visible').first()[0].scrollIntoView({ behavior: "smooth", block: "center" });
				return false;
			}
			return true;
		},

		validateWizard: function(self, meta, btn) {
			var valid = false;
			switch(meta.validate) {
				case 'add-initiator':
					if(!self.container.find('[data-update-initiator-value="true"]').val()) {
		   				self.updateActorInfo({name: I18n.t('js_translations.employee_onboarding.base_actors.hr')}, 'initiator', true);
		  			}
					valid = true;
					break;
				case 'config-employee-fields':
					self.updateBtnState(btn, 'saving');
					self.createUpdateActorDetails(self.initiator.id).then(function(Actor) {
						Actor.form.fields = self.genericCustomFields.getCustomFieldJson();
						if(!self.hasValidDynamicFields()){
							self.updateBtnState(btn);
							return;
						}
						Actor.save();
						var msg;
						Actor.form.save(Actor.name)
							.then(function(res) {
								if(res) {
									msg = { text: self.eobStrings.toaster['save_success'] };
									self.customFormData[self.initiator.id] = res.fields;
									self.EofApi.getActor(self.initiator.id).form.load().then(function(data) {
										self.renderPlaceholders(data);
									})
									self.navigateWizard(self, meta);
									self.container.find('.nav-tabs a[data-toggle="tab"]').removeClass('disabled');
									self.container.find('ul.nav-tabs').removeClass('disabled');
									self.toggleButtonEnablement();
								} else {
									msg = { error: true, text: self.eobStrings.error + ': ' + res.error.join('!! ') };
								}
							})
							.catch(function(err) {
								var errorMsg = self.getErrorMessage(err) || self.eobStrings['save_failure'];
								msg = { error: true, text: errorMsg };
							})
							.finally(function() {
								msg.error && toastr.error(msg.text);
								self.updateBtnState(btn);
							});
					})
					break;
				case 'stakeholder-config':
					if(!this.checkForOffboardingRequest(true)) {
						this.saveStakeholderData(meta);
					}
					break;
				case 'reclaim-assets':
					this.saveAssetOrSoftwareFields(self, meta, btn, 'asset');
					break;
				case 'revoke-softwares':
					this.saveSoftwareStatuses();
					this.saveAssetOrSoftwareFields(self, meta, btn, 'software');
					break;
				case 'stakeholder-email-config':
					this.handleStakeholderEmail(meta);
					break;
				default:
					valid = true;
			}
			if (valid) {
				self.navigateWizard(self, meta);
			}
		},

		navigateWizard: function(self, meta) {
			var nextWizard = self.container.find('.wizard-container.' + meta.show);
			self.container.find('.wizard-container.' + meta.hide).addClass('hide');
			nextWizard.removeClass('hide');
			self.container.find('.nav-link[data-target="#' + meta.next + '"]').trigger('click')
			var wizardActionBtn = nextWizard.find('.wizard-action .navigate-wizard');
			var secondaryStakeholder = self.getActiveActor();
			secondaryStakeholder = (secondaryStakeholder && secondaryStakeholder.name) ? secondaryStakeholder : self.initiator;
			self.updateActorInfo(secondaryStakeholder, 'stakeholder');
			self.updateActorInfo(self.initiator, 'initiator');
			switch(meta.next || meta.show) {
				case 'config-employee-fields':
					{
						wizardActionBtn.addClass('disabled');
						self.getGenericForm().then(function(formData){
							self.resetFormBuilder('initiator', formData);
							var fields = [];
							if (self.initiator.id) {
								var actor = self.EofApi.getActor(self.initiator.id);
								var fields = [];
								actor.form.load()
									.then(function(actorFormData) {
										self.customFormData[self.initiator.id] = actorFormData['fields'];
										fields = actorFormData['fields'].length ? actorFormData['fields'] : self.EofApi.initiatorDefaultFields;
									}).finally(function() {
										self.init_genericCustomFields(fields);
										wizardActionBtn.removeClass('disabled');
									});
							} else {
								self.customFormData[1] = self.EofApi.initiatorDefaultFields;
								self.init_genericCustomFields(self.customFormData[1]);
								wizardActionBtn.removeClass('disabled');
							}
							self.setStickyHeader();
						});
					}
					break;
				case 'retrieve-assets':
					if (!self.initiatedWizards.stakeholderInitialConfig) {
						self.setupStakeholderInitialConfig();
						self.initiatedWizards['stakeholderInitialConfig'] = true;
					}
					break;

				case 'asset-software-config':
					// if no stakeholder configured then skip reclaim assets & revoke softwares > go to create tickets tab
					self.container.find('.stakeholder-field-config').addClass('hide');
					if(!self.EofApi.asset_form_active && !self.EofApi.software_form_active) {
						nextWizard.addClass('hide');
						self.container.find('.wizard-container.' + meta.hide).removeClass('hide');
						self.container.find('.nav-link[data-target="#create-tickets"]').trigger('click');
					} else {
						if(self.EofApi.asset_ticket_creation) {
							self.container.find('.reclaim-steps').toggleClass('hide', self.EofApi.asset_ticket_creation && !self.EofApi.software_ticket_creation);
							self.container.find('.asset-software-config .reclaim-assets')
							.removeClass('hide')
							.find('.wizard-action button')
							.addClass('disabled');

							self.getGenericForm().then(function(formData){
								self.resetFormBuilder('asset', formData);
								self.renderAssetSoftwareFields('asset');
							});
						} else {
							self.navigateWizard(self, {show: 'revoke-softwares', hide: 'reclaim-assets'});
						}
					}

					break;

				case 'revoke-softwares':					
					if(!self.EofApi.software_ticket_creation) {
						self.container.find('.reclaim-steps').addClass('hide');
						self.container.find('.nav-link[data-target="#create-tickets"]').trigger('click');
					} else {
						self.container.find('.asset-software-config .reclaim-assets').addClass('hide');
						self.container.find('.asset-software-config .revoke-softwares')
						.removeClass('hide')
						.find('.wizard-action button')
						.addClass('disabled');
						self.container.find('.reclaim-steps').toggleClass('hide', !self.EofApi.asset_ticket_creation && self.EofApi.software_ticket_creation);
						self.getGenericForm().then(function(formData){
							// if no stakeholder configured then skip reclaim assets & revoke softwares > go to create tickets tab
							self.resetFormBuilder('software', formData);
							self.renderAssetSoftwareFields('software');
						});
					}
					break;
				case 'stakeholder-email-config':
					if(self.EofApi.active_stakeholder_id == 1) {
						self.container.find('.nav-link[data-target="#create-tickets"]').trigger('click');
					} else {
						var stakeholder = self.getActiveActor();
						self.container.find('.asset-software-config').addClass('hide');
						self.container.find('.asset-software-config .revoke-softwares').addClass('hide');
						self.renderEmailSection(stakeholder.id, stakeholder.name);
						self.renderActorEmail(stakeholder);
					}

					break;
				case 'stakeholder-config':
					self.updateBtnState(wizardActionBtn);
					self.resetRetriveRevokePage();
					break;
			}
		},

		handleStakeholderEmail: function(meta) {
			if(!this.validateEmailTemplateFields()) return false;
			var self = this;
			var msg = {};
			var actorObj = this.getActiveActor();
			var $submitBtn = this.container.find('.email-config-btn');
			self.saveActorEmail(actorObj);
			$submitBtn.addClass('disabled');
			actorObj.save('', true).then(function() {
				toastr.success(I18n.t('js_translations.custom_translation.form_success'));
				self.navigateWizard(self, meta);
			}).catch(function(error) {
				var errorMsg = self.getErrorMessage(error);
				msg = { error: true, text: errorMsg || I18n.t('js_translations.employee_onboarding.something_went_wrong')};
				reject();
			}).finally(function() {
				$submitBtn.removeClass('disabled');
				msg.error && toastr.error(msg.text);
			});
		},

		//Render Email Section
		renderEmailSection: function(actorId, actorName) {
			var stakeholder = actorName, self = this;
			// this.toggleView('$emailConfigView');
			this.$emailSubject.removeClass('error');
			this.$emailConfigView.find("#subject_error").removeClass('display-block');
			this.$emailRemInterval.removeClass('error');
			this.$emailRemError.addClass('hide');
			this.$emailRemInterval.off('change').on('change', function(){
				self.validateEmailRemainderInterval();
			});
			this.$emailConfigView.find(".title").text(I18n.t('js_translations.employee_onboarding.wizard.stakeholder.email_template.customize', {stakeholder}));
		},

		replaceEmployeeNamePlaceholder: function(subject){
			return /\{\{cf_employee_name\}\}/.test(subject) ? subject : subject.replace(/\{cf_employee_name\}/g, '{{cf_employee_name}}');
		},

		//Render Actor_Email_Content
		renderActorEmail: function(actor){
			if(!actor) return;
			var actorObjEmail = this.stakeholderEmailData,
					emailOptionsRemInterval, fromEmail;
			if(actorObjEmail && actorObjEmail.subject) {
				this.$emailSubject.val(this.replaceEmployeeNamePlaceholder(actorObjEmail.subject));
				this.$emailConfigView.find("#description_default").setCode(actorObjEmail.message);
				emailOptionsRemInterval = actorObjEmail.options ? actorObjEmail.options.reminder : '';
				this.$emailRemCheckbox.prop('checked', !!emailOptionsRemInterval);
				this.$emailRemInterval.val(emailOptionsRemInterval ? emailOptionsRemInterval : '24');
				fromEmail = actorObjEmail.options ? actorObjEmail.options.from_email || '' : '';
				this.$fromEmail.select2('val', fromEmail);
			} else {
				this.renderEmptyEmail();
			}

		},

		//Render Empty_email_for_new_actor
		renderEmptyEmail: function(){
			var stakeholder_form_url = '{{stakeholder_form_url}}';
			this.$emailSubject.val(this.replaceEmployeeNamePlaceholder(I18n.t('js_translations.employee_offboarding.wizard.stakeholder.sample_email_template.subject')));
			this.$emailConfigView.find("#description_default").setCode(I18n.t('js_translations.employee_offboarding.wizard.stakeholder.sample_email_template.message', {stakeholder_form_url}));
		},

		//Validate Email Template fields
		validateEmailTemplateFields: function(){
			var from_email_len = true;

			if (!window.singleWorkspaceMode) {
				from_email_len = this.$fromEmail.val().length;
				this.$fromEmail.toggleClass('error', !from_email_len);
				this.$emailConfigView.find('#from_email_error').toggleClass('hide', !!from_email_len);
			}
			//Validate Email Subject

			var subject_length = this.$emailSubject.val().trim().length;
			this.$emailSubject.toggleClass('error', !subject_length);
			this.$emailConfigView.find("#subject_error").toggleClass('hide', !!subject_length);
			return !!from_email_len && !!subject_length && this.$emailRemError.hasClass('hide');
		},

		validateEmailRemainderInterval: function() {
			var regex = /^\d+$/,
				remIntervalValue = this.$emailRemInterval.val();
				isValidRemInterval = regex.test(remIntervalValue) && remIntervalValue >= 1 && remIntervalValue <= 72;
			this.$emailRemError.toggleClass('hide', isValidRemInterval);
			this.$emailRemInterval.toggleClass('error', !isValidRemInterval);
		},

		//Save Actor Email to Actor Object
		saveActorEmail: function(actorObj){
			jQuery("#description").find(".redactor_editor #cursor").remove();
			var message = $('#description_default').getCode();
			actorObj.email = {
				subject: this.$emailSubject.val(),
				message: ItilUtil.addMarginZeroToPTag(message),
				reminder_checked: this.$emailRemCheckbox.is(':checked'),
				interval: this.$emailRemInterval.val(),
				from_email: this.$fromEmail.val()
			};
		},

		//add placeholders in the placeholder dialog
		renderPlaceholders: function(actorFormData){
			var self = this;
			var placeholder_list = jQuery("#placeholder-btn");
			placeholder_list.empty();
			if(!$.isEmptyObject(actorFormData["fields"])) {
				$.each(actorFormData["fields"], function (key, value) {
					addPlaceholderBtn(whitelistedPlaceholderFieldTypes, placeholder_list, value);
					if(value.field_options.isSection) {
						$.each(value.fields, function (key, dfValue) {
							addPlaceholderBtn(whitelistedPlaceholderFieldTypes, placeholder_list, dfValue);
						});
					}
				});
				placeholder_list.append("<li class='ph-item' id='placeholder-btn-requestor_name'><div class='btn-group'><button  class='btn btn-mini' data-placeholder='{{stakeholder_form_url}}'>"+I18n.t('js_translations.employee_onboarding.placeholder.stakeholder_form_url')+"</button>\n" +
					"            </div>\n" +
					"          </li>");
			}

			function addPlaceholderBtn(whitelistedPlaceholderFieldTypes, placeholder_list, value) {
				if (_.contains(whitelistedPlaceholderFieldTypes, parseInt(value["type"]))) {
					var newValue = _.clone(value);
					if (value.name && value.name.startsWith("actor_")) {
						newValue.nested =  [{
								name: `${value.name}_email`,
								label: I18n.t('js_translations.workflow_lookup.reader_placeholder.email_label', { label: value.label }),
							}];
					}
					placeholder_list.append(self.eobTemplates.placeholderItemTemplate(newValue));
				}
			}
		},

		saveStakeholderData: function(meta) {
			var self = this;
			var $secStakeholder = $('#stakeholder-initial-config .secondary-stakeholder.active');
			var isInitiator = $secStakeholder.hasClass('initiator');
			var stakeholderName = $secStakeholder.find('input.name').val();
			var isSecondStakeholderRequired = this.container.find('select[name="require-stakeholder"]').val() === 'yes';
			if (this.EofApi.fromServer.asset_ticket_creation !== this.EofApi.asset_ticket_creation || this.EofApi.fromServer.software_ticket_creation !== this.EofApi.software_ticket_creation){
					this.container.find('.nav-link[data-target="#create-tickets"]').data("type", ""); 
			 }
			if(isSecondStakeholderRequired && $secStakeholder.length) {
				if(!isInitiator && this.checkIfFieldExistWithStakeholderName(stakeholderName)) {
					ItilUtil.showToastr(I18n.t('js_translations.employee_offboarding.form_errors.stakeholder_name_error', {
						field_name: stakeholderName
					}), 'error');
					return;
				}
				var wizardActionBtn = $secStakeholder.closest('.wizard-container').find('.wizard-action .navigate-wizard');
				self.updateBtnState(wizardActionBtn, 'saving');
				if(isInitiator) {
					self.container.find('#stakeholder-notice-info').addClass('hide');
					self.updateActiveStakeholderId(meta, self.initiator.id, true);
				} else {
					self.createUpdateStakeholderDetails(stakeholderName).then(function(actor) {
						self.secondaryStakeholder = actor;
						self.updateActorInfo(self.secondaryStakeholder, 'stakeholder');
						var $secStakeholderInfo = self.container.find('#stakeholder-notice-info');
						$secStakeholderInfo.find('.sec-stakeholder-info')
						.text(I18n.t('js_translations.employee_offboarding.stakeholer_config.banner_text', {
							stakeholder: stakeholderName, initiator: self.initiator.name
						}));
						$secStakeholderInfo.removeClass('hide');
						self.updateActiveStakeholderId(meta, self.reportingManagerId, true);
					}).catch(function(error) {
						var errorMsg = self.getErrorMessage(error);
						msg = { error: true, text: errorMsg || I18n.t('js_translations.employee_onboarding.something_went_wrong')};
					}).finally(function() {
						self.updateBtnState(wizardActionBtn);
					});
				}
			} else if(isSecondStakeholderRequired) {
				// toaster to select secondary stakeholder
				toastr.error(I18n.t('js_translations.employee_offboarding.form_errors.select_stakeholder'));
				return;
			} else {
				self.updateActiveStakeholderId(meta, self.initiator.id, false);
				self.container.find('.nav-link[data-target="#create-tickets"]').trigger('click');
			}	
		},

		checkIfFieldExistWithStakeholderName: function(name) {
			var initiatorFormFields = this.EofApi.getActor(1).form.fields;
			var fieldWithSameName = initiatorFormFields.find(function(field){
				if(field.custom && field.label === name) {
					return true;
				} else if(field.field_options.isSection) {
					return field.fields.some(function(field){ return field.label === name; });
				}
			});
			return !!fieldWithSameName;
		},

		updateActiveStakeholderId: function(meta, updatedActiveStakeholderId, canNavigate) {
			var self = this;
			if(this.EofApi.active_stakeholder_id != updatedActiveStakeholderId) {
				this.reloadInitiatorForm();
			}
			this.EofApi.active_stakeholder_id = updatedActiveStakeholderId;
			this.saveFormData().then(function(){
				if(canNavigate) {
					self.navigateWizard(self, meta);
				}
			});
		},

		reloadInitiatorForm: function() {
			var actor = this.EofApi.getActor(1);
			actor.form.isLoaded = false;
		},

		renderAssetSoftwareFields: function(formType) {
			var self = this;
			var actor = this.getActiveActor();
			var isAssetForm = formType === 'asset';
			this.EofApi.getStakeholder(actor.id).form.load(formType).then(function(data){
				if(data.fields.length) {
					self.init_genericCustomFields(data.fields);
				} else {
					self.init_genericCustomFields(isAssetForm ? getAssetFields() : getSoftwareFields());
				}
				self.container.find('.stakeholder-field-config').removeClass('hide');
				if(!self.EofApi.asset_ticket_creation) {
					privateApiAjax({
						type: 'GET',
						url: API_V2_PATH+'/offboarding/asset_form/actors/'+actor.id,
						success: function(data){
							self.stakeholderEmailData = data.actor.email;
							self.initStakeholderFields(data.actor.visible_initiator_fields || []);
							self.setStickyHeader();
						}
					});
				} else {
					if(isAssetForm) {
						self.stakeholderEmailData = data.actor.email;
						self.initStakeholderFields(data.actor.visible_initiator_fields || []);
						self.setStickyHeader();
					}
				}
				if(!isAssetForm) {
					self.initManageSoftwareFields(data.actor.software_statuses || []);
					self.setStickyHeader();
				}
				self.container.find('.asset-software-config .wizard-action button').removeClass('disabled');
			});
		},

		getActiveActor: function() {
			var actor, active_id = this.EofApi.active_stakeholder_id;
			if (active_id === 1 ) {
				actor = this.EofApi.getStakeholders().find(item => item.id == 1);
			} else {
				actor = this.getSecondaryStakeholder();
			}
			return actor;
		},

		getSecondaryStakeholder: function() {
			return this.EofApi.getStakeholders().find(item => item.id !== 1);
		},

		resetFormBuilder: function(formName, formData) {
			this.container.find('#'+formName+'-form').html(formData);
			this.generateCustomFieldsIniters();
		},

		getGenericForm: function() {
			this.container.find('.eof-form-container').html('<div class="loading-box"></div>');
			return new Promise(function(resolve, reject){
				privateApiAjax({
					url: '/admin/employee_offboarding/generic_form_builder',
					success: function(data) {
						resolve(data);
					}
				});
			})
			
		},

		setupInitiatorGroups: function(eof) {
			// this will be removed once the backend API is updated to send the groups in the required format
			eof.groups.agent = eof.groups.agent.map(function(option) {
				return {
					id: option.id,
					value: DOMPurify.sanitize(unescapeHtml(option.value))
				};
			});
			eof.groups.requester = eof.groups.requester.map(function(option) {
				return {
					id: option.id,
					value: DOMPurify.sanitize(option.value)
				};
			});
			this.elements.initiatorGroups.multiSelectOptgroup({
				searchFieldPlaceholder: I18n.t('js_translations.employee_onboarding.placeholders.groups'),
				optionsGroupData: [
					{
						groupId: 'requester',
						groupName: I18n.t('js_translations.employee_onboarding.groups.requester'),
						selectedDrodownValues: eof.groups.requester,
						initialApiUrl: API_V2_PATH + '/requester_groups?per_page=3&page=',
						initialApiUrlPage: 1,
						searchApiUrl: API_V2_PATH + '/requester_groups/autocomplete',
						searchApiUrlPage: 1
					},
					{
						groupId: 'agent',
						groupName: I18n.t('js_translations.employee_onboarding.groups.agent'),
						selectedDrodownValues: eof.groups.agent,
						initialApiUrl: API_V2_PATH + '/groups/all_groups?per_page=3&page=',
						initialApiUrlPage: 1,
						searchApiUrl: API_V2_PATH + '/groups/autocomplete',
						searchApiUrlPage: 1
				}]
			});
		},

		setupStickyHeader: function() {
			new OnboardingStickyHeader({
				el: '#sticky-header',
				replace: true,
				compiledTemplateFn: this.templates.stickyHeaderTemplate,
				data: {
					adminHomeUrl : '/admin/home',
					activationStatus: this.EofApi.initiator_form_active
				}
			});
		},

		toggleButtonEnablement: function(){
			var isEmptyActor = this.EofApi.getActors().length == 0;
			var statusWrapper = this.container.find('#offboarding-status-wrapper');
			statusWrapper.toggleClass('disable-toggle tooltip', isEmptyActor);
			if(isEmptyActor){
				statusWrapper.attr({'data-original-title': I18n.t('js_translations.employee_offboarding.toogle_disable_info')});
			}
		},

		isDependantInitialApisCompleted: function(isEofPageDataLoaded, isEofActorLoaded) {
			if (isEofPageDataLoaded && isEofActorLoaded){
				this.toggleButtonEnablement();
			}
		},

		focusInitiatorInput: function(self) {
			self.container.find('.actor.initiator').addClass('active');
			self.container.find('.wizard-container.add-initiator .name').focus();
		},

		isInitiator: function(id) {
			return id ? id === 1 : !this.EofApi.getActors().length;
		},

		isCustomTextActorField: function(field) {
			return field.name && field.name.indexOf('actor_') !== -1 && field.name.indexOf('cf_') === -1 && field.field_options.internal === 'false';
		},

		createUpdateActorDetails: function(id, name) {
			var self = this;
			var msg = {};
			var actorObj = id ? this.EofApi.getActor(id) : new this.EofApi.Actor();
			actorObj.name = name || this.initiator.name;

			return new Promise(function(resolve, reject) {
				actorObj.save().then(function(actor) {
					if(self.isInitiator(actor.id)) {
						if (!id) {
							var canCreateCMDBTicket = self.isD42Enabled ? false : true;
							self.EofApi.asset_ticket_creation = canCreateCMDBTicket;
							self.EofApi.software_ticket_creation = canCreateCMDBTicket;
							self.EofApi.asset_form_active = canCreateCMDBTicket;
							self.EofApi.software_form_active = canCreateCMDBTicket;
						}
						self.initiator = _.extend(self.initiator, { name: actor.name, id: actor.id });
						self.primaryStakeholder = actor;
						var groups = self.elements.initiatorGroups.multiSelectOptgroup({getSelectedOptions: true, optionsGroupData: [{groupId: 'agent'}, {groupId: 'requester'}]});
						self.EofApi.saveData({groups: groups}).then(function(response){
							self.EofApi.groups = response.fromServer.groups;
							resolve(actor);
						});
					} else {
						resolve(actor);
					}
				}).catch(function(error) {
					var errorMsg = self.getErrorMessage(error);
					msg = { error: true, text: errorMsg || I18n.t('js_translations.employee_onboarding.something_went_wrong')};
					reject();
				}).finally(function() {
					msg.error && toastr.error(msg.text);
				});
			});
		},

		createUpdateStakeholderDetails: function(name) {
			var self = this;
			var msg = {};
			var actorObj = this.secondaryStakeholder.id ? this.EofApi.getStakeholder(this.secondaryStakeholder.id) : new this.EofApi.Stakeholder();
			actorObj.name = name;

			return new Promise(function(resolve, reject) {
				actorObj.save('', false, true).then(function(actor) {
					self.secondaryStakeholder = actor;
					resolve(actor);
				}).catch(function(error) {
					var errorMsg = self.getErrorMessage(error);
					msg = { error: true, text: errorMsg || I18n.t('js_translations.employee_onboarding.something_went_wrong')};
					reject();
				}).finally(function() {
					msg.error && toastr.error(msg.text);
				});
			});
		},

		saveFormData: function(data) {
			var self = this;
			return new Promise(function(resolve, reject) {
				self.EofApi.saveData(data || {}).then(function(res) {
					resolve(res);
				}).catch(function(error) {
					console.error(JSON.parse(error.responseText));
					reject();
				});
			});
		},

		attachEvents: function() {
			var self = this;

			// essentials modal close
			this.document.on('hidden.bs.modal.employeeOffboarding', '.offboarding-essentials', function() {
				if (!self.initiator.id) {
					self.container.find('.nav-link[data-target="#add-initiator"]').trigger('click');
					setTimeout(function(){
						self.focusInitiatorInput(self);
					});
				} else {
					self.container.find('.nav-link[data-target="#' + self.container.find('.tab-pane.active').attr('id') + '"]').trigger('click');
				}
			});

			// initiator name input
			this.container.on(this.nsEvents.blur, '.add-initiator .name, .secondary-stakeholder .name', function(event) {
				var isInitiator = jQuery(this).data('updateInitiatorValue');
				var stakeholder = isInitiator ? 'initiator' : 'secondaryStakeholder';
				if (this.value.length) {
					if (self[stakeholder].name !== this.value) {
						self[stakeholder] = _.extend(self[stakeholder], { name: this.value });
						self.updateActorInfo(self[stakeholder], isInitiator ? 'initiator' : 'stakeholder', true);
					}
				} else {
					jQuery(this).val(self[stakeholder].name);
				}
			});

			// initiator name input
			this.container.on(this.nsEvents.click, '#initiator-groups [data-key="agent_groups"]', function() {
				self.elements.initiatorGroups.removeClass('invalid');
			});

			// enable/disable
			this.container.on(this.nsEvents.change, '#employee_offboarding_toggle', function() {
				self.EofApi.toggle().saveStatus().then(function() {
					var statusKey = self.EofApi.initiator_form_active ? 'enable' : 'disable';
					$('#toggle-status-text').text(self.eofStrings[statusKey]);
					toastr.success(self.eofStrings[statusKey + '_success_msg']);
				});
			});

			// wizard action btn
			this.container.on(this.nsEvents.click, '.navigate-wizard', function() {
				if (this.dataset.validate) {
					self.validateWizard(self, this.dataset, this);
				} else {
					self.navigateWizard(self, this.dataset);
				}
			});

			// auto-detect-assets-softwares events
			this.container.on(this.nsEvents.change, '#auto-detect-assets-softwares', function(event, param) {
				$('#auto-detect-config .config, #stakeholder-initial-config').toggleClass('hide', !this.checked);
				if(!param) {
					$('#auto-detect-config .config').find('input').prop('checked', this.checked).trigger('change');
				}
				$('select[name="require-stakeholder"]').val(this.checked ? 'yes' : 'no').trigger('change');
			});

			this.container.on(this.nsEvents.change, '#auto-detect-assets, #auto-detect-softwares', function(event, param) {
				self.EofApi[this.dataset.formName] = this.checked;
				var isAssetsOrSoftwareChecked = self.container.find('#auto-detect-assets').is(':checked') || self.container.find('#auto-detect-softwares').is(':checked');
				if(!isAssetsOrSoftwareChecked) {
					self.container.find('#auto-detect-assets-softwares').prop('checked', false).trigger('change', 'PROGMATIC_CHANGE');
				}
			});

			// stakeholder config events
			this.container.on(this.nsEvents.change, 'select[name="require-stakeholder"]', function() {
				var showStakeholder = this.value === 'yes';
				self.EofApi.asset_form_active = showStakeholder;
				self.EofApi.software_form_active = showStakeholder;
				if (showStakeholder) {
					self.container.find('.stakeholder-info').removeClass('hide');
				} else {
					self.container.find('.stakeholder-info').addClass('hide');
					self.setTabUnvisted('a[data-target="#retrieve-assets"]');
				}
			});

			this.container.on(this.nsEvents.click, '.add-stakeholder', function() {
				if(self.checkForOffboardingRequest()) return false;
				$(this).addClass('hide');
				self.initSecondaryStakeholder();
			});

			$(document).on(this.nsEvents.click, '.modal-footer #software-status-config-modal-submit', function(event) {
				self.saveSoftwareStatuses();
				$('.modal-footer #software-status-config-modal-cancel').click();
			});

			var $targetElement;
			this.container.on(this.nsEvents.click, '#stakeholder-initial-config .secondary-stakeholder', function(event) {
				if(event.target.classList.value.includes('secondary-stakeholder')) {
					$targetElement = $(event.target);
				} else {
					$targetElement = $(event.target).closest('.secondary-stakeholder');
				}
				$targetElement.addClass('active').siblings('.secondary-stakeholder').removeClass('active');
			});

			this.container.on(this.nsEvents.click, '#delete-stakeholder', function(){
				// TODO [CLEANUP_CLASSIC_UI]: Remove width from the modal config below
				ItilUtil.createConfirmModal({
					width: '512px',
					height: '238px',
					title: I18n.t('js_translations.employee_offboarding.delete_stakeholder'),
					content: '<p>'+I18n.t('js_translations.employee_offboarding.stakeholer_config.delete_stakeholder') +'</p><p>'+
							I18n.t('js_translations.employee_offboarding.stakeholer_config.del_stakeholer_confirm')+'</p>',
					submit_label: I18n.t('js_translations.delete'),
					confirmCallback: function(){
						if(self.checkForOffboardingRequest()) return false;
						var secondaryStakeholder = self.EofApi.getStakeholder(self.secondaryStakeholder.id);
						if(secondaryStakeholder) {
							self.EofApi.active_stakeholder_id = self.initiator.id;
							self.saveFormData().then(function(){
								self.reloadInitiatorForm();
								secondaryStakeholder.delete().then(function() {
									self.secondaryStakeholder = {};
									self.setTabUnvisted('a[data-target="#retrieve-assets"]');
									self.removeSecondStakeholder();
								}).catch(function(error) {
									var errorMsg = self.getErrorMessage(error) || I18n.t('js_translations.employee_onboarding.something_went_wrong');
									toastr.error(errorMsg);
								});
							});							
						} else {
							self.removeSecondStakeholder();
						}
					}
				  });
			});

			 // Step tabs toggler
			 this.container.find('ul.nav-tabs').on(this.nsEvents.click, "a[data-toggle='tab']", function stepsToggler(e) {
				e.preventDefault();
				var $this = $(this);

				// tab specific actions
				switch($this.data('target')) {
					case "#add-initiator":
						var $addInitiator = self.container.find('#add-initiator')
						$addInitiator.find('.wizard-container').addClass('hide');
						$addInitiator.find('.wizard-container.add-initiator').removeClass('hide');
						break;
					case "#retrieve-assets":
						self.setupStakeholderInitialConfig();
						self.resetRetriveRevokePage();
						break;
				}
			});

			this.container.on(this.nsEvents.click, '.nav-link[data-target="#create-tickets"]', function() {
				if(!$(this).data('type')) {
					Promise.all([
						self.fetchApiData(self.urls.getCheckListItemsPath),
						self.fetchApiData(self.urls.getCheckListAgentsGroupsPath)
					])
					.then(function([checkListItemsResponse, checkListAgentsGroupResponse]) {
						checkListItemsResponse.groups = checkListAgentsGroupResponse.groups;
						self.setupCheckListTab(checkListItemsResponse);
					})
					.catch(function(error) {
						console.error('Error fetching data:', error);
					});
					$(this).data("type", "ct-visited"); // prevent remote fetch for subsequent clicks
				}
			});

			this.container.on(this.nsEvents.click, '#asset-soft-preview-btn', function(e) {
				var formFields = self.genericCustomFields.getCustomFieldJson();
				self.showAssetOrSoftwareForm(formFields, jQuery(e.target).data('formType'));
			});			

			this.container.on(this.nsEvents.click, '#eof-completion', function() {
				toastr.success(self.eofStrings.toaster.eof_completion);
			});
			
		},
		fetchApiData: function(url) {
			return new Promise(function(resolve, reject) {
					privateApiAjax({
							type: "GET",
							url: API_V2_PATH + url,
							success: resolve,
							error: reject
					});
			});
		},

		showAssetOrSoftwareForm: function(formFields, formType) {
			var clonedFormFields = JSON.parse(JSON.parse(ItilUtil.protoJSONStringify(formFields)));
			var defaultField = clonedFormFields.find(function(field){return field.name === ("cf_select_action_that_needs_to_be_taken_for_this_"+formType)});
			var commonFields = clonedFormFields.filter(function(field){return field.name != ("cf_select_action_that_needs_to_be_taken_for_this_"+formType)});
			var $assetSoftwarePreview = this.bodyContainer.find('#asset-soft-form-fields-preview');
			$assetSoftwarePreview.html(this.templates.previewAssetSoftwareFormTemplate({type: formType, isAsset: formType == 'asset'})).addClass('hide');
			$assetSoftwarePreview.find('#ticket-creation-info').fsBanner({
				content: I18n.t('js_translations.employee_offboarding.preview.'+formType+'.ticket_note'),
				canClose: false,
				type: 'warning'
			});
			this.bodyContainer.find('#eof-asset-soft-preview-form').find('.loader-content').toggleClass('hide');
			this.container.find('#open-asset-soft-preview-form').trigger('click');
			this.container.find('#open-asset-soft-preview-form')
			var modalTitle = I18n.t('js_translations.employee_offboarding.preview.'+formType+'.modal_header');
			this.bodyContainer.find('#eof-asset-soft-preview-form .modal-title').text(modalTitle).attr('title', modalTitle);
			for(var i=0; i<3; i++) {
				var clonedDfField = JSON.parse(ItilUtil.jsonStringifyWrapper(defaultField));
				if(clonedDfField.id) {
					clonedDfField.id = clonedDfField.id.toString() + '_'+i;
				} else {
					clonedDfField.id = Date.now().toString();
				}
				if(Array.isArray(clonedDfField.field_options.section_info)) {
					clonedDfField.field_options.section_info = ItilUtil.protoJSONStringify(clonedDfField.field_options.section_info);
				}
				OnboardingPublicFormUtils.renderform('#eof-asset-soft-preview-form #'+formType+'-preview-'+i+' ul', [clonedDfField], {"location_lf_options": locationLfOptions, module: 'offboarding_'+formType, actorId: this.EofApi.active_stakeholder_id}, catalog_field_type_map, {[clonedDfField.name]: clonedDfField.choices[i].value});
			}
			if(commonFields && commonFields.length) {
				// do this when the field is not yet saved in db
				this.setIdForFields(commonFields);
			}

			OnboardingPublicFormUtils.renderform('#common-fields-list', commonFields, {"location_lf_options": locationLfOptions,  module: 'offboarding_'+formType, actorId: this.EofApi.active_stakeholder_id}, catalog_field_type_map);
			OnboardingPublicFormUtils.initInputTypes();
			this.bodyContainer.find('#eof-asset-soft-preview-form').find('.loader-content, #asset-soft-form-fields-preview').toggleClass('hide');
		},

		setIdForFields: function(formFields) {
			var self = this;
			var fieldId;
			formFields.forEach(function(field, i){
				fieldId = field.id;
				field.id = Date.now().toString();
				if(!fieldId) {
					self.setIdForFieldsOrChoices(field.choices);
					self.setIdForFieldsOrChoices(field.fields);
				}
			});
		},

		setIdForFieldsOrChoices: function(fieldOrChoice){
			if(fieldOrChoice && fieldOrChoice.length) {
				fieldOrChoice.forEach(function(data, i){
					if(!data.id) {
						data.id = Date.now().toString();
					}
				});
			}
		},

		removeSecondStakeholder: function() {
			this.container.find('.actor.stakeholder').remove();
			this.container.find('.actor.add-stakeholder').removeClass('hide');
			this.container.find('#stakeholder-notice-info').addClass('hide');
		},

		setTabUnvisted: function(element) {
			this.container.find(element).data('visited', false);
		},

		saveSoftwareStatuses: function() {
			this.softwareStatuses = $('.software-status-dd').select2('data');
			this.softwareFormIds = this.softwareStatuses.map((obj) => obj.id);
		},

		resetRetriveRevokePage: function() {
			var $wizardContainer = this.container.find('#retrieve-assets').find('.wizard-container');
			$wizardContainer.addClass('hide');
			$wizardContainer.find('.reclaim-revoke').addClass('hide');
			var $stakeholderConfig = this.container.find('#retrieve-assets').find('.stakeholder-config');
			$stakeholderConfig.removeClass('hide');
			this.updateBtnState($stakeholderConfig.find('.navigate-wizard'));
		},

		detachEvents: function() {
			this.document.off(this.eventNamespace);
			this.container.off(this.eventNamespace);
		},

		generateCustomFieldsIniters: function() {
			var self = this;
			var genericCustomFieldsInstance = self.initGenericCustomFields();
			var _initerFn = function(actorCustomFields, cb) {
				genericCustomFieldsInstance.removeFields();
				self.initGenericFormBuilder(actorCustomFields, genericCustomFieldsInstance);
				self['genericCustomFields'] = genericCustomFieldsInstance;           // self.reportingManagerCustomFields = ...
				genericCustomFieldsInstance.checkFieldCount();
				jQuery("#generic-custom-fields-dialog").draggable({
					cancel: ".content-details-sr, .ctrlHolder"
				});
				cb && cb();
			};

			self['init_genericCustomFields'] = _initerFn;	
		},

		setCustomFieldOptions: function() {
			return this.custom_field_options = {
				parent_div_class	: '' ,
				main_element_type	: 'li',
				label_class			: '',
				label_parent_class	: '',
				element_class		: '',
				element_parent_class	: '',
				container			: '#generic-form',
				options_wrapper		: true,
				drag_drop_field		: true,
				dependent_hide		: true,
				enabled				: false,
				replace_container	: false,
				level				: 1,
				dropdown_blank		: false,
				ignore_required		: true,
				hide_visible_in_portal	: true
			}; 
		},

		initGenericCustomFields: function(){
			var self = this;
			var customFieldsInitData = {
				formContainer		  			: $('form#genericUpdateForm'),
				displayContainer	  			: $('ul#generic-custom-item-field-form'),
				dialogContainer		  			: $('#generic-custom-fields-dialog'),
				propertiesContainer   			: $('#generic-custom-fields-dialog-item-field-properties'),
				custom_field_options  			: self.setCustomFieldOptions(),
				fieldTemplate		  			: this.fieldTemplate,
				custom_field_type_map 			: this.custom_field_type_map,
				custom_field_type_map_inverse	: this.custom_field_type_map_inverse,
				moduleName          				: 'employee_offboarding',
				customDisabledFields        : ['cf_employee_email'],
				blockChoiceIdGeneration			: true, // block id creation for dropdown and multiselect choices, since the id will be created in formserv,
				restrictDefaultFieldDropInsideDySection	: true,
				maxAttachmentLimit : maxAttachmentFieldsLimit
			};
			// needed below fields in window object to use it in constructSections method in itil_drag_drop_custom_fields.js
			window.catalog_field_type_map = this.custom_field_type_map;
			window.custom_field_options = this.custom_field_options;

			var _genericCustomFields = new GenericCustomFields(customFieldsInitData);
			_genericCustomFields.init();
			return _genericCustomFields;
		},

		/**
		* Builds existing form and form field picker via formserv_field_customizer.js
		*
		* @param {Object} customFields
		*/
		initGenericFormBuilder: function(customFields, genericCustomFieldsInstance){
			var self = this;
			$.each(customFields, function initCf(i, cf){
				if(!cf['custom']) {
					cf['editable'] = cf['custom'];
				} else {
					cf['editable'] = cf['editable'] != undefined ? cf['editable'] : cf['custom'];
				}
				generic_form_builder.init_cf(cf, self.custom_field_type_map, self.custom_field_options, '');
			});

			//Populating dynamic section fields
			$.each(customFields, function(index, fieldJson) {
				var secFieldSelector = '#generic-custom-item-field-form li.custom-field:nth-child(' + (index+2) + '):not(.section_field)';
				genericCustomFieldsInstance.constructSections(fieldJson, $(secFieldSelector), secFieldSelector);				
				if(!fieldJson.editable)	{
					$("select[name='cf_transfer_ownership_to']").closest('li.custom-field').addClass('restrict-options-edit noSRSort');
				}
			});

			window.custom_field_options.parent_div_class = ''; // reset to empty so that it won't be added for newly added fields

			jQuery('form#genericUpdateForm').on('change', '.section_select',function (ev) {
				var sectionDropdown = jQuery(this);
				sectionDropdown.valid();
				sectionDropdown.parents('.is_section').find('.add_section').toggleClass('disabledButton',!sectionDropdown.find('option:not(.select2-selected)').length);
			});

			$('#generic-fields-custom-fields-dialog').draggable({
				cancel: '.content-details-sr, .ctrlHolder'
			});

			['asset', 'software'].forEach(function(formName) {
				var $defaultField = self.container.find('#'+formName+'-form #generic-form [name="cf_select_action_that_needs_to_be_taken_for_this_'+formName+'"]');
				var sectionFieldMetaContent = self.templates.userAssetFieldTemplate({name: formName});
				var $defaultFieldContainer;
				if($defaultField.length) {
					$defaultFieldContainer = $defaultField.closest('li.is_section');
				} else {
					$defaultFieldContainer = self.container.find('#'+formName+'-form #generic-form > li.is_section').first();
				}
				$defaultFieldContainer.addClass('eof-default-mandatory-field restrict-options-edit restrict-field-sort').prepend(sectionFieldMetaContent);
			});


		},

		setStickyHeader: function() {
	  		var headerHt = $('#sticky_header').outerHeight();
					var $toolbar = $('.field-picker');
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
	  		$toolbar.stick_in_parent({offset_top: offsetTop, parent: $('.tab-content')});
		},

		initManageSoftwareFields: function(selectedOptions) {
			var self = this;
			this.container.find('.software-status-dd')
				.select2('destroy')
				.select2({
					multiple: true,
					data: self.managedSofwareOptions
				}).select2('val', (selectedOptions.length && selectedOptions) || [self.managedSofwareOptions[2].id, self.managedSofwareOptions[5].id]);
		},

		setupStakeholderInitialConfig: function() {
			var activeActor = this.getSecondaryStakeholder() || {};
			new HBSComponent({
				el: '#auto-detect-config',
				compiledTemplateFn: this.templates.autoDetectAssetsSoftwaresTemplate,
				data: {
					autoDetect: this.EofApi.fromServer.asset_ticket_creation || this.EofApi.fromServer.software_ticket_creation,
					assetTicketCreation: this.EofApi.fromServer.asset_ticket_creation,
					softwareTicketCreation: this.EofApi.fromServer.software_ticket_creation,
					isD42Enabled: this.isD42Enabled
				}
			});

			Handlebars.registerPartial('stakeholder', this.templates.stakeholderTemplate);
			new HBSComponent({
				el: '#stakeholder-initial-config',
				compiledTemplateFn: this.templates.stakeholderInitialConfigTemplate,
				data: {
					showStakeholder: this.EofApi.fromServer.asset_form_active,
					initiator: this.initiator,
					stakeholder: activeActor,
					activeStakeholderId: this.EofApi.fromServer.active_stakeholder_id,
					secondaryStakeholder: !!activeActor.id,
					stakeholderId: this.reportingManagerId
				}
			});
			this.container.find('#stakeholder-initial-config').toggleClass('hide', (!this.EofApi.fromServer.asset_ticket_creation && !this.EofApi.fromServer.software_ticket_creation));
		},

		initStakeholderFields: function(selectedInitiatorFields) {
			var self = this;
			var selectedOptionIds = [];
			var initiatorFields = [];
			var formFields = self.EofApi.getActor(1).form.fields;

			formFields.forEach(function(field, i){
				initiatorFields.push(field);
				if(field.fields.length > 0 && field.field_options.isSection) {
					field.fields.forEach(function(dyField){
						initiatorFields.push(dyField);
					});
				}
			});

			var select2InitiatorFields = initiatorFields.filter(function(field) { if(field.type !== 1024) { return field; }})
									.map(function(field) { return { id: field.id, name: field.name, text: unescapeHtml(field.label) } });
			if(selectedInitiatorFields.length) {
				selectedOptionIds = selectedInitiatorFields;
			} else {
				selectedOptionIds = select2InitiatorFields.map(function(field){ return field.id });
			}
			this.container.find('.stakeholder-fields')
				.select2('destroy')
				.select2({
					multiple: true,
					data: select2InitiatorFields,
				}).select2('val', selectedOptionIds);
		},

		initSecondaryStakeholder: function() {
			var stakeholderTemplate = this.templates.stakeholderTemplate({
				activeStakeholderId: this.EofApi.active_stakeholder_id,
				stakeholder: { name: I18n.t('js_translations.employee_onboarding.base_actors.reporting_manager') },
				stakeholderId: this.reportingManagerId
			});
			this.container.find('.stakeholders .actor-seperator').after(stakeholderTemplate);
		},

		//concats the keys inside an object into array of objects
		concat: function(s, o) { 
			return Array.prototype.concat.apply(s,Object.values(o || {})); 
		},

		// checks when to add the "No fields" card
		checkForNoSelectedFieldsItems: function($el) {
			if(this.selectedFieldsItems.fields.length === 0) {
                $el.find('#ticket-field-container').removeClass('has-fields');
            }
		},

		// disable the link if there are no fields to be shown in the source pane
		checkIfAvailablePresent: function(availableFields, $el) {
			var availableCount = 0;
			var actorsList = _.keys(availableFields);
			// Iterate at every actor level
			_.each(actorsList, function(actorId) {
				var formTypes = _.keys(availableFields[actorId]);
				// Iterate at every form type level
				_.each(formTypes, function(formType) {
					var fields = availableFields[actorId][formType];
					
					// start of fields iteration
					_.each(fields, function(field) {
						// If there are any non dynamic fields we add the count of the avaialble fields
						if (!field.nested_fields) {
							availableCount += 1;
						} else {
							// If the dynamic section is not checked we add it to the available count
							var nested_fields = field.nested_fields;
							if (!field['checked']) {
								availableCount += 1;
							} else {
								// If the choice fields of the dynamic section is not checked we add the count of the avaialble fields
								_.each(nested_fields, function(nf) {
									if (!nf['checked']) {
										availableCount += 1;
									}
								});
							}
						}
					});
					// end of fields iteration
				});
			});
			$el.toggleClass('disable-link', availableCount === 0);
		},

		//inserts a particular item into the selected object
		insertIntoSelected: function(selected) {
			selected["deletable"] = true;
			this.selectedFieldsItems.fields.push(selected);
		},

		//removes a particular item from the Selected Object
		removeFromSelected: function(obj, $el) {
			var selectedCollection = this.selectedFieldsItems.fields;
			var delIndex = selectedCollection.indexOf(_.find(selectedCollection, function(o) { return obj["value"] === o["value"]; }) );
			delIndex > -1 && selectedCollection.splice(delIndex, 1);
		},

		//inserts a particular item into the available object
		insertIntoAvailable: function(obj) {
			var self = this;
			var val = obj["value"];
			obj["deletable"] = false;
			var key = val.slice(0, -1*(val.split(".").pop().length + 1));
			key = self.actorData[key];
			
			var formType = 'initiator_fields';
			if(obj['formType']) {
				formType = obj['formType'];
			}

			// Reset the field based on the key and formType
			var resetFieldState = function(sourceFieldList, sourceField) {
				var field = _.find(sourceFieldList, function(fEl) { 
					return fEl['value'] === sourceField['value'] 
				});
				if (field) {
					field.class = '';
					field.checked = false;
					field.deletable = false;
				}
			}
			
			// If the field is a nested dependant CHOICE field we uncheck it in the choice-field mapping
			if (obj['parentValue']) {	
				var parentField = _.find(this.availableFieldsItems.fields[key][formType], function(field) {
					return field.value === obj['parentValue'];
				});
				var choiceKey = obj['choice'];
				var nestedFields = parentField.mapped_choices[choiceKey]['fields'];
				resetFieldState(nestedFields, obj);
			} else if (obj['nested_fields']) { // If the field is a dynamic dropdown field we uncheck it in the avaialble fields
				resetFieldState(this.availableFieldsItems.fields[key][formType], obj);
			} else {
				this.availableFieldsItems.fields[key][formType].push(obj);
			}
		},

		// display the selected fields and items for a particular checklist item or child tickets
	    renderSelectedFieldsItems: function(collection, isAssociationFlow) {
	    	var self = this;
			var $el = self.bodyContainer.find('#checklist-selected-fields');
	  		if(collection && collection.length > 0) {
	  			//render the selected fields - render the hbs
				var $selectedFieldsOrItems = $el.closest('#ticket-field-container');
				var onFieldItemDelete = function(e) {
                    e.preventDefault();
                    var $delEl = $(this).closest('.onboarding-content-item');
					var deletingValue = $delEl.data("object");
					var $checklistFormDataFields = $(this).closest('.checklist-item-form-data-fields');
					self.insertIntoAvailable(deletingValue);
					self.removeFromSelected(deletingValue, $checklistFormDataFields);
					$delEl.fadeOut(100, function(){
						$delEl.remove();
						self.checkForNoSelectedFieldsItems($checklistFormDataFields);
					});
					self.checkIfAvailablePresent(self.availableFieldsItems.fields, $checklistFormDataFields.find('.checklist-associate-fields-items'));
                    return false;
				};
				
				var renderFieldItem = function(item, isUpdate) {
                   return new FieldItemTemplate({
                        el: $el,
                        compiledTemplateFn: self.eobPartials.fieldItemTemplatePartial,
						data: item,
						append: !!isUpdate
                    });
				};

				if(isAssociationFlow) {
					_.each(collection, function(item) {
						var fieldItemTemplate = renderFieldItem([item], isAssociationFlow);
						fieldItemTemplate.$el.find('.onboarding-content-item').last().blink(1, false);
					});
				} else {
					renderFieldItem(collection);
				}
				$selectedFieldsOrItems.addClass('has-fields');
				
				// Delete click handler
				$el.off(self.nsEvents.click, '.onboarding-content-item .remove-item')
				.on(self.nsEvents.click, '.onboarding-content-item .remove-item', onFieldItemDelete);
			}
			var section = $el.closest('.checklist-item-form-data-fields').find('.checklist-associate-fields-items');
			self.checkIfAvailablePresent(self.availableFieldsItems.fields, section);
		},

		// removes a collection of objects from the available
		removeFromAvailable: function(collection, searchKey) {
			/**
			 * collection: {
			 * 	initiator: [{}, {}],
			 * 	asset: [{}, {}]
			 * 	...
			 * }
			 */
			var setFieldAsDisabledCheckbox = function(field) {
				field.class = 'selected-field'; // Prevent the deselection of field via clicking on the item element
				field.checked = true;
				field.deletable = false;
			};
			
			if(collection && Object.values(collection).length > 0) {
				_.each(Object.values(collection), function(fieldsList) {
					var deleteIndex = -1;
					
					// The field to be removed could you top level or nested field
					_.each(fieldsList, function(fieldEl, idx) { 
						if (searchKey === fieldEl['value']) {
							deleteIndex = idx;
						}
						// If the field index is already found no need to check the nested fields
						if (fieldEl['nested_fields'] && deleteIndex === -1) {
							_.each(fieldEl['nested_fields'], function(nestedFieldEl, id) {
								if (searchKey === nestedFieldEl['value']) {
									setFieldAsDisabledCheckbox(nestedFieldEl);
								}
							});
						}
					});
					// Dont delete the dynamic dependant fields
					if ((deleteIndex !== -1) && fieldsList[deleteIndex] && !fieldsList[deleteIndex]['nested_fields']) {
						fieldsList.splice(deleteIndex, 1);
					} else if (deleteIndex !== -1 && (fieldsList[deleteIndex].value === searchKey) ) { // The field could be a nested dependant field
						// Disable the dynamic dependant fields and show them as selected but cannot be un-checked
						setFieldAsDisabledCheckbox(fieldsList[deleteIndex]);
					}
				});
			}
		},

		// this function gets the field type id and gives the respective ficon name
		getFieldTypeIcon: function(type, field_attr){
            var fieldText = field_attr ? field_attr : this.custom_field_type_map[type].replace("custom_","");
            return this.custom_fields_type_icon_mapper[fieldText];
        },

		//  Converts an array (this.onboardingRequesterGroups) to an object
		getOnboardingRequesterGroups: function(){
			var checkListItemsGroupsArray = this.onboardingRequesterGroups;

			// Transforming Employee onboarding groups to an object to avoid traversal for each item
			var groupObj = checkListItemsGroupsArray.reduceRight(function(obj, item) {
				obj[item.id] = item;
				return obj;
			}, {});

			return groupObj;
		},

		getWSGroups: function() {
			var checkListItemsWSGroups = this.ws_groups || {};
			var wsGroups = {};

			Object.entries(checkListItemsWSGroups).each(function(pair) {
				var workspace_id = pair[0], workspace_groups = pair[1];
				var groupObj = workspace_groups.reduceRight(function(obj, item) {
					obj[item.id] = item;
					return obj;
				}, {});
				wsGroups[workspace_id] = groupObj;
			});

			return wsGroups;
		},

		createHierarchicalTickets: function(childTicketTemplates, childHeirarchy) {
			var ticketTemplates = JSON.parse(ItilUtil.protoJSONStringify(childTicketTemplates));
			var hierarchicalTickets = [];
			var predecessorTicket;
			var getPredecessorTicketFromSuccessors = function(hierarchicalTickets, ticketId, isSuccessorParent) {
				if(!isSuccessorParent) { 
					//initialize only at first recursive of function call
					predecessorTicket = '' 
				};
				for(var i = 0; i < hierarchicalTickets.length; i++) {
					// isSuccessorParent flag is used to skip base predecssor tickets
					if(isSuccessorParent && hierarchicalTickets[i].template.id == ticketId) {
						predecessorTicket = hierarchicalTickets[i];
						break;
					} else if (hierarchicalTickets[i].template.successor_tickets.length > 0){
						if(getPredecessorTicketFromSuccessors(hierarchicalTickets[i].template.successor_tickets, ticketId, true)) {
							break;
						}
					}
				}
				return predecessorTicket;
			}
			//get successor ticket which is already a predecessor
			var getSuccessorsTicketFromPredecessor = function(ticketId) {
				var successorTicket;
				for(var i = 0; i < hierarchicalTickets.length; i++) {
					if(hierarchicalTickets[i].template.id == ticketId) {
						successorTicket = hierarchicalTickets[i];
						hierarchicalTickets.splice(i, 1);
						break;
					}
				}
				return successorTicket;
			}
			var addSuccessorTicket = function(predecessorTicket, sIds) {
				sIds.forEach(function(sId, index) {
					var existingSuccessorTicket = getSuccessorsTicketFromPredecessor(sId);
					if(existingSuccessorTicket) {
						predecessorTicket.template.successor_tickets.push(existingSuccessorTicket);
					} else {
						ticketTemplates[sId].template.successor_tickets = [];
						predecessorTicket.template.successor_tickets.push(ticketTemplates[sId]);
					}
				});
			}
			for (var [pId, sIds] of Object.entries(childHeirarchy)) {
				if(ticketTemplates[pId].template.parent_template_id != 1) {
					var existingPredecessorTicket = getPredecessorTicketFromSuccessors(hierarchicalTickets, pId, false);
					var predecessorTicket;
					if(hierarchicalTickets.length == 0) {
						predecessorTicket = ticketTemplates[pId];
						predecessorTicket.template.successor_tickets = [];
						sIds.forEach(function(sId, index) {
							ticketTemplates[sId].template.successor_tickets = [];
							predecessorTicket.template.successor_tickets.push(ticketTemplates[sId])
						});
						hierarchicalTickets.push(predecessorTicket);
					} else if(!existingPredecessorTicket) {
						predecessorTicket = ticketTemplates[pId];
						predecessorTicket.template.successor_tickets = [];
						addSuccessorTicket(predecessorTicket, sIds);
						hierarchicalTickets.push(predecessorTicket);
					} else if(existingPredecessorTicket) {
						addSuccessorTicket(existingPredecessorTicket, sIds);
					}
				}
			}
			return hierarchicalTickets;
		},

		renderChildTickets: function(childTickets, $el) {
			var isLastTicket, context, itemHtml,
			self = this,
			groupObj = this.getOnboardingRequesterGroups(),
			wsGroups = this.getWSGroups();
			childTickets.forEach(function(ticket, index){
				var templateType = ticket.template && ticket.template.template_data.custom_data.type;  // Hide's auto generated tickets if the auto detect is turned off
				if(templateType) {
				   var isSoftwareTemplate = templateType === 'software' || templateType === 'other_softwares';
				   var isAssetTemplate = templateType === 'asset';
				   if ( (isAssetTemplate && !self.EofApi.fromServer.asset_ticket_creation) || (isSoftwareTemplate && !self.EofApi.fromServer.software_ticket_creation)) {
                      return;
				   }
				}
				var currentWsId = ticket.template.template_data.custom_data.workspace_id || self.primaryWorkspaceId;
				context = { 'template': ticket.template, 'group': groupObj, 'wsGroups': wsGroups, 'currentWsId': currentWsId };
				isLastTicket = (childTickets.length - 1) == index; 
				$.extend(context, { 'isLastTicket': isLastTicket });
				itemHtml = self.partials.checklistItemTemplatePartial(context);
				$($el).append(itemHtml);
				if(ticket.template.successor_tickets.length > 0) {
					self.renderChildTickets(ticket.template.successor_tickets, $('#child-ticket-'+ticket.template.id).find('.successor-tickets'));
				}
			})
		},

		createWsSpecificGroups: function(groups) {
			var wsGroups = {}
			groups.forEach(function(groupData){
				if(wsGroups[groupData.workspace_id]) {
					wsGroups[groupData.workspace_id].push(groupData)
				} else {
					wsGroups[groupData.workspace_id] = [groupData];
				}
			});
			return wsGroups;
		},

		// Tab 3 - Checklist items tab - displays all the checklist items so far configured
		setupCheckListTab: function(checklistItems) {
			var self = this;

			this.onboardingRequesterGroups = checklistItems.groups;
			this.workspaces = checklistItems.workspaces;
			this.ws_groups = this.createWsSpecificGroups(this.onboardingRequesterGroups);

			var status = {};
			var groupObj = this.getOnboardingRequesterGroups();

			var setAttributesToSelected = function(collection, options, viewObject, availableList) {
				if(collection.length > 0) {
					_(collection).each(function(val) {
						var selected = null;
						_.each(availableList, function(availableFieldEl){
							if (val === availableFieldEl["value"]) {
								selected = availableFieldEl;
							} else if (availableFieldEl.nested_fields) {
								_.each(availableFieldEl.nested_fields, function(nestedFieldEl){
									if (val === nestedFieldEl["value"]) {
										selected = nestedFieldEl;
									}
								});
							}
						});
						if(selected) {
							selected["deletable"] = !! options.isSelected;
							selected["id"] = options.id;
							selected["name"] = selected["label"];
							var key, value;
								selected["icon_name"] = "ficon-" + self.getFieldTypeIcon(selected["type"], selected["field_attr"]);
								// removes the field from the available object -parameters passed - array from which the element has to be removed and the search value
								var actorId = val.slice(0, val.indexOf('.')); // eg: val = 1.xxxxxx where 1 is the actor id
								actorName = options.actorData[actorId];
                                key = actorName;
								value = val;
							// We deepclone the field and push it to the viewObject since we need to maintain the selected dynamic field in the availableFieldsItems in checked and disabled state
							viewObject['fields'].push(JSON.parse(JSON.stringify(selected)));
							self.removeFromAvailable(self.availableFieldsItems.fields[key], value);
						}
					});
				}
			};

			var setAttributesToAvailable = function(collection, options, viewObject) {
				Object.keys(collection).forEach(function(key) {
					key = parseInt(key); // Key is the actor id
					_(collection[key]).each(function(val){
						val.forEach(function(fieldEl, index) {
							fieldEl["deletable"] = options.isSelected;
							fieldEl["name"] = fieldEl["label"];
							fieldEl["icon_name"] = "ficon-" + self.getFieldTypeIcon(fieldEl["type"], fieldEl["field_attr"]);
							fieldEl["id"] = options.id; // ticket id
							if (fieldEl.nested_fields) {
								formatNestedFields(fieldEl, options);
							}
						});
					});
					var actorObj = self.EofApi.getStakeholder(key);
					if (actorObj) collection[actorObj.name] = collection[key];
					delete options.fields[key];
				});
				viewObject.fields = collection;
			};
			
			// These are the list of default fields which we display for the system generated special tickets for asset/software managed & unmanaged
			var defaultFieldList = [
				I18n.t('js_translations.employee_offboarding.section_field.asset_name'),
				I18n.t('js_translations.employee_offboarding.default_fields.asset_field.label'),
				I18n.t('js_translations.employee_offboarding.section_field.software_name'),
				I18n.t('js_translations.employee_offboarding.default_fields.software_field.label'),
				I18n.t('js_translations.employee_offboarding.default_fields.common_options.transfer_to')
			]

			// The default fields are only applicable for the special tickets for asset/software managed only
			var setFieldAsDefault = function(fieldEl, formType) {
				if(!['asset', 'software'].includes(formType)) return;

				var formTypeKey = formType === 'asset' ? 'is_asset_field' : 'is_software_field';
				if (defaultFieldList.includes(fieldEl['label']) && fieldEl[formTypeKey]) {
					fieldEl['isDefaultField'] = true;
				}
			}
			
			var formatNestedFields = function(fieldEl, options) {
				var formData = options.templateInfo && options.templateInfo.template_data;
				var formType = formData && formData.custom_data && formData.custom_data.type;
				// The default fields are only applicable for the special tickets for asset/software managed & unmanaged
				setFieldAsDefault(fieldEl, formType);

				fieldEl.mapped_choices = {};
				_.each(fieldEl.nested_fields, function(nestedFieldEl) {
					if (nestedFieldEl.choices.length > 0) {
						var choices = nestedFieldEl.choices;
						delete nestedFieldEl.choices;
						_.each(choices, function(choice) {
							if (!fieldEl.mapped_choices[choice]) {
								fieldEl.mapped_choices[choice] = { fields: [] };
							}
							// Default asset and software fields have one more default dependent field part of the section
							setFieldAsDefault(nestedFieldEl, formType);
							nestedFieldEl["deletable"] = options.isSelected;
							nestedFieldEl["name"] = nestedFieldEl["label"];
							nestedFieldEl["icon_name"] = "ficon-" + self.getFieldTypeIcon(nestedFieldEl["type"], nestedFieldEl["field_attr"]);
							nestedFieldEl["id"] = options.id; // ticket id
							nestedFieldEl['formType'] = fieldEl.formType;
							nestedFieldEl['parentValue'] = fieldEl.value;
							nestedFieldEl['choice'] = choice;
							
							fieldEl.mapped_choices[choice]['fields'].push(nestedFieldEl);
						})
					}
				});
				
				if (fieldEl.unmapped_choices && fieldEl.unmapped_choices.length > 0) {
					_.each(fieldEl.unmapped_choices, function(choice) {
						// Add { fields: [] } to the mapped_choices object
						if (!fieldEl.mapped_choices[choice]) {
							fieldEl.mapped_choices[choice] = { fields: [] };
						}
					});
				}
			}
			
			var populateSelectedViewObject = function(options) {
				var viewObject = {
					"fields": []
				};
				var fieldsArray = [];
				if (options.fields) {
					Object.keys(self.availableFieldsItems.fields).forEach(function(key) {
						var actorFieldsObj = self.availableFieldsItems.fields[key];
						Object.keys(actorFieldsObj).forEach(function(formTypeKey) {
                            fieldsArray = Array.prototype.concat.apply(fieldsArray, actorFieldsObj[formTypeKey]);
						});
					})
					setAttributesToSelected(options.fields, options, viewObject, fieldsArray);
				}
				return viewObject;
			};

			//populate the selected and available object
			var populateAvailableViewObject = function(options) {
				var viewObject = {};
				// set fields to the object
				if(!options.fields) {
					viewObject["fields"] = {};
				} else {
					setAttributesToAvailable(options.fields, options, viewObject);
				}
				return viewObject;
			};

			// construct view object for sideModal
			var constructViewObject = function(response) {
				var wo = jQuery.extend(true, {}, response);
				var template = wo.template && wo.template.template;			
				var actorData = wo.actor_data;

				var options = {
					"fields"      : wo.form_config.fields,
					"isSelected"  : false,
					"id"          : template && template.id,
					"templateInfo": template,
					"actorData"   : actorData
				};
				self.availableFieldsItems = populateAvailableViewObject(options);
				self.hasSectionField = wo.form_config.has_section_fields;
				var templateData = template && template.template_data;
				var selectedFields = [];
				// Concat all the selected fields data to display in the sideModal selection
				if (templateData) {
					selectedFields = selectedFields.concat(templateData.field_data);
					if (templateData.asset_data) 	{ selectedFields = selectedFields.concat(templateData.asset_data); }
					if (templateData.software_data) { selectedFields = selectedFields.concat(templateData.software_data); }
				}
				options = {
					"fields"      : selectedFields,
					"isSelected"  : true,
					"id"          : template && template.id,
					"templateInfo": template,
					"actorData"   : actorData
				};
				self.selectedFieldsItems = populateSelectedViewObject(options);
			};

			// Transform response to set fields type so we dont have to iterate multiple times
			var transformFieldsResponse = function(response) {
				if (response.form_config.fields) {
					var fields = response.form_config.fields;
					var formTypeKeyMap = {
						'asset': 'is_asset_field',
						'asset_common': 'is_asset_common_field',
						'software': 'is_software_field',
						'software_common': 'is_software_common_field'
					}
					// Traverse every actor and form type to set the field type
					Object.keys(fields).forEach(function(actorId) {
						Object.keys(fields[actorId]).forEach(function(formType) {
							fields[actorId][formType].forEach(function(field) {
								var key = formTypeKeyMap[formType];
								if (key) {
									field[key] = true;
									field['formType'] = formType; // Form type is used to track the field hierarchy
								}
								// set the nested fields form type
								if (field.nested_fields) {
									field.nested_fields.forEach(function(nestedField) {
										nestedField[key] = true;
										nestedField['formType'] = formType; // Form type is used to track the field hierarchy
									});
								}
							});
						});
					});
				}
			};

			// opens up the sidemodal
			var openSideModal = function(response) {
				transformFieldsResponse(response);
				
				self.setupChecklistSidepane.call(self, response);

				constructViewObject(response);

				self.actorData = response.actor_data;
				self.renderSelectedFieldsItems(self.selectedFieldsItems.fields, false, response.actor_data);

				self.$checklistSideModalLink.trigger('click');
			};

			//create checklist item function
			var onCreate = function() {
				privateApiAjax({ type: "GET", url: API_V2_PATH + self.urls.newCheckListItemPath, success: openSideModal});
			};

			// populates the sidemodal with respective checklist item details (edit mode)
			var onShow = function() {
				var $item = $(this).parents('.checklist-item');
				var url = ItilUtil.format(self.urls.editCheckListItemPath, [$item.data('id')]);
				privateApiAjax({ type: "GET", url: API_V2_PATH + url, success: openSideModal});

			};

			var onDelete = function() {
				var $item = $(this).parents('.checklist-item');
				privateApiAjax({
					type: "DELETE",
					url: API_V2_PATH + ItilUtil.format(self.urls.deleteCheckListItemPath, [$item.data('id')]),
					success: function(response) {
						if(response.errors) {
							status = {text: Object.values(response.errors || {}).join(','), error: true};
						} else {
							$('#child-tickets-container').empty();
							var hierarchicalTickets = self.createHierarchicalTickets(response.template, response.ticket_heirarchy);
							self.renderChildTickets(hierarchicalTickets, '#child-tickets-container');
							status = { text: I18n.t("js_translations.employee_onboarding.tabs_text.delete_success_status"), error: false };
						}
					},
					error: function() {
						status = { text: I18n.t("js_translations.employee_onboarding.tabs_text.delete_failed_status"), error: true };
					},
					complete: function() {
						status.text && (status.error ? toastr.error(status.text) : toastr.success(status.text));
					}
				});
			};

			var getParentTemplate = function() {
				var parentTemplate;
				for (var [ticketId, ticketData] of Object.entries(checklistItems.template)) {
					if(ticketData.template.parent_template_id == 1) {
						parentTemplate = ticketData;
						break;
					}
				}
				return parentTemplate.template;
			}

			// Render saved checklist items
			var currentWsId =  getParentTemplate(checklistItems.template).template_data.custom_data.workspace_id || self.primaryWorkspaceId;
			var context = { 
				"template": getParentTemplate(checklistItems.template),
				"hasChildTicket": Object.keys(checklistItems.template).length > 1,
				"group": groupObj,
				"wsGroups": this.getWSGroups(),
				"currentWsId": currentWsId,
				"isModernUI": this.isModernUI
			};
			new OnboardingChecklistItemsList({
				el   : "#checklist-items",
				data : context,
				compiledTemplateFn: this.templates.checklistItemsTemplate,
				onDelete : onDelete,
				onShow   : onShow,
				onCreate : onCreate
			});

			var hierarchicalTickets = self.createHierarchicalTickets(checklistItems.template, checklistItems.ticket_heirarchy);
			var $childTicketsContainer = $('#child-tickets-container');
			$childTicketsContainer.empty();
			self.renderChildTickets(hierarchicalTickets, '#child-tickets-container');
			var isScrollBarAtBottom, $childTicketsFooter = $('.sequential-tickets .continue-btn');
			$childTicketsFooter.toggleClass('footer-shadow', $childTicketsContainer[0].scrollHeight > $childTicketsContainer[0].clientHeight);
			$childTicketsContainer.on('scroll', function() {
				isScrollBarAtBottom = $(this).scrollTop() + $(this).innerHeight() >= $(this)[0].scrollHeight;
				$childTicketsFooter.toggleClass('footer-shadow', !isScrollBarAtBottom);
			});
		},

		// Populates the sidemodal when a checklist item is clicked
		setupChecklistSidepane: function(response) {
	    	var self = this;
	    	var status = {};
			var actorData = response.actor_data;
			var templateType = response.template && response.template.template.template_data.custom_data.type;
	    	var context = {
	    		"response": response,
				"workspaces": self.workspaces,
				"groups": self.onboardingRequesterGroups,
				"ws_groups": self.ws_groups,
				"singleWorkspaceMode": window.singleWorkspaceMode,
				"selected": this.selectedFieldsItems,
				"available": this.availableFieldsItems,
				"isAssetTemplate": templateType && templateType == 'asset',
				"isSoftwareTemplate": templateType && (templateType == 'software' || templateType == 'other_softwares'),
				"isOtherSoftware": templateType === 'other_softwares',
				"initiator": this.initiator,
				"isNew": !response.template
	    	};
			var $checklistItemSideModal = $('#checklist-item-sidepanel');

			var wsSpecificGroup = this.getWSGroups();

			var createOrUpdateChecklistItem = function(options) {
				privateApiAjax({
					url: API_V2_PATH + options.url,
					type: options.requestType,
					data: ItilUtil.jsonStringifyWrapper(options.params),
					success: function(response) {
						if(response.errors) {
							status = { error: true, text: Object.values(response.errors || {}).join(', ') };
						} else {
							appendChecklistItem(response);
							var isParentTemplate = false;
								isParentTemplate = response.template[response.template_id].template.parent_template_id == 1;
							if(options.isEdit && isParentTemplate) {
								status = { text: I18n.t("js_translations.employee_onboarding.tabs_text.parent_checklist_item_edit_success") };
							}else if(!options.isEdit){
								status = { text: options.successText };
							}else {
								status = { text: I18n.t("js_translations.employee_onboarding.tabs_text.child_checklist_item_edit_success") };
							}
	
							self.$checklistSideModalLink.trigger('click');
						}
					},
					error: function() {
						status = { error: true, text: self.eobStrings.tabs_text.checklist_item_error };
					},
					complete: function() {
						status.text && (status.error ? toastr.error(status.text) : toastr.success(status.text));
					}
				})
			};

			// function is invoked when associate button is clicked, selected fields or items are rendered in their respective pane in the previous model
			var associateFieldsItems = function() {
				var checkedFields = [];
				var $checklistSourceFieldsItemsPane = self.bodyContainer.find('.checklist-source-fields-items-pane');
				var $onboardingContentItem = self.bodyContainer.find('.onboarding-content-item:visible');
				var $inputChecked = $onboardingContentItem.find("input:checked:not(.selected-field)"); // Since we show the selected dynamic fields and nested fields as disabled we need to omit them
				var $unmappedDependentFields = $onboardingContentItem.find("input:not(:checked).selected-field");

				// iterate through entire fields and find the checked ones
				($inputChecked).each(function (i, input) {
					var $el = $(input).closest('.onboarding-content-item');
		            var val = $el.data("object");
		            checkedFields.push(val);
					self.insertIntoSelected(val);
					var actorId = val["value"].slice(0, -1*(val["value"].split(".").pop().length + 1));
					var key = actorData[actorId];
                    $renderEl = self.bodyContainer.find('#checklist-selected-fields');
                    self.removeFromAvailable(self.availableFieldsItems.fields[key], val["value"]);
		        });

                if (checkedFields.length) {
					self.renderSelectedFieldsItems(checkedFields, true);
				}

				// When the selected nested fields are unchecked we need to remove them from the selected fields
				// We transition to the selected fields list and then click on the remove button programmatically
				$unmappedDependentFields.each(function (i, input) {
					var $delEl = $(input).closest('.onboarding-content-item');
					var deletingValue = $delEl.data("object");
					var $checkedFieldsContainer = self.bodyContainer.find('#checklist-selected-fields');
					var $itemTobeRemoved = $checkedFieldsContainer.find('.onboarding-content-item[data-item-value="'+deletingValue.value+'"]');
					$itemTobeRemoved.find('.remove-item').trigger('click');
				});

		        $checklistSourceFieldsItemsPane.find('.back').trigger('click'); // auto navigate back after current association
			};

			var returnToPreviousSection = function() {
				var $checklistSidePane = self.bodyContainer.find('.checklist-item-pane');
				var $checklistSourceFieldsItemsPane = self.bodyContainer.find('.checklist-source-fields-items-pane');
				var direc = ItilUtil.isRTL ? "left" : "right";
				$checklistSourceFieldsItemsPane.find('#checklist-item-associate').addClass('disabled');
				$checklistSourceFieldsItemsPane.find('.footer-sideModal').fadeOut(150);
				$checklistSourceFieldsItemsPane.hide('slide',{direction: direc}, 250,function(){
                    $(this).hide();
					$checklistSidePane.show();
					$('#checklist-item-sidepanel .modal-footer').show();
				});
			};
			
			// Disable 'Associate' button when there are no checked fields or items
			var sideModalCheckboxSelector = '.checklist-source-fields-items-pane .sideModal-content .fields-items-wrapper input[type="checkbox"]';
			self.bodyContainer
				.on(self.nsEvents.change, sideModalCheckboxSelector, function(){
					var $fieldItemsWrapper = $(this).closest('.fields-items-wrapper');
					var checkedCount = $fieldItemsWrapper.find('input[type="checkbox"]:checked:not(.selected-field)').length; // Check for only which are selected and omit the already selected dynanmic field section
					var $unmappedDependentFields = $fieldItemsWrapper.find("input:not(:checked).selected-field"); // Since we can also de-associate the nested fields we need to omit them
					var associateBtn = $(sideModalCheckboxSelector).closest('.checklist-source-fields-items-pane').find('#checklist-item-associate');
                    associateBtn.toggleClass('disabled', checkedCount === 0 && $unmappedDependentFields.length === 0);
				});
			
			// This method is called when the Add fields button is clicked to render the fields to be mapped
			var renderAssociateFieldsItemsSection = function(data) {
				var $el = self.bodyContainer.find('.checklist-source-fields-items-pane .sideModal-content');
				// This translation map is used to denote the asset/software & common fields section title.
				// We leverage the key sent from the backend to map the respective translation key
				var translationKeyMap = {
					'asset': 'js_translations.employee_offboarding.asset_fields',
					'asset_common': 'js_translations.employee_offboarding.asset_common_fields',
					'software': 'js_translations.employee_offboarding.software_fields',
					'software_common': 'js_translations.employee_offboarding.software_common_fields'
				}
				new HBSComponent({
					el : $el,
					compiledTemplateFn: self.templates.checklistSourceFieldsItemsTemplate,
					data: {
						data: data,
						translationKeyMap: translationKeyMap
					}
				});	
			};

			var populateSourceFieldsItems = function(e) {
				e.preventDefault();
				var $checklistSidePane = self.bodyContainer.find('.checklist-item-pane');
				var $checklistSourceFieldsItemsPane =self.bodyContainer.find('.checklist-source-fields-items-pane');

				// Changing the titles of the source pane respective to field
                var $childTicketTitle = $checklistSourceFieldsItemsPane.find('.childTicket-title');
                $childTicketTitle.text(self.eobStrings.tabs_text.associate_fields_title);

                renderAssociateFieldsItemsSection(self.availableFieldsItems.fields);
				if(self.hasSectionField) {
					$('#dynamic-field-info-banner').fsBanner({
						content: I18n.t('js_translations.employee_onboarding.ticket_dynamic_field_info'),
						canClose: true,
						timeout: false,
						type: 'info'
					});	
				}
				$checklistSidePane.hide();
				$('#checklist-item-sidepanel .modal-footer').hide();
				$checklistSourceFieldsItemsPane.show('slide',{ direction: (ItilUtil.isRTL ? "left" : "right") }, 250, function slideComplete(){
					$(this).find('.footer-sideModal').show();
                    $(this).show();
					$(this).find('.fields-items-wrapper').trigger(self.nsEvents.scroll).animate({ scrollTop: 90 }, 2000);
					
					// Accordion interaction
					jQuery('.stake-holder-accordion').on('click', function() {
						//find the nearest .stake-holder-section and hide the .fields-item-group-wrapper in it
						$(this).closest('.stake-holder-section').find('.fields-item-group-wrapper').slideToggle(200);
						$(this).toggleClass('active');
					});
				});
			};

	    	var validateTitle = function() {
				var $ticketSubject = self.bodyContainer.find('#checklistItemName');
				var $tktSubErrorLabel = self.bodyContainer.find('#checklist_item_name_error');
				var hasValue = $ticketSubject.val().trim().length;
				var isInValidSub = !hasValue;
				$tktSubErrorLabel.text(I18n.t("js_translations.employee_onboarding.tabs_text.checklist_item_sidemodal.validation_error_label"));
				if(hasValue && hasValue > 150) {
					isInValidSub = true;
					$tktSubErrorLabel.text(I18n.t("js_translations.warning.maxlength_restriction", { maxlength: 150 }));
				}
                $tktSubErrorLabel.toggleClass('display-block', isInValidSub);
                $ticketSubject.toggleClass('input-error', isInValidSub);
				return !isInValidSub;
			};

			var isValidChildTicket = function(predecessorTicketId) {
				var isValidTicketSubject = validateTitle();
					// restict adding predecessor ticket to a child ticket when the hierarchical level of the ticket reached 25 level
					// Ex hierarchical level: 1->2 2->3 ... 24->25
					var heirarchyLevel = $('.tab-pane.sequential-tickets #child-tickets-container').find('#child-ticket-'+predecessorTicketId).parents('.ticket-wrapper[id^="child-ticket-"]').length;
					var isHeirarchyLevelReached = heirarchyLevel >= 24;
					$('#selected-predecessor-ticket .onboarding-content-item').toggleClass('heirarchy-level-reached', isHeirarchyLevelReached);
					return !isHeirarchyLevelReached && isValidTicketSubject;

			}

			var appendChecklistItem = function(response) {
				if(response.template[response.template_id].template.parent_template_id != 1) {
					var hierarchicalTickets = self.createHierarchicalTickets(response.template, response.ticket_heirarchy);
					$('#child-tickets-container').empty();
					self.renderChildTickets(hierarchicalTickets, '#child-tickets-container');
				} else {
					var updatedTemplate;
						updatedTemplate = response.template[response.template_id];
					var itemId = updatedTemplate.template.id;
					var $checklistItem = self.container.find('#checklist-item-' + itemId);
					var $parentItem = self.container.find('#checklist-items');
					var currentWsId = updatedTemplate.template.template_data.custom_data.workspace_id || self.primaryWorkspaceId;
					var context = {
						"template": updatedTemplate.template,
						"group": self.getOnboardingRequesterGroups(),
						"wsGroups": self.getWSGroups(),
						"currentWsId": currentWsId
					};
					if (context.template.parent_template_id == 1) { //check if parent ticket
						var checklistItemHTML = self.templates.checklistItemsTemplate({template: context.template, group: context.group, isUpdate: true, wsGroups: context.wsGroups, currentWsId: context.currentWsId, isModernUI: this.isModernUI});
					}
					else {
						var checklistItemHTML = self.partials.checklistItemTemplatePartial(context);
					}
					($checklistItem.length > 0)
						? $checklistItem.replaceWith(checklistItemHTML) 										            /* mode : edit */
						: $parentItem.append(checklistItemHTML);  												            /* mode : add */	
				}
			};

			// This method is called when the save is called from the ticket side pane modal
			var saveCheckListItem  = function() {
				var selectedFieldData = [];
				var selectedAssetData = [];
				var selectedSoftwareData = [];
				_(self.selectedFieldsItems["fields"]).each(function(field) {
					if (field['is_asset_common_field'] || field['is_asset_field']) {
						selectedAssetData.push(field["value"]);
					} else if (field['is_software_common_field'] || field['is_software_field']) {
						selectedSoftwareData.push(field["value"]);
					} else {
						selectedFieldData.push(field["value"]); 
					}
				});
				var templateType = response.template && response.template.template.template_data.custom_data.type;

    			var params = {
    				'template': {
    					'name': self.itemSidePane.getTitle(),
    					'template_data': {
		    				'custom_data' : {
								'subject' : self.itemSidePane.getTitle(),
								'group_id': self.itemSidePane.getGroup(),
								'workspace_id': self.itemSidePane.getWorkspace()
							},
	    					'field_data': selectedFieldData,
							'asset_data': selectedAssetData,
							'software_data': selectedSoftwareData,
							'status': self.itemSidePane.getStatus()
		    			}
    				}
    			};

				if(templateType) {
					var customData = params.template.template_data.custom_data;
					customData['type'] = templateType;
					customData['deletable'] = false;
					if(templateType == 'asset') {
						customData['managed_by_groups'] = self.itemSidePane.getManageGroupOption();
						customData['assign_groups'] = self.itemSidePane.getWsGroupData();
					}
				}

				var predecessorTicketId;
				if($('.checklist-item-pane .sideModal-content').data('parent-template-id') != 1) {
					predecessorTicketId = self.itemSidePane.getPrecessorTicket();
					$.extend(params.template, {'parent_template_id': self.itemSidePane.getPrecessorTicket()})
				}
    			var templateId = self.itemSidePane.getTemplateId();

	    		if(isValidChildTicket(predecessorTicketId)) {
	    			var url;
	    			if(templateId) {
	    				url = ItilUtil.format(self.urls.updateCheckListItemPath, [templateId]);
	    				createOrUpdateChecklistItem({ url : url, requestType: 'PUT', params: params, isEdit: true });
	    			} else {
	    				url = self.urls.createCheckListItemPath;
	    				createOrUpdateChecklistItem({
							url: url,
							requestType: 'POST',
							params: params,
							successText: I18n.t("js_translations.employee_onboarding.tabs_text.child_checklist_item_create_success"),
	    					isEdit: false
	    				});
	    			}
	    		}
    		};

			var getOpenOrPendingStatus = function(sla) {
				return response.form_config.ticket_statuses.find(function(status){ return status.value == sla })
			}

			var onPredecessorTicketSelect = function() {
				var pendingStatus = getOpenOrPendingStatus(3),
					selectedTicketId = Number($('#predecessor-ticket-dropdown').val()),
					selectedTicket = response.predecessor_tickets.find(function(ticket) { return ticket.id == selectedTicketId }),
					$selectedPredecessorTicketElm = $('#selected-predecessor-ticket'),
					$checklistItemStatus = $('#checklistItemStatus');
				$selectedPredecessorTicketElm.find('#ticket-subject').text(selectedTicket.name);
				if(selectedTicket.group_id) {
					var groups = self.getOnboardingRequesterGroups();
					var assignedGroup = groups[selectedTicket.group_id];
					$selectedPredecessorTicketElm.find('#ticket-group').text(unescapeHtml(assignedGroup.name));
				} else {
					$selectedPredecessorTicketElm.find('#ticket-group').text(I18n.t('js_translations.employee_onboarding.none'));
				}
				if(!$checklistItemStatus.hasClass('prevent-autofill')) {
					$checklistItemStatus.select2('val', pendingStatus.value).trigger('change', 'PROGMATIC_CHANGE');
				} else {
					handleTicketSlaWarningsAndStatusInfo();
				}
				$checklistItemSideModal.find('.status-info, #workflow-info, #selected-predecessor-ticket').removeClass('hide');
				$checklistItemSideModal.find('#predecessor-ticket-dropdown-container').addClass('hide');
			}

			var onTicketStatusSelect = function(e, param) {
				handleTicketSlaWarningsAndStatusInfo();
				if(!param) {
					$('#checklistItemStatus').addClass('prevent-autofill');
				}
			}

			var selectedTicketStatus = function() {
				var selectedTicketStatusId = Number($('#checklistItemStatus').val());
				return response.form_config.ticket_statuses.find(function(status){ return status.value == selectedTicketStatusId });
			}

			var handleTicketSlaWarningsAndStatusInfo = function() {
				var selectedStatus = selectedTicketStatus();
				if($('#predecessor-ticket-dropdown').val()) {
					$checklistItemSideModal.find('.ticket-sla-warning').toggleClass('hide', !selectedStatus.sla);
					$checklistItemSideModal.find('#ts-sla-off-info').addClass('hide');
				} else {
					$checklistItemSideModal.find('.ticket-sla-warning').addClass('hide');
					$checklistItemSideModal.find('#ts-sla-off-info').toggleClass('hide', selectedStatus.sla);
				}
			}

			var onPredecessorTicketRemove = function() {
				$checklistItemSideModal.find('#select-ticket, #selected-predecessor-ticket, .status-info, #workflow-info').toggleClass('hide');
				$checklistItemSideModal.find('.onboarding-content-item').removeClass('heirarchy-level-reached');
				$checklistItemSideModal.find('#predecessor-ticket-dropdown').select2('val', '');
				handleTicketSlaWarningsAndStatusInfo();
			}

			var setTicketStatusValue = function() {
				if(response.current_status) {
					$checklistItemSideModal.find('#checklistItemStatus').select2('val', response.current_status).trigger("change");
				}
			}

			var onManageGroupSelect = function() {
				$(this)
				.closest('.mg-option')
				.addClass('selected')
				.siblings('.mg-option')
				.removeClass('selected');
				var isManagedGroup = $(this).val() == 'auto_select';
				self.bodyContainer.find('.managed-group-info, .managed-group-label').toggleClass('hide', !isManagedGroup);
				self.bodyContainer.find('.manual-group-info,  .manual-group-label').toggleClass('hide', isManagedGroup);
			}

			var getSelectedWsIds = function() {
				var selectedWsIds = [];
				$checklistItemSideModal.find('#ws-groups-mapper').find('select.checklistItem-workspaces').each(function(i, select){
					selectedWsIds.push(Number(jQuery(select).val()));
				});
				return selectedWsIds;
			}

			var handleAddWsBtn = function() {
				var iisAllWsSelected = context.workspaces.length === $checklistItemSideModal.find('#ws-groups-mapper li').length;
				$checklistItemSideModal.find('#add-workspace-btn').toggleClass('disabled', iisAllWsSelected);
			}

			var onAddWorkspaceGroupMap = function() {
				var selectedWsIds = getSelectedWsIds();
				var $wsGroupsMapper = $checklistItemSideModal.find('#ws-groups-mapper');
				var count = Number($wsGroupsMapper.find('li:last-child').data('count') || 0) + 1;
				var remainingUnSelectedWs = context.workspaces.filter(function(ws){ return !selectedWsIds.includes(ws.display_id); })
				var options = {
					groups: wsSpecificGroup[remainingUnSelectedWs[0].display_id],
					workspaces: remainingUnSelectedWs,
					count: count
				};

				var groupsMapper = self.partials.mapWorkspaceGroupsTemplatePartial(options);
				$checklistItemSideModal.find('#ws-groups-mapper').append(groupsMapper);
				$checklistItemSideModal.find('.ticket-group-'+count).select2();
				ItilUtil.redefineWsSelect2('.ticket-ws-'+count);

				var unselectedWs = [], selectedOtherWsOptions = [];
				jQuery('.ticket-ws-'+count)
					.on('change', function(e, param) {
						var $li = jQuery(e.target).closest('li');
						$li.data('isWsOptionDirty', true);
						wsGroup = wsSpecificGroup[Number(jQuery(e.target).val())] || {};
						var group;
						var optionsFragment = new DocumentFragment();
						Object.keys(wsGroup).forEach(function(groupId){
							group = wsGroup[groupId];
							optionsFragment.append(new Option(group.name, group.id));
						});
						$li.find('select.checklistItem-groups').html(optionsFragment).trigger('change');
					})
					.on('select2-opening', function(e) {
						var $li = jQuery(e.target).closest('li');
							if($li.data('isWsOptionDirty')) {
								selectedOtherWsOptions = [];
								$checklistItemSideModal.find('#ws-groups-mapper').find('select.checklistItem-workspaces').each(function(i, select){
									var $select = jQuery(select);
									if(!$select.hasClass('ticket-ws-'+$li.data('count'))) {
										selectedOtherWsOptions.push(Number(jQuery(select).val()));
									}
								});
								unselectedWs = context.workspaces.filter(function(ws){ return !selectedOtherWsOptions.includes(ws.display_id); })
								jQuery('select.ticket-ws-'+count).html(HBSUtils.getTemplate('workspace/ws_dropdown_options')({choices: unselectedWs}));
								jQuery('select.ticket-ws-'+count).select2('val', jQuery(e.target).select2('data').id);
								$li.data('isWsOptionDirty', false);
							}
					});
				handleAddWsBtn();
				$wsGroupsMapper.find('li').data('isWsOptionDirty', true);
			}

			var onWorkspaceGroupRemove = function() {
				var $wsGroupsMapper = $checklistItemSideModal.find('#ws-groups-mapper');
				$(this).closest('li').remove();
				$wsGroupsMapper.find('li').data('isWsOptionDirty', true);
				handleAddWsBtn();
			}

    		// Initialises checklist sidepane hbs
	    	this.itemSidePane = new OnboardingCheckListSidePane({
	    		el 	 : "#checklist-item-sidepanel",
	    		data : context,
	    		compiledTemplateFn : this.templates.checklistItemSideModalTemplate,
	    		saveCheckListItem  : saveCheckListItem,
	    		validateTitle : validateTitle,
				openChecklistFieldsOrItemsSidePane : populateSourceFieldsItems,
				returnToPreviousSection : returnToPreviousSection,
				associateFieldsItems : associateFieldsItems,
				onPredecessorTicketSelect: onPredecessorTicketSelect,
				onTicketStatusSelect: onTicketStatusSelect,
				onPredecessorTicketRemove: onPredecessorTicketRemove,
				onManageGroupSelect: onManageGroupSelect,
				onAddWorkspaceGroupMap: onAddWorkspaceGroupMap,
				onWorkspaceGroupRemove: onWorkspaceGroupRemove
	    	});

			if((response.template && response.template.template.parent_template_id != 1) || !response.template) {
				$checklistItemSideModal.find('#workflow-info').fsBanner({
					content: I18n.t("js_translations.employee_onboarding.tabs_text.checklist_item_sidemodal.pass_info_from_predecessor_ticket") 
							+ '<a href="https://support.freshservice.com/en/support/solutions/articles/50000003959" rel="noreferrer noopener" target="_blank">'+I18n.t('js_translations.common.know_more')+'.'+'</a>',
					canClose: true,
					timeout: false,
					type: 'info',
				});
				$checklistItemSideModal.find('#ts-sla-off-info').fsBanner({
					content: I18n.t('js_translations.employee_onboarding.tabs_text.checklist_item_sidemodal.sla_off_warning'),
					canClose: true,
					timeout: false,
					type: 'info',
				});
			}
			setTicketStatusValue();
	    	$checklistItemSideModal
				.off(self.nsEvents.click,'.checklist-source-fields-items-pane .onboarding-content-item')
				.on(self.nsEvents.click,'.checklist-source-fields-items-pane .onboarding-content-item', function(e) {	
	    			var $checkbox = $(this).find('input[type="checkbox"]');
	    			if(e.target != $checkbox[0]) {
		    			$checkbox.prop("checked", !$checkbox.prop("checked"));
		    			$checkbox.trigger(self.nsEvents.change);
	    			}
	    		});
				
			$checklistItemSideModal.find('.workspaces select').change(function(e) {
				e.preventDefault();
				var workspace_id = $(this).val();
				var groups = self.ws_groups[workspace_id] || [];
				var groupsEle = $checklistItemSideModal.find('.groups select');
				groupsEle.select2('val', '');
				setupGroupsDropdownChoices(groups);
			});

			var assignGroups = response.template && response.template.template.template_data.custom_data.assign_groups;
			if(assignGroups) {
				Object.keys(assignGroups).forEach(function(wsId){
					$checklistItemSideModal.find('#add-workspace-btn').click();
					var $addedWSGroup = $checklistItemSideModal.find('#ws-groups-mapper li:last-child');
					$addedWSGroup.find('select.checklistItem-workspaces').select2('val', wsId).trigger('change');
					$addedWSGroup.find('select.checklistItem-groups').select2('val', assignGroups[wsId]);
				});
			}

		},

		/**
		 * Check for onboarding request
		 * if its in progress prevent these following operation
		 * 1. Delete an actor
		 * 2. Add a new actor
		 */
		checkForOffboardingRequest: function(isRetriveAssetStep) {
			if(this.EofApi.waiting_requests) {
				toastr.error(this.eofStrings.toaster[ isRetriveAssetStep ? 'complete_eob_request_error' : 'in_progress_error' ]);
			}
			return this.EofApi.waiting_requests;
		},

	}; //-- end of prototype



	/**
	* Component : Onboarding Sticky Header
	* @constructor
	*/
	function OnboardingStickyHeader(options) {
		HBSComponent.apply(this, arguments);
		window.sticky = new SetupSticky();
	}
	ItilUtil.inherits(OnboardingStickyHeader, HBSComponent);


	function setupGroupsDropdownChoices(groups, ignoreEmptyOption) {
		var groupEle = jQuery('#checklist-item-sidepanel').find('.groups select');
		groupEle.find('option').remove();
		if(!ignoreEmptyOption) {
			groupEle.append(new Option('...', ''));
			groupEle.select2('val', '');
		}
		groups.each(function(group) {
			groupEle.append(new Option(group['name'], group['id']));
		});
	}

	/**
	 * Component : OnboardingChecklistItemsList (for rendering all the checklist items)
	 * @constructor
	 */
	function OnboardingChecklistItemsList(options) {
		HBSComponent.apply(this, arguments);
		// This method gets called again when we visit the tickets tab if the stakeholder configuration is changed (checkboxes for assets/sw autodetection)
		// So we need to unbind the events before binding them again
		this.$el.off('click');

		this.$el.on('click','.remove-checklist-item', options.onDelete);

		this.$el.on('click','.edit-checklist-item', options.onShow);

		this.$el.on('click','.create-checklist-item', options.onCreate);
	}
	ItilUtil.inherits(OnboardingChecklistItemsList, HBSComponent);

	/**
	 * Component : Onboarding Sticky Header
	 * @constructor
	 */
	function OnboardingStickyHeader(options) {
		HBSComponent.apply(this, arguments);
		window.sticky = new SetupSticky();
	}
	ItilUtil.inherits(OnboardingStickyHeader, HBSComponent);

	/**
	 * Component : OnboardingCheckListSidePane
	 *
	 * options: {Object} - a particular checklist item details (opens the side pane when a particular checklist item is
	 * clicked or create child ticket is clicked)
	 * @constructor
	 */
	function OnboardingCheckListSidePane(options){
		var self = this;
		HBSComponent.apply(this, arguments);
		var template = options.data.response.template,
			$checklistItemStatus = this.$el.find('#checklistItemStatus'),
			$predecessorTicketDropdown = this.$el.find('#predecessor-ticket-dropdown');

		var custom_data = template && template.template.template_data.custom_data;
		this.$el.find('.checklistItem-workspaces').select2();
		this.$el.find('.checklistItem-groups').select2();
		if(!window.singleWorkspaceMode && custom_data){
			var primary_workspace_id = options.data.workspaces[0].display_id;
			var workspace_id = custom_data.workspace_id;
			var group_id = custom_data.group_id;
			
			if (_.find(options.data.workspaces, function(obj) { return obj.display_id == workspace_id } ) == undefined) {
				workspace_id = primary_workspace_id;
				group_id = '';
			}

			this.$el.find('.checklistItem-workspaces').select2('val', workspace_id).trigger('change');
			var groups = options.data.ws_groups[workspace_id] || [];
			setupGroupsDropdownChoices(groups);
			this.$el.find('.checklistItem-groups').select2('val', group_id);
		} else {
			var groups = options.data.ws_groups[options.data.workspaces[0].display_id] || [];
			var group_id = custom_data && custom_data.group_id;
			var isAssetTicket = custom_data && custom_data.type == 'asset';
			setupGroupsDropdownChoices(groups, isAssetTicket);
			if (group_id || isAssetTicket) {
				this.$el.find('.checklistItem-groups').select2('val', group_id ? group_id : groups[0].id);
			}
		}

		$checklistItemStatus.select2({minimumResultsForSearch: -1});

		this.$el.find('#checklist-item-associate')
			.off('click', options.associateFieldsItems)
			.on('click', options.associateFieldsItems);

		this.$el.find('.back')
			.off('click', options.returnToPreviousSection)
			.on('click', options.returnToPreviousSection);

		this.$el.find('.checklist-associate-fields-items')
			.off('click', options.openChecklistFieldsOrItemsSidePane)
			.on('click', options.openChecklistFieldsOrItemsSidePane);

		this.$el.find('#checklistItemName')
			.off('keyup', options.validateTitle)
			.on('keyup', options.validateTitle);
			
		this.$el.find('.link_placeholder')
			.off('click')
			.on('click', function(e) {
				e.preventDefault();
				var $inputElm = self.$el.find('.ticket-subject input');
				var inputLen = $inputElm.val().length;
				$inputElm.trigger('focus')
				$inputElm[0].setSelectionRange(inputLen, inputLen);
			})
		$checklistItemStatus
			.off('change')
			.on('change', options.onTicketStatusSelect);
		$predecessorTicketDropdown
			.off('change')
			.on('change', options.onPredecessorTicketSelect);
		this.$el.find('#select-ticket')
			.off('click')
			.on('click', function() {
				$('#select-ticket, #predecessor-ticket-dropdown-container').toggleClass('hide');
				$predecessorTicketDropdown.select2('open');
			});
		this.$el.find('#remove-predecessor-ticket')
			.off('click')
			.on('click', options.onPredecessorTicketRemove);
		$predecessorTicketDropdown.select2();
		if(template && template.template.parent_template_id && template.template.parent_template_id != 1) {
			$predecessorTicketDropdown.select2('val', template.template.parent_template_id).trigger('change');
		}

		jQuery('body').off('click', '#checklist-item-sidepanel-submit');
		jQuery('body').on('click', '#checklist-item-sidepanel-submit', options.saveCheckListItem)

		jQuery('.link_placeholder').on('click', function(){
			jQuery('#place-dialog').show();
			jQuery('body').find('#place-dialog').draggable({
				cancel : '.placeholder-list',
				appendTo: 'body'
			});
		});

		this.$el.find('input[name="ticket_group"]')
			.off('click', options.onManageGroupSelect)
			.on('click', options.onManageGroupSelect);
		
		this.$el.find('#add-workspace-btn')
			.off('click', options.onAddWorkspaceGroupMap)
			.on('click', options.onAddWorkspaceGroupMap);

		jQuery('body').off('click', '#ws-groups-mapper .ficon-minus-o');
		jQuery('body').on('click', '#ws-groups-mapper .ficon-minus-o', options.onWorkspaceGroupRemove)

		this.getTemplateId = function() {
			var templateId = template && template.template.id;
			if(templateId) { return template.template.id; }
		};
		this.getTitle = function() { return self.$el.find('#checklistItemName').val(); };
		this.getGroup = function() { return self.$el.find('#checklistItemGroup').val(); }
		this.getStatus = function() { return self.$el.find('#checklistItemStatus').val(); }
		this.getWorkspace = function() { return self.$el.find('#checklistItemWorkspace').val(); };
		this.getPrecessorTicket = function() { return Number(self.$el.find('#predecessor-ticket-dropdown').val()); }
		this.getWsGroupData = function() {
			var mappedGroups = {};
			self.$el.find('#ws-groups-mapper li').each(function(i, li){
				var ws = $(li).find('select.checklistItem-workspaces').val();
				var group = $(li).find('select.checklistItem-groups').val();
				mappedGroups[ws] = group;
			});
			return mappedGroups;
		};
		this.getManageGroupOption = function() {
			return self.$el.find('#auto-select').is(':checked');
		}
	}
	ItilUtil.inherits(OnboardingCheckListSidePane, HBSComponent);

	/**
	 * FieldItemTemplate
	 * @constructor
	 */
	function FieldItemTemplate(options) {
		HBSComponent.apply(this, arguments);
	}
	ItilUtil.inherits(FieldItemTemplate, HBSComponent);

	jQuery(document).ready(function($) {
		//placeholder
		jQuery('body').on('click', '#placeholder-list-1 button, .placeholder-list a.ph-btn', function (ev) {
			preventDefault(ev);
			if (jQuery(this).parent().hasClass('ph-more-less')) {
				return false;
			}
			if (active_email_body) {
				var placeHolderText = jQuery(this).data("placeholder");
				if (active_email_body.hasClass("desc_info") || active_email_body.hasClass("ca_content_body")) {
					active_email_body.data('redactor').insertOnCursorPosition('inserthtml', placeHolderText);
				} else if (active_email_body.hasClass("paragraph-redactor")) {
					active_email_body.data('redactor').insertOnCursorPosition('inserthtml', placeHolderText);
				} else {
					insertTextAtCursor(active_email_body.get(0), placeHolderText);
				}
				var editor = active_email_body.data("CodeMirrorInstance");
				if (editor) {
					editor.replaceRange(placeHolderText, editor.getCursor());
				}
			}
		});
		jQuery('body').on('click', '#placeholder_close', function () {
			jQuery('#place-dialog').hide();
		});
	});

})(window.jQuery);
