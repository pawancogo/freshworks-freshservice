
/**
 * MODULE : NEW EMPLOYEE ONBOARDING
 *
 * @author: Vignesh Kumar <vignesh.kumar@freshworks.com>
 */

!(function($){

    /**
	 * EmployeeOnboarding Class
	 *
     * @param options {Object}
     * @constructor
     */
	window.EmployeeOnboarding = function(options) {

		this.eventNamespace = "EMP_ONBRDNG";
		this.strings        = I18n.t("js_translations.employee_onboarding");

		this.templates		= HBSUtils.getSuffixedTemplates('employee_onboarding'); // Templates with name camel-cased and suffixed with 'Template'
		this.partials 		= HBSUtils.getSuffixedPartials('employee_onboarding');  // Partials with name camel-cased and suffixed with 'Partial'

		this.initData = {
			"1" : options.initData || {} 											// backend can send whose init data is this ?. defaulting to actor='1'
		};

		// Checklist item sidepanel
		this.sidepanel = new sideModal();

		// constants
        this.INITIATOR          = options.INITIATOR
		this.ACTORS 			= options.ACTORS || {};
		this.ACTORS_BY_TOKEN 	= options.ACTORS_BY_TOKEN || {};
		this.ACTORS_BY_KEY 		= options.ACTORS_BY_KEY || {};

		this.custom_field_type_map 		   = options.custom_field_type_map;
		this.custom_field_type_map_inverse = options.custom_field_type_map_inverse;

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

        // contains form data of all actors, (updated on each actor tab click) (grouped by actor)
		this.customFormData   = {};
		this.activationStatus = options.activation_status;
		this.serviceCatalogEnabled = options.service_catalog_enabled;
		this.mspEnabled = options.msp_enabled;

		// Temporary store used to track items selected across categories, in the 'Add items' modal (grouped by actor)
        this.tempItemsStore = {};
		// DOM variables
		this.$bodyContainer		 = $('body.employee_onboarding');
		this.$container			 = $('#admin-employee-onboarding-page');

		// Tab 1 dom view element
		this.$stepsTabs			 = this.$container.find("ul#onboarding-tabs");
		this.$setupStakeholders  = this.$container.find(".tab-content #setup-stakeholders");
		this.$rolesTabs          = this.$setupStakeholders.find('.roles-tabs');
		this.$actorTab 			 = this.$setupStakeholders.find('li.actor-tab');
		this.$formContentTab     = this.$setupStakeholders.find('.roles-tab-content');
		this.$actorListView      = this.$setupStakeholders.find('#setup_form_actor_list');
		this.$initiatorGroupForm = this.$setupStakeholders.find('#initiator-group-form');
		this.$initiatorGroups	 = this.$initiatorGroupForm.find('#initiator-groups');
		this.$emailConfigView 	 = this.$setupStakeholders.find('#email-config');
		this.$emailSubject       = this.$emailConfigView.find(".notif_form .subject_div #email_subject_1");
		this.$emailRemInterval   = this.$emailConfigView.find('#reminder-interval');
		this.$emailRemCheckbox   = this.$emailConfigView.find('#reminder-checkbox');
		this.$fromEmail          = this.$emailConfigView.find('#from_email');
		this.$emailRemError      = this.$emailConfigView.find('#reminder-error');
		this.$emailConfigView.find('#description_default').redactor(); // Email Message - Redactor Editor
		this.$multiSelectOpsGroup, this.$dropdownOptionsContainer, this.$selectedValuesContainer;
		// Tab 2
		this.$checkListItems = $('.employee_onboarding #create-checklist');
		this.$checklistSideModalLink  = this.$container.find('#checklist-item-sidepanel-link');
		// Session store keys
		this._storeKeys = {
			prevActiveActorTab : 'prev_active_actor_tab_id'
		};

		var baseActors = this.strings.base_actors;
		this.defaultStakeholderName = [baseActors.hr, baseActors.reporting_manager, baseActors.employee];
		this.actorIcons = ['/assets/itil/eob/hr.svg','/assets/itil/eob/manager.svg','/assets/itil/eob/team_lead.svg'];
		this.actorTabContentAjaxRequest = null;
		this.isModernUI = window.mode === 'modern-ui';

		var self = this;

        // Namespaced events
        this.nsEvents = {};
        [ 'click', 'keyup', 'scroll', 'change' ].each(function(e){ self.nsEvents[e] = (e + '.' + self.eventNamespace); });

		// Employee Onboarding Requester Groups
		this.onboardingRequesterGroups = null;
		this.workspaces = null;
		this.ws_groups = null;

		this.urls = {
		    solutionArticleLink     : "https://support.freshservice.com/support/solutions/articles/239003-employee-onboarding-in-freshservice",
            toggleFeature           : "/admin/employee_onboarding/toggle",      // enable/disable feature
			getCheckListItemsPath   : '/admin/onboarding_templates',			// list all the checklist items onload
			deleteCheckListItemPath : '/admin/onboarding_templates/{0}',		// delete the checklist item in-place
			editCheckListItemPath   : '/admin/onboarding_templates/{0}/edit',	// opens the side modal for editing
			newCheckListItemPath    : '/admin/onboarding_templates/new',		// opens the side modal for creating
			createCheckListItemPath : '/admin/onboarding_templates',			// create child ticket
			updateCheckListItemPath : '/admin/onboarding_templates/{0}'			// save checklist item properties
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

		// Checklist items sidepane - Separate temporary stores for both selected & available, fields & items
	    this.selectedFieldsItems = {};  // format : { 'fields' : [ {} ],         'items': [ {} ] }
	    this.availableFieldsItems = {}; // format : { 'fields' : { 'HR': [{}] }, 'items': { 'Hardware Provisioning': [{}] } }

		this.hasSectionField = false; // flag used in create tickets tab at add fields list, to show banner when any of the stakeholder has dynamic fields.
		this.mandateItemsCheckExclusionList = [ 3 ];
		
		this.form_builder_name = 'generic' //Common form for all stackholders

		this.selectedActorInfo = {};
		this.maxNumberOfActor = 3;
		this.totalActor = 1;
		this.actorFormHeaderText = {
			initiator: {
				title: this.strings.wizard.initiator.form_header,
				subTitle:  this.strings.wizard.initiator.form_desc
			},
			other: {
				title: this.strings.wizard.stakeholder.form_header,
				subTitle: this.strings.wizard.stakeholder.form_desc,
				form_title: this.strings.wizard.stakeholder.form_title
			}
		}
		this.visibleFields = [];
		this.stakeholderFormFields = [];
		this.primaryWorkspaceId = options.primary_workspace_id;
	};

	EmployeeOnboarding.prototype = {

		init: function() {
			this.detachEvents();
			this.setUpIndex();
			this.attachEvents();
		},

		setUpIndex: function() {
			this.setupLandingStep();
		},

		/**
		 * Array.prototype.findIndex Polyfill for old browsers.
		 */
		findIndex: function(array, predicate, context) {
			for (var i = 0; i < array.length; i++) {
				if (predicate.call(context, array[i])) return i;
			}
			return -1;
		},

		/**
		 * @param viewName: String
		 */
		toggleView: function (viewName) {
			this.$rolesTabs
				.add(this.$formContentTab)
				.add(this.$actorListView)
				.add(this.$emailConfigView)
				.addClass('hide');
			viewName && this[viewName].removeClass('hide');
		},

		getErrorMessage: function(err) {
			var responseText = JSON.parse(err.responseText);
			if (responseText.errors && responseText.errors.length > 0) {
				var errorObj = responseText.errors[0];
				if (errorObj.duplicate_field_name && errorObj.duplicate_field_name.length > 0) {
					return errorObj.duplicate_field_name[0];
				}
				return errorObj.message || errorObj;
			}
			return responseText.message;
		},

		setupStakeholderTabContent: function(actorList) {
			var self = this;
			var $stakeholderList = this.$stepsTabs.find('.inner-nav-tabs').html('');
			self.$actorTab.each(function(index) {
				var $this = $(this),
					actorId = actorList[index] && actorList[index].id,
					actorName = actorList[index] && actorList[index].name;

				if(actorName) {
					self.defaultStakeholderName.forEach(function(name, i) {
						if(name.toLowerCase() === actorName.toLowerCase()) {
							self.defaultStakeholderName[i] = self.defaultStakeholderName[index]; 
						}
					})
				}
					
				$this.find('span.name').text(actorName || self.defaultStakeholderName[index]);
				$this.toggleClass('disabled', !!actorId);
				actorId ? $this.attr('id', actorId) : $this.removeAttr('id');
				actorId && $stakeholderList.append('<li id="'+ actorId +'"><div>'+actorName+'</div></li>');
			});
			//Set this text if there is at least one actor
			this.$rolesTabs.find('.container-title').text(I18n.t('js_translations.employee_onboarding.wizard.stakeholder.who'));
		},

		constructActorJson: function(actorList) {
			var self = this;
			this.totalActor = actorList.length; //set total number of actor
			var constructedJson = {
				initiatorActor: undefined,
				otherActor: [],
				shouldShowAddActorBtn: actorList.length < this.maxNumberOfActor,
			};
			
			actorList.forEach(function(actor, index) {
				if(actor.id ===  1) { //Actor with id 1 is initiator
					constructedJson['initiatorActor'] = actor;
				} else {
					constructedJson['otherActor'].push(actor);
				}
				actor.iconPath = self.actorIcons[index];
			});
			return constructedJson;
		},
		setupGroups: function(EOB){
			// FIlls options, selected values, and reflect changes  made in EOB object.
			var self = this;
			// this will be removed once the backend API is updated to send the groups in the required format
			EOB.groups.agent = EOB.groups.agent.map(function(option) {
				return {
					id: option.id,
					value: DOMPurify.sanitize(unescapeHtml(option.value))
				};
			});
			EOB.groups.requester = EOB.groups.requester.map(function(option) {
				return {
					id: option.id,
					value: DOMPurify.sanitize(option.value)
				};
			});
				self.$initiatorGroups.multiSelectOptgroup({
					searchFieldPlaceholder: I18n.t('js_translations.employee_onboarding.placeholders.groups'),
					optionsGroupData: [
						{
							groupId: 'requester',
							groupName: I18n.t('js_translations.employee_onboarding.groups.requester'),
							selectedDrodownValues: EOB.groups.requester,
							initialApiUrl: API_V2_PATH + '/requester_groups?per_page=3&page=',
							initialApiUrlPage: 1,
							searchApiUrl: API_V2_PATH + '/requester_groups/autocomplete',
							searchApiUrlPage: 1
						},
						{
							groupId: 'agent',
							groupName: I18n.t('js_translations.employee_onboarding.groups.agent'),
							selectedDrodownValues: EOB.groups.agent,
							initialApiUrl: API_V2_PATH + '/groups/all_groups?per_page=3&page=',
							initialApiUrlPage: 1,
							searchApiUrl: API_V2_PATH + '/groups/autocomplete',
							searchApiUrlPage: 1,
						}
					]
				});
				self.$multiSelectOpsGroup = self.$container.find('#multiselect-optgroup');
				self.$dropdownOptionsContainer = self.$multiSelectOpsGroup.find('#dropdown-options-container');
				self.$selectedValuesContainer = self.$multiSelectOpsGroup.find('#selected-values-container');
		},
		drawLines: function(){
			var $actorCards = jQuery('.actor-card');
			var no_of_actors = $actorCards.length;
			if( !no_of_actors ) return;

			var ctx,coord;
			setupCanvas();

			if(no_of_actors == 1){
				var cardcoord = $actorCards.eq(1).position();
				var fltboxCoord = jQuery('.add-new-actor').position();

				var middleY = coord[0].y;
				ctx.moveTo(coord[0].x,coord[0].y);
				ctx.lineTo(coord[0].x,fltboxCoord.top);
				ctx.stroke();
			}
			else if(no_of_actors == 2){
				// Drawing single line from Actor1 to Actor2
				var $float = $('<span class="float-add-new-actor" data-content="'+ I18n.t("js_translations.employee_onboarding.home_tree.add_stakeholder") + '">+</span>').appendTo($actorCards.get(1));
				var fltcoord  = {top: $actorCards.get(1).getHeight()/2 - 12, left: $actorCards.get(1).getWidth() + 36};
				var cardcoord = $actorCards.eq(1).position();

				var middleY = coord[0].y + (coord[1].y  - coord[0].y)/2;
				ctx.moveTo.apply(ctx,coord[0].toa);
				ctx.lineTo.apply(ctx,coord[1].toa);
				ctx.moveTo(coord[0].x,middleY);
				ctx.lineTo(cardcoord.left+fltcoord.left+$float.width(),middleY);
				ctx.lineTo(cardcoord.left+fltcoord.left+$float.width(),coord[1].y+fltcoord.top);
				ctx.stroke();
			}else if( no_of_actors == 3){
				// Drawing lines from Actor2 to actor3 and joining midpoint to actor1
				var middleY = coord[0].y + (coord[1].y  - coord[0].y)/2;
				ctx.moveTo.apply(ctx,coord[0].toa);
				ctx.lineTo(coord[0].x,middleY);
				ctx.moveTo.apply(ctx,coord[1].toa);
				ctx.lineTo(coord[1].x,middleY);
				ctx.lineTo(coord[2].x,middleY);
				ctx.lineTo.apply(ctx,coord[2].toa);
				ctx.stroke();
			}

			function getMiddles(el,isOtherActor){
				var $el = $(el);
				var pos = $el.position();
				var x = pos.left+ ($el.width()/2);
				var y = pos.top + (isOtherActor? 0:$el.outerHeight());
				return {
					x: x,
					y: y,
					toa: [x,y]
				}
			};

			function setupCanvas(){
				var canva = document.getElementById('eob-tree-lines');
				if(ItilUtil.isRTL){
					$(canva).css({transform:'scale(-1,1)'})
				}
				canva.setAttribute('height',$('#eob-tree-lines').outerHeight());
				canva.setAttribute('width',$('#eob-tree-lines').outerWidth());


				coord = $actorCards.map(function(x,i){
					return getMiddles($(this),x);
				});

				ctx = canva.getContext('2d');

				ctx.lineWidth = 1;
				ctx.strokeStyle = "#ccc";
			}

		},
		setupVisibleFields: function( actorId, actorName ){
			var self = this;
			var EOB = self.EobApi;
			var isInitiator = self.isInitiator(actorId);
			self.visibleFields = [];
			var $el = $('#stakeholder-visibility-form');
			$el.empty();
			if (isInitiator) return;
			var initiator  = EOB.getActor(1);

			new HBSComponent({
				el: $el,
				compiledTemplateFn: self.partials.visibilityFormPartial,
				data: []
			});
			$el.find('#visibility-fields-select').select2();
			
			initiator.form.load().then(function(){
				var $el = $('#stakeholder-visibility-form'), initiatorFields = [], doesFormHasDynamicField = false;
				initiator.form.fields.forEach(function(field, i){
					initiatorFields.push(field);
					if(field.fields.length > 0 && field.field_options.isSection) {
						doesFormHasDynamicField = true;
						field.fields.forEach(function(dyField){
							initiatorFields.push(dyField);
						});
					}
				});
				var initiatorFieldIds = _.pluck(initiatorFields,'id');
				self.visibleFields = actorId ? EOB.getActor(actorId).visibleFields: initiatorFieldIds;
				// When a actor is added for the first save and not saved the actorId is NaN
				if (actorId) {
					// Filter out fields that are not present in initiator's form
					self.visibleFields = _.filter(self.visibleFields, function(field){ return initiatorFieldIds.includes(field); });
					EOB.getActor(actorId).visibleFields = self.visibleFields; // Reassigning the visible fields to the actor object
				}
				new HBSComponent({
					el: $el,
					compiledTemplateFn: self.partials.visibilityFormPartial,
					data: {initiatorFields: initiatorFields, actorName: actorName}
				});

				var $select = $el.find('#visibility-fields-select');
				$select.select2();
				$select.select2("val",self.visibleFields);

				$select.on('change',function(e){
					self.visibleFields = e.val;
				});

				if(doesFormHasDynamicField && !isInitiator) {
					$('#dynamic-fields-info-share').fsBanner({
						content: I18n.t('js_translations.employee_onboarding.wizard.stakeholder.dynamic_field_info_share', {stakeholder: actorName}),
						canClose: true,
						timeout: false,
						type: 'info'
					});	
				}

			});

		},
		setupLandingStep: function() {
			var self = this;
			this.EobApi = new EobWorker();
			this.EobApi.load().then(function(data) {
				window.EOB = self.EobApi;
				self.setupGroups(self.EobApi);
				if(self.EobApi.ui.shouldShowWizard()) {
					self.$container.find('.eob-welcome-page').addClass('hide');
					self.$container
						.find('#onboarding-main')
						.removeClass('hide');
					self.toggleView('$actorListView');
					self.EobApi.getActor(1).form.load().then(function(data) {
						self.renderPlaceholders(data);
					});
					self.renderActorListTemplate(self.constructActorJson(self.EobApi.getActors()));
					self.setupStakeholderTabContent(self.EobApi.getActors());
					self.$stepsTabs.find('a[data-toggle="tab"]').removeClass('disabled');
					self.setupStickyHeader(self.EobApi.active);
					self.toggleTryJourneysBanner(self.EobApi.active);
					self.setupToggle();
					_.defer(function() { self.$stepsTabs.find('.setup-eob-process a').trigger(self.nsEvents.click); });
				} else {
					self.$container.find('.eob-welcome-page').removeClass('hide');
				}
				$(".shim-loader").remove();

			});
		},

		//Render Email Section
		renderEmailSection: function(actorId, actorName){
			var stakeholder = actorName, self = this;
			this.toggleView('$emailConfigView');
			this.$emailSubject.removeClass('error');
			this.$emailConfigView.find("#subject_error").removeClass('display-block');
			this.$emailRemInterval.removeClass('error');
			this.$emailRemError.addClass('hide');
			this.$emailRemInterval.off('change').on('change', function(){
				self.validateEmailRemainderInterval();
			});
			this.$emailConfigView.find(".title").text(I18n.t('js_translations.employee_onboarding.wizard.stakeholder.email_template.customize', {stakeholder}));
		},

		//Render Actor_Email_Content
		renderActorEmail: function(actorId){
			if(!actorId) return;
			var actorObj = this.EobApi.getActor(actorId),
					actorObjEmail = actorObj.email,
					emailOptionsRemInterval, fromEmail;
			this.$emailSubject.val(actorObjEmail.subject);
			this.$emailConfigView.find("#description_default").setCode(actorObjEmail.message);
			emailOptionsRemInterval = actorObjEmail.options ? actorObjEmail.options.reminder : '';
			this.$emailRemCheckbox.prop('checked', !!emailOptionsRemInterval);
			this.$emailRemInterval.val(emailOptionsRemInterval ? emailOptionsRemInterval : '24');
			fromEmail = actorObjEmail.options ? actorObjEmail.options.from_email || '' : '';
			this.$fromEmail.select2('val', fromEmail);
		},

		//Render Empty_email_for_new_actor
		renderEmptyEmail: function(){
			var stakeholder_form_url = '{{stakeholder_form_url}}';
			this.$emailSubject.val(I18n.t('js_translations.employee_onboarding.wizard.stakeholder.sample_email_template.subject').replace('{cf_employee_name}', '{{cf_employee_name}}'));
			this.$emailConfigView.find("#description_default").setCode(I18n.t('js_translations.employee_onboarding.wizard.stakeholder.sample_email_template.message', {stakeholder_form_url}));

		},

		//Validate Email Template fields
		validateEmailTemplateFields: function(){
			var from_email_len = true;

			if (!window.singleWorkspaceMode) {
				from_email_len = this.$fromEmail.val();
				this.$emailConfigView.find('#from_email_error').toggleClass('display-block', !from_email_len);
			}
			//Validate Email Subject

			var subject_length = this.$emailSubject.val().trim().length;
			this.$emailSubject.toggleClass('error', !subject_length);
			this.$emailConfigView.find("#subject_error").toggleClass('display-block', !subject_length);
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
				placeholder_list.append("<li class='ph-item' id='placeholder-btn-requestor_name'><div class='btn-group'><button  class='btn btn-mini' data-placeholder='{{stakeholder_form_url}}'>Stakeholder Form URL</button>\n" +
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
					placeholder_list.append(self.templates.placeholderItemTemplate(newValue));
				}
			}
		},

		// Events common to both tabs
        attachEvents: function(){
			var self = this;
			
			// On Click "Get startd" button, start eob process
			this.$container.find('.eob-welcome-page .btn-primary').on('click', function() {
				self.$container.find('.eob-welcome-page').addClass('hide');
				self.$container.find('#onboarding-main').removeClass('hide');
				self.setupStickyHeader(self.EobApi.active);
				self.toggleTryJourneysBanner(self.EobApi.active);
				if(!self.EobApi.ui.shouldShowWizard() && !self.$stepsTabs.find('.setup-eob-process').hasClass('active')) {
					self.$stepsTabs.find('.inner-nav-tabs').append('<li class="active"><div>Stakeholder '+ self.totalActor + '</div></li>');
					self.$stepsTabs.find('.setup-eob-process a').trigger(self.nsEvents.click);
				}
				self.setupToggle();
			});

			this.$container.find('#try-journeys-banner-toggle').on('click', function() {
				self.$container.find('.onboarding-try-journeys').toggleClass('collapsed');
			});

			//attach event to handle
			this.$stepsTabs.find('.inner-nav-tabs').on(this.nsEvents.click, 'li', function(e) {
				e.preventDefault();
				var actorName = $(this).text();
				var actorId = parseInt($(this).attr('id'));
				$(this).addClass('active').siblings().removeClass('active');
				self.editActorDetails(actorId, actorName);
			});

			//attach event listner on actor list page
			this.$actorListView
				.on(this.nsEvents.click, '.actor-card', function(e) {
					e.preventDefault();
					var $targetElm = $(e.target),
						$targetPElm = $targetElm.parent(),
						actorId = $(this).data('actorId'),
						actorName = $(this).data('actorName');

					if($targetElm.hasClass('delete_actor') || $targetPElm.hasClass('delete_actor')) {
						var onConfirmDeletion = function() {
							var Actor = self.EobApi.getActor(actorId);
							if(self.checkForOnboardingRequest()) return false;

							Actor.delete().then(function(resp) {
								self.setupStakeholderTabContent(self.EobApi.getActors());
								self.renderActorListTemplate(self.constructActorJson(self.EobApi.getActors()));
								self.drawLines();
							}).catch(function(error) {
								var errorMsg = self.getErrorMessage(error) || I18n.t('js_translations.employee_onboarding.something_went_wrong');
								toastr.error(errorMsg);
							});
						}
						// TODO [CLEANUP_CLASSIC_UI]: Remove width from the modal config below
						ItilUtil.createConfirmModal({
							"title": self.strings.delete_confirm_dialog.title,
							"backdrop": "static",
							"content": self.strings.delete_confirm_dialog.warning_msg_actor,
							"width": "500",
							"classes": "fulfil_delete_confirm_dialog modal-medium",
							confirmCallback: onConfirmDeletion
						});
					} else {
						self.editActorDetails(actorId, actorName);
					}
				})
				.on(this.nsEvents.click, '.add-new-actor button, .float-add-new-actor', function(e) {
					if(self.checkForOnboardingRequest()) return false;
					self.selectedActorInfo = {};
					self.toggleView('$rolesTabs');
					self.$initiatorGroupForm.addClass('hide');
					self.$actorTab.removeClass('disabled active');
					self.$rolesTabs.find('li.actor-tab[id]').addClass('disabled');
					self.$stepsTabs.find('.inner-nav-tabs li').removeClass('active');
					self.$rolesTabs.find('.continue-btn .btn-primary').addClass('disabled');
					self.$rolesTabs.find('.container-title').text(I18n.t('js_translations.employee_onboarding.wizard.stakeholder.who'));
					self.$container.find('#onboarding-tabs .inner-nav-tabs').append('<li class="active"><div>' + I18n.t("js_translations.employee_onboarding.tabs.stakeholder") + (self.totalActor + 1)+'</div></li>');
					return false;
				})
				.on(this.nsEvents.click, '.proceed-btn', function() {
					self.$stepsTabs.find('a[data-type="kits"]').trigger(self.nsEvents.click);
				});

			//Navigate to approval screen
			self.$checkListItems.find('.continue-btn').on('click', function() {
				self.$stepsTabs.find('a[data-type="approval"]').trigger(self.nsEvents.click);
			});

			$(window).resize(function () {
				//DrawLines only if actorListView is visible
				if(self.$actorListView.is(':visible')) self.drawLines();
				if (self.$formContentTab) {
					self.recalcActorFormStickyButtons(self.$formContentTab.find('.save-btn-container'));
				}
			});

            // Fix min height for the container
            var minHt = this.$bodyContainer.find('#Pagearea').css('min-height');
            this.$container.find('.onboarding-page-content').css({'min-height': parseInt(minHt,10) - 40});

            // Step tabs toggler
            this.$stepsTabs.on(this.nsEvents.click, "a[data-toggle='tab']", function stepsToggler(e) {
                e.preventDefault();
                var $this = $(this);

                // flip tabs
                $this.closest('ul').find('li.active').removeClass('active');
                $this.parent().addClass('active');

                // flip tab content
                var $target = self.$container.find($this.data('href'));
                $target.parent().find('.tab-pane.active').removeClass('active');
                $target.addClass('active');

				// tab specific actions
				switch($this.data('type')) {
					case 'forms':
						self.setupFormsTab();
						$this.data("type", "forms-visited");
						break;
					case "forms-visited":
						if (self.EobApi.ui.shouldShowWizard()) {
							self.$container.find('#onboarding-tabs .inner-nav-tabs li:not([id])').remove();
							self.toggleView('$actorListView');
							self.drawLines();
						}
						break;
					case 'kits':
						self.obkit = new window.Obkit(self); //Creating instance of Obkit class/function
						self.obkit.init();
						$this.data("type", "kits-visited");
						break;
					case 'kits-visited':
						self.obkit.showKitsList();
						self.obkit.reFetchFieldsActorData();
						break;
					case "checklists":
						$.get(self.urls.getCheckListItemsPath, self.setupCheckListTab.bind(self));
						$this.data("type", "checklists-visited"); // prevent remote fetch for subsequent clicks
						break;
					case "approval":
						self.setupApprovalTab();
						$this.data("type", "approval-visited");
						break;
				}
			});

        },

		toggleTryJourneysBanner: function(isActive){
			this.$container.find('.disable-eob-banner').toggleClass('hide', !isActive);
			this.$container.find('.onboarding-try-journeys').toggleClass('hide', isActive);
		},

		setupToggle: function(){
			var self = this;
			var $toggleButton =  self.$container.find('#employee_onboarding_toggle');
			self.toggleButtonEnablement();
			function setupToggleUI(){
				var statusKey = self.EobApi.active ? 'enabled' : 'disabled';
				self.toggleTryJourneysBanner(self.EobApi.active);
				$('#toggle-status-text').text(self.strings.admin_page[statusKey]);
				toastr.success(self.strings.admin_page[statusKey + '_msg']);
			}
			
			$toggleButton.on(self.nsEvents.change ,function(){
				self.EobApi.toggle().save().then(setupToggleUI);
			});

			self.$bodyContainer.on(self.nsEvents.click, '#disable-eob-sidepanel-submit', function() {
				self.$bodyContainer.find('#onboarding-status-wrapper .toggle-button').trigger('click');
				self.$bodyContainer.find('#disable-eob-sidepanel-cancel').trigger('click');
			});
		},

		toggleButtonEnablement: function(){
			var isEmptyActor = this.EobApi.Actor._list.length == 0;
			var statusWrapper = this.$container.find('#onboarding-status-wrapper');
			statusWrapper.toggleClass('disable-toggle tooltip', isEmptyActor);
			if(isEmptyActor){
				statusWrapper.attr({'data-original-title': I18n.t('js_translations.employee_onboarding.toogle_disable_info')});
			}
		},

		setupSidePanel: function() {
			// TODO : content needs to change dynamically based on the active tab !! ??
			new OnboardingHelpPane({
				el: "body.employee_onboarding #Sidebar > .sidepanel",
				compiledTemplateFn: this.templates.helpnoteWithoutTourTemplate,
                data: {
                    solutionArticleLink: this.urls.solutionArticleLink
                }
			});
		},

		setupStickyHeader: function() {
			new OnboardingStickyHeader({
				el: "#sticky-header",
                replace: true,
                compiledTemplateFn: this.templates.stickyHeaderTemplate,
				data: {
				    adminHomeUrl : '/admin/home',
                    activationStatus: this.EobApi.active
				}
			});
		},

		hasValidDynamicFields: function(){
			var $form = this.$container.find('form#genericUpdateForm');
			if(!$form.valid()){ 
				$form.find('select.error:visible').first()[0].scrollIntoView({ behavior: "smooth", block: "center" });
				return false;
			}
			return true;
		},

        attachFormsTabEvents: function() {
            var self = this;
			var actorId, actorName, initiatorActorName;

			//Dom element
			var $continueBtn = self.$rolesTabs.find('.continue-btn');
			var $backStepLink = self.$setupStakeholders.find('.back-step-link');
			var $promat = self.$rolesTabs.find('.prompt');

            // Actors tab toggle handler
            this.$actorTab.on(this.nsEvents.click, function(e) {
				e.preventDefault();
				var $currentTarget = $(e.currentTarget);
				if (e.currentTarget.classList.contains('actor-tab') && !$(e.target).is('input')) {
					actorName = $currentTarget.find('.name').hide().text();
					actorId = parseInt($currentTarget.attr('id'));
					initiatorActorName = self.EobApi.getActor(1) && self.EobApi.getActor(1).name;

					!actorId && self.renderEmptyEmail();
					$currentTarget
						.find('.custom-name-input')
						.show()
						.find('input')
						.val(actorName)
						.focus()
						.off('blur')
						.on('blur', function(e) {
							$(this).parent().hide();
							actorName = $(this).val() || actorName;
							$currentTarget.find('.name').text(actorName).show();
							self.selectedActorInfo = _.extend(self.selectedActorInfo, {actorName: actorName, actorId: actorId});
							self.$stepsTabs.find('.setup-eob-process .inner-nav-tabs '+(actorId ? 'li#'+actorId : 'li:last-child')).html('<div>'+escape_tags(actorName)+'</div>');
							self.$emailConfigView.find('.title').text(self.strings.wizard.stakeholder.email_template.customize.replace('%{stakeholder}', actorName));
							$promat.find('span').text(I18n.t('js_translations.employee_onboarding.wizard.stakeholder.stakeholder_type_prompt', {stakeholder: actorName, initiator: initiatorActorName}));
						});
				}
				if(!$currentTarget.hasClass('active')) {
					self.fetchFormFields = true;
					$continueBtn.find('.btn-primary').removeClass('disabled');
					$currentTarget.addClass('active').siblings().removeClass("active");
					self.$initiatorGroupForm
						.toggleClass('hide', !self.isInitiator(actorId))
						.find('.title')
						.text(I18n.t('js_translations.employee_onboarding.wizard.initiator.which_groups', {stakeholder: actorName}));
					$promat
						.toggleClass('hide', self.isInitiator(actorId))
						.find('span')
						.text(I18n.t('js_translations.employee_onboarding.wizard.stakeholder.stakeholder_type_prompt', {stakeholder: actorName, initiator: initiatorActorName}));
				}
			});
			
			//Fetch actor data on click continue button on actor tab page
			$continueBtn.on(this.nsEvents.click, 'button', function(e) {
				self.toggleView('$formContentTab');
				self.isInitiator(self.selectedActorInfo.actorId)
					? self.$formContentTab.find('#form-save-btn').text(I18n.t('js_translations.employee_onboarding.save_and_continue'))
					: self.$formContentTab.find('#form-save-btn').text(I18n.t('js_translations.employee_onboarding.continue'));
				if(self.fetchFormFields) {
					self.onActorTabContinue.call(self, self.selectedActorInfo.actorName, self.selectedActorInfo.actorId);
					self.fetchFormFields = false;
				} else {
					self.recalcActorFormStickyButtons(self.$formContentTab.find('.save-btn-container'));
				}
			});

			$backStepLink.on('click', 'a', function(e) {
				e.preventDefault();
				var stepName = $(this).data('previous-step');
				if(stepName == 'roles') self.toggleView('$rolesTabs');
				else if(stepName == 'form') self.toggleView('$formContentTab');
				self.recalcActorFormStickyButtons(self.$formContentTab.find('.save-btn-container'), true);
			});

			// Actor form 'save' button click handler
           var $formSaveBtns = this.$container.find('.form-submit-btn');
           $formSaveBtns.on(this.nsEvents.click, function(e){
				e.preventDefault();				
				self.stakeholderFormFields = self['genericCustomFields'] ? self['genericCustomFields'].getCustomFieldJson() : self.customFormData[self.selectedActorInfo.actorId]['fields'];
				if(!self.hasValidDynamicFields()){
					return;
				}
				if(self.isInitiator(self.selectedActorInfo.actorId)) {
					// To replace placeholder value for non-editable actor field before update.
					self.stakeholderFormFields.each(function (field, index) {
						if (self.isCustomTextActorField(field)) {
							self.stakeholderFormFields[index].placeholder = I18n.t('js_translations.enter_label', {label: field.label});
						}
					});
					self.submitActorForm.call(self, e);
				} else {
					self.renderEmailSection(self.selectedActorInfo.actorId, self.selectedActorInfo.actorName);
					self.renderActorEmail(self.selectedActorInfo.actorId);
					self.$emailConfigView
						.find('.title-info')
						.text(I18n.t('js_translations.employee_onboarding.wizard.stakeholder.email_template.desc', {stakeholder: self.selectedActorInfo.actorName}));
				}
				return false;
		   });
		   
			self.$emailConfigView.find('.continue-btn').on('click', function(e) {
				if(!self.validateEmailTemplateFields()) return false;
				self.submitActorForm(e);
			});
        },

        attachChecklistTabEvents: function() {
            var self = this;

            /* --- TAB 2 --- */

        },

		// Tab 1
		setupFormsTab: function() {
			//var self = this;

            this.attachFormsTabEvents();

			// Generate dynamic custom field initers per actor
			this.generateCustomFieldsIniters();
		},

		//concats the keys inside an object into array of objects
		concat: function(s, o) { 
			return Array.prototype.concat.apply(s,Object.values(o || {})); 
		},
		
		// checks when to add the "No fields or Items found" card
		checkForNoSelectedFieldsItems: function($el, type) {
			if(this.selectedFieldsItems[type].length === 0) {
                $el.find('.no-selected-fields-items').show();
            }
		},

	    //inserts a particular item into the selected object
	    insertIntoSelected: function(selected, type) {
	        selected["deletable"] = true;
	        this.selectedFieldsItems[type].push(selected);
	    },

		//removes a particular item from the Selected Object
		removeFromSelected: function(obj, type, $el) {
            var selectedCollection = this.selectedFieldsItems[type];
            var delIndex = selectedCollection.indexOf(_.find(selectedCollection, function(o) { return obj["value"] === o["value"]; }) );
            delIndex > -1 && selectedCollection.splice(delIndex, 1);
		},

		//inserts a particular item into the available object
		insertIntoAvailable: function(obj, type) {
	        var val = obj["value"];
	        obj["deletable"] = false;
	        var key = val.slice(0, -1*(val.split(".").pop().length + 1));
	        key = (type === "fields") ? this.EobApi.getActor(key)["name"] : key;
	        this.availableFieldsItems[type][key].push(obj);
	    },

		// removes a collection of objects from the available
		removeFromAvailable: function(collection, searchKey) {
			if(collection && collection.length > 0) {
				var deleteIndex = collection.indexOf(_.find(collection, function(a) { return searchKey === a["value"]}));
				collection.splice(deleteIndex, 1);
			}
		},

		// display the selected fields and items for a particular checklist item or child tickets
	    renderSelectedFieldsItems: function(collection, type, $el, isAssociationFlow) {
	    	var self = this;
	  		if(collection && collection.length > 0) {
	  			//render the selected fields or items - render the hbs
				var $noSelectedFieldsOrItems = $el.siblings('.no-selected-fields-items');
				var onFieldItemDelete = function(e) {
                    e.preventDefault();
                    var $delEl = $(this).closest('.onboarding-content-item');
                    //if(!$delEl.data('isDeleting')) {
                        var deletingValue = $delEl.data("object");
                        //$delEl.data('isDeleting', true);
                        var $checklistFormDataFields = $(this).closest('.checklist-item-form-data-fields');
                        var type = $checklistFormDataFields.find('.checklist-associate-fields-items').data("type");
                        self.insertIntoAvailable(deletingValue, type);
                        self.removeFromSelected(deletingValue, type, $checklistFormDataFields);
                        $delEl.fadeOut(100, function(){
                            $delEl.remove();
                            self.checkForNoSelectedFieldsItems($checklistFormDataFields, type);
                        });
                        self.checkIfAvailablePresent(self.availableFieldsItems[type], $checklistFormDataFields.find('.checklist-associate-fields-items'));
                    //}
                    return false;
				};
				
				var renderFieldItem = function(item, isUpdate) {
                   return new FieldItemTemplate({
                        el: $el,
                        compiledTemplateFn: self.partials.fieldItemTemplatePartial,
						data: item,
						append: !!isUpdate
                    });
				};

				if(isAssociationFlow) {
					_.each(collection, function(item) {
						var fieldItemTemplate = renderFieldItem([item], isAssociationFlow);
						isAssociationFlow && fieldItemTemplate.$el.find('.onboarding-content-item').last().blink(1, false);
					});
				} else {
					renderFieldItem(collection);
				}
		
				$noSelectedFieldsOrItems.hide();

				// Delete click handler
				$el.off(self.nsEvents.click, '.onboarding-content-item .remove-item')
				   .on(self.nsEvents.click, '.onboarding-content-item .remove-item', onFieldItemDelete);
			}
			var section = $el.closest('.checklist-item-form-data-fields').find('.checklist-associate-fields-items');
			self.checkIfAvailablePresent(self.availableFieldsItems[type], section);
	  	},

	  	// disable the link if there are no fields/items to be shown in the source pane
	  	checkIfAvailablePresent: function(collection, $el) {
	  		var self = this;
	  		var arr = [];
	  		arr = self.concat([],collection);
	  		$el.toggleClass('link-disabled', arr.length === 0);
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
					if(isSuccessorParent && hierarchicalTickets[i].employee_onboarding_template.id == ticketId) {
						predecessorTicket = hierarchicalTickets[i];
						break;
					} else if (hierarchicalTickets[i].employee_onboarding_template.successor_tickets.length > 0){
						if(getPredecessorTicketFromSuccessors(hierarchicalTickets[i].employee_onboarding_template.successor_tickets, ticketId, true)) {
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
					if(hierarchicalTickets[i].employee_onboarding_template.id == ticketId) {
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
						predecessorTicket.employee_onboarding_template.successor_tickets.push(existingSuccessorTicket);
					} else {
						ticketTemplates[sId].employee_onboarding_template.successor_tickets = [];
						predecessorTicket.employee_onboarding_template.successor_tickets.push(ticketTemplates[sId]);
					}
				});
			}
			for (var [pId, sIds] of Object.entries(childHeirarchy)) {
				if(ticketTemplates[pId].employee_onboarding_template.parent_template_id != 1) {
					var existingPredecessorTicket = getPredecessorTicketFromSuccessors(hierarchicalTickets, pId, false);
					var predecessorTicket;
					if(hierarchicalTickets.length == 0) {
						predecessorTicket = ticketTemplates[pId];
						predecessorTicket.employee_onboarding_template.successor_tickets = [];
						sIds.forEach(function(sId, index) {
							ticketTemplates[sId].employee_onboarding_template.successor_tickets = [];
							predecessorTicket.employee_onboarding_template.successor_tickets.push(ticketTemplates[sId])
						});
						hierarchicalTickets.push(predecessorTicket);
					} else if(!existingPredecessorTicket) {
						predecessorTicket = ticketTemplates[pId];
						predecessorTicket.employee_onboarding_template.successor_tickets = [];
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
			var isLastTicket, context, itemHtml, currentWsId,
			self = this,
			groupObj = this.getOnboardingRequesterGroups(),
			wsGroups = this.getWSGroups();
			childTickets.forEach(function(ticket, index){
				currentWsId = ticket.employee_onboarding_template.template_data.custom_data.workspace_id || self.primaryWorkspaceId;				
				context = { 'employee_onboarding_template': ticket.employee_onboarding_template, 'group': groupObj, 'wsGroups': wsGroups, 'currentWsId': currentWsId };
				isLastTicket = (childTickets.length - 1) == index;
				$.extend(context, { 'isLastTicket': isLastTicket });
				itemHtml = self.partials.checklistItemTemplatePartial(context);
				$($el).append(itemHtml);
				if(ticket.employee_onboarding_template.successor_tickets.length > 0) {
					self.renderChildTickets(ticket.employee_onboarding_template.successor_tickets, $('#child-ticket-'+ticket.employee_onboarding_template.id).find('.successor-tickets'));
				}
			})
		},

		// Tab 3 - Checklist items tab - displays all the checklist items so far configured
		setupCheckListTab: function(checklistItems) {
			var self = this;

			this.onboardingRequesterGroups = checklistItems.groups;
			this.workspaces = checklistItems.workspaces;
			this.ws_groups = checklistItems.ws_groups;

			var status = {};
			var groupObj = this.getOnboardingRequesterGroups();

			var setAttributesToSelected = function(collection, type, options, viewObject, availableList) {
				if(collection.length > 0) {
					_(collection).each(function(val) {
						var selected = _.find(availableList, function(a){
							return (type === "fields") ? (val == a["value"]) : (val == a['value'].split(".").pop());
						});
						if(selected) {
							selected["deletable"] = !! options.isSelected;
							selected["id"] = options.id;
							selected["name"] = selected["label"];
							var key, value;
							if(type === "fields") {
								selected["icon_name"] = "ficon-" + self.getFieldTypeIcon(selected["type"], selected["field_attr"]);
								// removes the field from the available object -parameters passed - array from which the element has to be removed and the search value
								actorObj = self.EobApi.getActor([val.slice(0, val.indexOf('.'))]);
                                key = actorObj["name"];
								value = val;
							} else {
								key = selected["value"].slice(0, -1*(selected["value"].split(".").pop().length + 1));  // This gets the particular item - splits the value and gets the first element which is the key in availableObject eg: Hardware Provisioning.4
								value = selected["value"];
							}	
							viewObject[type].push(selected);
							self.removeFromAvailable(self.availableFieldsItems[type][key], value);
						}
					});
				}
			};

			var setAttributesToAvailable = function(collection, type, options, viewObject) {
				Object.keys(collection).forEach(function(key) {
					_(collection[key]).each(function(val){
						val["deletable"] = options.isSelected;
						val["name"] = val["label"];
                        if(type === "fields") {
							val["icon_name"] = "ficon-" + self.getFieldTypeIcon(val["type"], val["field_attr"]);
						}
						else if(type === "items") {
                            // saving 'id' in value as the existing item id will be replaced with the tickets's id later (common template format)
							val["value"] = key + "." + val["id"];
						}
                        val["id"] = options.id; // ticket id
                    });
					if(type === "fields") {
						var actorObj = self.EobApi.getActor(key);
						if (actorObj) collection[actorObj.name] = collection[key];
						delete options.fields[key];
					} 
				});
				viewObject[type] = collection;
			};
			
			var populateSelectedViewObject = function(options) {
				var viewObject = {
					"fields": [],
					"items": []
				};
				var fieldsArray = [];
				var itemsArray = [];
				if (options.fields && options.items) {
					fieldsArray = self.concat([], self.availableFieldsItems.fields);
					itemsArray = self.concat([], self.availableFieldsItems.items);
					setAttributesToSelected(options.fields, "fields", options, viewObject, fieldsArray);
					setAttributesToSelected(options.items, "items", options, viewObject, itemsArray);
				}
				return viewObject;
			};

			//populate the selected and available object
			var populateAvailableViewObject = function(options) {
				var viewObject = {};
				// set fields to the object
				if(!options.fields && !options.items) {
					viewObject["fields"] = {};
					viewObject["items"] = {};
				} else {
					setAttributesToAvailable(options.fields, "fields", options, viewObject);
					setAttributesToAvailable(options.items, "items", options, viewObject);
				}
				return viewObject;
			};

			// construct view object for sideModal
			var constructViewObject = function(response) {
				var wo = jQuery.extend(true, {}, response);
				var template = wo.template && wo.template.employee_onboarding_template;
				var options = {
					"fields"	: wo.form_config.fields,
					"items"		: wo.form_config.items,
					"isSelected": false,
					"id"		: template && template.id
				};
				self.availableFieldsItems = populateAvailableViewObject(options);
				self.hasSectionField = wo.form_config.has_section_fields;
				var templateData = template && template.template_data;
				options = {
                    "fields"	: templateData && templateData.field_data,
                    "items"		: templateData && templateData.custom_data && templateData.custom_data.items,
                    "isSelected": true,
                    "id"		:  template && template.id
				};
				self.selectedFieldsItems = populateSelectedViewObject(options);
			};


			// opens up the sidemodal
			var openSideModal = function(response) {
				self.setupChecklistSidepane.call(self, response);

				constructViewObject(response);

				var $renderEl = self.$bodyContainer.find('#checklist-selected-fields');
				self.renderSelectedFieldsItems(self.selectedFieldsItems["fields"], "fields", $renderEl);

				$renderEl = self.$bodyContainer.find('#checklist-selected-items');
				self.renderSelectedFieldsItems(self.selectedFieldsItems["items"], "items", $renderEl);

				self.$checklistSideModalLink.trigger('click');
				self.setupStaticTitle();
				self.setTitleInActive();
			};

			//create checklist item function
			var onCreate = function() {
				$.ajax({ url: self.urls.newCheckListItemPath, type: 'GET' }).done(openSideModal);
			};

			// populates the sidemodal with respective checklist item details (edit mode)
			var onShow = function() {
				var $item = $(this).parents('.checklist-item');
				var url = ItilUtil.format(self.urls.editCheckListItemPath, [$item.data('id')]);
				$.ajax({ url: url, type: 'GET'}).done(openSideModal);
			};

			var onDelete = function() {
				var $item = $(this).parents('.checklist-item');
				$.ajax({
				    url: ItilUtil.format(self.urls.deleteCheckListItemPath, [$item.data('id')]),
				    type: 'DELETE'
				})
				.done(function(response) {
					if(response.errors) {
		    			status = {text: Object.values(response.errors || {}).join(','), error: true};
					} else {
						$('#child-tickets-container').empty();
						var hierarchicalTickets = self.createHierarchicalTickets(response.template, response.ticket_heirarchy);
						self.renderChildTickets(hierarchicalTickets, '#child-tickets-container');
						status = { text: I18n.t("js_translations.employee_onboarding.tabs_text.delete_success_status"), error: false };
					}
				})
				.fail(function() {
					status = { text: I18n.t("js_translations.employee_onboarding.tabs_text.delete_failed_status"), error: true };
				})
				.always(function() {
                    status.text && (status.error ? toastr.error(status.text) : toastr.success(status.text));
				});
			};

			var getParentTemplate = function() {
				var parentTemplate;
				for (var [ticketId, ticketData] of Object.entries(checklistItems.template)) {
					if(ticketData.employee_onboarding_template.parent_template_id == 1) {
						parentTemplate = ticketData;
						break;
					}
				}
				return parentTemplate.employee_onboarding_template;
			}

			// Render saved checklist items
			var currentWsId = getParentTemplate(checklistItems.template).template_data.custom_data.workspace_id || self.primaryWorkspaceId;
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
			var isScrollBarAtBottom;
			var $childTicketsFooter = $('.sequential-tickets .continue-btn');
			$childTicketsFooter.toggleClass('footer-shadow', $childTicketsContainer[0].scrollHeight > $childTicketsContainer[0].clientHeight);
			$childTicketsContainer.on('scroll', function() {
				isScrollBarAtBottom = $(this).scrollTop() + $(this).innerHeight() >= $(this)[0].scrollHeight;
				$childTicketsFooter.toggleClass('footer-shadow', !isScrollBarAtBottom);
			});
		},

		//Tab - 4 Approvals-Tab
		setupApprovalTab: function() {
			//render approval screen
			var self = this;
			var $approvalElm = this.$container.find('#eob-approval');
			approvalApiInstence = new Approvals(self.EobApi);

			function renderApprovalScreen(data) {
				new HBSComponent({
					el : $approvalElm,
					compiledTemplateFn: self.templates.approvalsTemplate,
					data: data
				});
				return data;
			}


			function attachEvent() {

				jQuery('#auto-approve-toggle').on('change',function(){
					var shouldAutoApprove = $(this).is(':checked');
					if(shouldAutoApprove){
						approvalApiInstence.auto_approve ={
							reporting_manager: true,
							department: true
						};
						$("#auto-approve-select").select2('val',['department','reporting_manager'])
						$('#approve-select-wrap').slideDown();
					}else{
						approvalApiInstence.auto_approve = null;
						$('#approve-select-wrap').slideUp();

					}
				});


				jQuery('#auto-approve-select').on('change',function(){
					var selected = $(this).val();
					if(!selected){
						$(this).next('.error').show();
					}else{
						$(this).next('.error').hide();
					}
					approvalApiInstence.auto_approve = {
						reporting_manager: _.contains(selected,"reporting_manager"),
						department: _.contains(selected,"department")
					}
				});

				$approvalElm
					.on('click', '.btn-primary', function(e) {
						approvalApiInstence.save().then(function(e) {
							toastr.success(self.strings.toaster.eob_completion);
						}).catch(function() {
							toastr.error(self.strings.error);
						});
					})
			}

			approvalApiInstence.load()
				.then(function(response) {
					return templateData = {
						fields: response.fields,
						allFields: response.allFields,
						shouldAutoApprove : response.auto_approve,
						auto_approve: response.auto_approve,
						initiator: self.EobApi.getActor(1).name,
						msp: self.mspEnabled
					}
				})
				.then(renderApprovalScreen)
				.then(function() {
					jQuery('#rm-init-field').val(approvalApiInstence.fields.reporting_manager);
					jQuery('#dept-init-field').val(approvalApiInstence.fields.department);
					$approvalElm.find('[data-actor-field]').select2();
					$approvalElm.find('#auto-approve-select').select2({width: '500px'});
					$approvalElm.find('[data-actor-field]').on('change',function(){
						var actor = $(this).data('actor-field');
						approvalApiInstence.fields[actor] = $(this).val();
					});
					attachEvent();
				});
		},

		// Populates the sidemodal when a checklist item is clicked
		setupChecklistSidepane: function(response) {
	    	var self = this;
	    	var status = {};
	    	var context = {
	    		"response": response,
				"workspaces": self.workspaces,
				"groups": self.onboardingRequesterGroups,
				"ws_groups": self.ws_groups,
				"singleWorkspaceMode": window.singleWorkspaceMode,
				"selected": this.selectedFieldsItems,
				"available": this.availableFieldsItems,
				"serviceCatalogEnabled": self.serviceCatalogEnabled,
				"isNew": !response.template
	    	};
			var $checklistItemSideModal = $('#checklist-item-sidepanel');

			var createOrUpdateChecklistItem = function(options) {
				$.ajax({
					url: options.url,
					type: options.requestType,
					data: options.params
				})
				.done(function(response) {
    				if(response.errors) {
    					status = { error: true, text: Object.values(response.errors || {}).join(', ') };
    				} else {
    					appendChecklistItem(response);
						var isParentTemplate = false;
						isParentTemplate = response.template[response.template_id].employee_onboarding_template.parent_template_id == 1;
						if(options.isEdit && isParentTemplate) {
							status = { text: I18n.t("js_translations.employee_onboarding.tabs_text.parent_checklist_item_edit_success") };
						}else if(!options.isEdit){
							status = { text: options.successText };
						}else {
							status = { text: I18n.t("js_translations.employee_onboarding.tabs_text.child_checklist_item_edit_success") };
						}

						self.$checklistSideModalLink.trigger('click');
    				}
	    		})
	    		.fail(function() {
	    			status = { error: true, text: self.strings.tabs_text.checklist_item_error };
		    	})
    			.always(function() {
					status.text && (status.error ? toastr.error(status.text) : toastr.success(status.text));
		    	});
			};

			// function is invoked when associate button is clicked, selected fields or items are rendered in their respective pane in the previous model
			var associateFieldsItems = function() {
				var checkedFields = [];
				var $checklistSourceFieldsItemsPane = self.$bodyContainer.find('.checklist-source-fields-items-pane');
				var type = self.$bodyContainer.find('.checklist-source-fields-items-pane').data("type");
				var $onboardingContentItem = self.$bodyContainer.find('.onboarding-content-item:visible');
				var $inputChecked = $onboardingContentItem.find("input:checked");

				// iterate through entire fields / items and find the checked ones
				($inputChecked).each(function (i, input) {
					var $el = $(input).closest('.onboarding-content-item');
		            var val = $el.data("object");
		            checkedFields.push(val);
					self.insertIntoSelected(val, type);
					var key = val["value"].slice(0, -1*(val["value"].split(".").pop().length + 1));
					key = (type === "fields") ? self.EobApi.getActor(key)["name"] : key;
                    $renderEl = self.$bodyContainer.find('#checklist-selected-' + type);
                    self.removeFromAvailable(self.availableFieldsItems[type][key], val["value"]);
		        });

                var $renderEl = self.$bodyContainer.find('#checklist-selected-' + type);
                self.renderSelectedFieldsItems(checkedFields, type, $renderEl, true);
		        $checklistSourceFieldsItemsPane.find('.back').trigger('click'); // auto navigate back after current association
			};

			var returnToPreviousSection = function() {
				var $checklistSidePane = self.$bodyContainer.find('.checklist-item-pane');
				var $checklistSourceFieldsItemsPane =self.$bodyContainer.find('.checklist-source-fields-items-pane');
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
			self.$bodyContainer
				.on(self.nsEvents.change, sideModalCheckboxSelector, function(){
					var checkedCount = $(this).closest('.fields-items-wrapper').find('input[type="checkbox"]:checked').length;
					var associateBtn = $(sideModalCheckboxSelector).closest('.checklist-source-fields-items-pane').find('#checklist-item-associate');
                    associateBtn.toggleClass('disabled', checkedCount === 0);
				});

			var renderAssociateFieldsItemsSection = function(data) {
				var $el = self.$bodyContainer.find('.checklist-source-fields-items-pane .sideModal-content');
				new HBSComponent({
					el : $el,
					compiledTemplateFn: self.templates.checklistSourceFieldsItemsTemplate,
					data: data
				});	
			};

			var populateSourceFieldsItems = function(e) {
				e.preventDefault();
				var type = $(this).data('type');
				var $checklistSidePane = self.$bodyContainer.find('.checklist-item-pane');
				var $checklistSourceFieldsItemsPane =self.$bodyContainer.find('.checklist-source-fields-items-pane');

				// Changing the titles of the source pane respective to field or item
                var $childTicketTitle = $checklistSourceFieldsItemsPane.find('.childTicket-title');
                $childTicketTitle.text(self.strings.tabs_text[(type === "fields") ? 'associate_fields_title' : 'associate_items_title']);

				$checklistSourceFieldsItemsPane.data("type", type);
                renderAssociateFieldsItemsSection(self.availableFieldsItems[type]);
				if(type == 'fields' && self.hasSectionField) {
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
				});
			};

			this.setupStaticTitle = function() {
                var $ticketSubject = self.itemSidePane.$el.find('#checklistItemName');
                var $widthCalc = $ticketSubject.find('#width-calc');

                // set focus
                $ticketSubject.addClass('active');

                // Update hidden span element with the current text in text field
                var val = $.trim($ticketSubject.val());
                $widthCalc.text(val);

                // Update text field width, based on hidden span element width (string to pixel calculation)
				var width = $widthCalc.width();
				width = (width > 450 ? 450 : width); // 450 = (sidepane_width - static_text_width) or (600px - 150px)
                $ticketSubject.width(width);
			};

			this.setTitleInActive = function() {
				self.$bodyContainer.find('#checklistItemName').removeClass('active');
            };

	    	var validateTitle = function() {
				var $ticketSubject = self.$bodyContainer.find('#checklistItemName');
				var $tktSubErrorLabel = self.$bodyContainer.find('#checklist_item_name_error');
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
				$('.onboarding-content-item').toggleClass('heirarchy-level-reached', isHeirarchyLevelReached);
				return !isHeirarchyLevelReached && isValidTicketSubject;
			}

			var appendChecklistItem = function(response) {
				if(response.template[response.template_id].employee_onboarding_template.parent_template_id != 1) {
					var hierarchicalTickets = self.createHierarchicalTickets(response.template, response.ticket_heirarchy);
					$('#child-tickets-container').empty();
					self.renderChildTickets(hierarchicalTickets, '#child-tickets-container');
				} else {
					var updatedTemplate;
					updatedTemplate = response.template[response.template_id];
					var itemId = updatedTemplate.employee_onboarding_template.id;
					var $checklistItem = self.$container.find('#checklist-item-' + itemId);
					var $parentItem = self.$container.find('#checklist-items');
					var currentWsId =  updatedTemplate.employee_onboarding_template.template_data.custom_data.workspace_id || self.primaryWorkspaceId;
					var context = {
						"employee_onboarding_template": updatedTemplate.employee_onboarding_template,
						"group": self.getOnboardingRequesterGroups(),
						"wsGroups": self.getWSGroups(),
						"currentWsId": currentWsId
					};
	
					if (context.employee_onboarding_template.parent_template_id == 1) { //check if parent ticket
						var checklistItemHTML = self.templates.checklistItemsTemplate({template: context.employee_onboarding_template, group: context.group, isUpdate: true, wsGroups: context.wsGroups, currentWsId: currentWsId, isModernUI: this.isModernUI});
					}
					else {
						var checklistItemHTML = self.partials.checklistItemTemplatePartial(context);
					}
					($checklistItem.length > 0)
						? $checklistItem.replaceWith(checklistItemHTML) 										            /* mode : edit */
						: $parentItem.append(checklistItemHTML);  												            /* mode : add */	
				}
			};

			var saveCheckListItem  = function() {
				var selectedFieldData = [];
				_(self.selectedFieldsItems["fields"]).each(function(field) { selectedFieldData.push(field["value"]); });

				var selectedItemsData = [];
				_(self.selectedFieldsItems["items"]).each(function(item) { selectedItemsData.push(item["value"].split('.').pop());});

    			var params = {
    				'employee_onboarding_template': {
    					'name': self.itemSidePane.getTitle(),
    					'template_data': {
		    				'custom_data' : {
								'subject' : self.itemSidePane.getTitle(),
								'group_id': self.itemSidePane.getGroup(),
								'workspace_id': self.itemSidePane.getWorkspace(),
								'items'   : selectedItemsData
							},
	    					'field_data': selectedFieldData,
							'status': self.itemSidePane.getStatus()
		    			}
    				}
    			};

				var predecessorTicketId;
				if($('.checklist-item-pane .sideModal-content').data('parent-template-id') != 1) {
					predecessorTicketId = self.itemSidePane.getPrecessorTicket();
					$.extend(params.employee_onboarding_template, {'parent_template_id': self.itemSidePane.getPrecessorTicket()})
				}
    			var itemId = self.itemSidePane.getItemId();

	    		if(isValidChildTicket(predecessorTicketId)) {
	    			var url;
	    			if(itemId) {
	    				url = ItilUtil.format(self.urls.updateCheckListItemPath, [itemId]);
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

    		// Initialises checklist sidepane hbs
	    	this.itemSidePane = new OnboardingCheckListSidePane({
	    		el 	 : "#checklist-item-sidepanel",
	    		data : context,
	    		compiledTemplateFn : this.templates.checklistItemSideModalTemplate,
	    		saveCheckListItem  : saveCheckListItem,
	    		validateTitle : validateTitle,
                onTitleChange: this.setupStaticTitle,
				onTitleBlur: this.setTitleInActive,
				openChecklistFieldsOrItemsSidePane : populateSourceFieldsItems,
				returnToPreviousSection : returnToPreviousSection,
				associateFieldsItems : associateFieldsItems,
				onPredecessorTicketSelect: onPredecessorTicketSelect,
				onTicketStatusSelect: onTicketStatusSelect,
				onPredecessorTicketRemove: onPredecessorTicketRemove
	    	});

			if(((response.template && response.template.employee_onboarding_template.parent_template_id != 1) || !response.template)) {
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
		},

        /**
         * Process items to set state as checked or hidden based on already saved values, before getting rendered in the modal
         *
         * @param actorId
         * @param data     (data.items : all catalog items of the selected category)
         * @returns {*}
         */
        processModalItemsBeforeRender: function(actorId, data) {
            var getIds = function(arr){ return arr && arr.map(function(o){ return o.id }); };

            // Already selected items of the current actor in another category tabs
            var alreadySelected = this.tempItemsStore[actorId] || [];
            var alreadySelectedIds = getIds(alreadySelected);
            var alreadySelectedCount = alreadySelected.length;

            var otherActorItems = this.customFormData[actorId]['other_actors_item_ids'] || []; // Saved (temp selections not considered) items for other actors
            var currentActorItems = getIds(this.customFormData[actorId]['items'] || []);       // includes temp additions & removals of current actor
            var otherActorItemIds = _.compact(_.pluck(otherActorItems, 'id'));
            var itemIdsToHide = currentActorItems.concat(otherActorItemIds);
            var itemsToHideCount = itemIdsToHide.length;

            (alreadySelectedCount || itemsToHideCount) && data && data.items.each(function(item) {

                //-- mark the incoming items that are matching with already selected items as checked, (for retaining previous checked items)
                item.checked = !!(alreadySelectedCount && alreadySelectedIds.indexOf(item.id) > -1);

                // -- hide already saved items (self and others), in the modal
                item.hide = !!(itemsToHideCount && itemIdsToHide.indexOf(item.id) > -1);
            });

            data.noVisibleItems = data.items.all(function(i){ return i.hide;});
            data.actorId = actorId;

            return data;
        },

        initItemsModalPageless: function(url, totalPages, modalEl, actorId) {
		    var self = this;
            var $thisModal = $(modalEl);
		    var page = 1;
		    var onEachPage = function(data) {
                page = page + 1;
                data.items.each(function(item){
                    var itemHtml = self.partials.categoryItemPartial(item);
                    var $spinner = $thisModal.find('#pageless-loader');
                    $(itemHtml).insertBefore($spinner);
                });
            };
		    var preProcess = function(data) { self.processModalItemsBeforeRender(actorId, data); };
		    var options = {
                url        : url,
                loaderMsg  : '',
                container  : $thisModal.find('#paginate-items-sr'),
                totalPages : totalPages,
                currentPage: 1,
                dataType   : "json",
                params     : { page: page },
                scrape     : preProcess,
                complete   : onEachPage
            };

            $thisModal.find('#paginate-items-sr').pageless(options);
        },

        /**
         * Save current active actor-tab before reload
         * @param actorId
         */
        saveStateAndReload: function(actorId){
            ItilUtil.sessionStorage.set(this._storeKeys['prevActiveActorTab'], actorId);
            window.location.reload();
        },

		/**
		 * Dynamic generation of actors customFields initer methods, to be called when actor tab is clicked:
		 * 		this.init_hrCustomFields,
		 * 		this.init_reportingManagerCustomFields,
		 * 		this.init_employeeCustomFields
		 */
		generateCustomFieldsIniters : function() {
			var self = this;
			var genericCustomFieldsInstance = self.initGenericCustomFields(self.form_builder_name);
			var _initerFn = function(actorCustomFields, cb) {
				genericCustomFieldsInstance.removeFields();
				self.initGenericFormBuilder(self.form_builder_name, actorCustomFields, genericCustomFieldsInstance);
				self[self.form_builder_name + 'CustomFields'] = genericCustomFieldsInstance;           // self.reportingManagerCustomFields = ...
				setTimeout(function() { genericCustomFieldsInstance.checkFieldCount() }, 100);
				cb && cb();
			};

			self['init_' + self.form_builder_name + 'CustomFields'] = _initerFn;			                          // self.init_reportingManagerCustomFields = ...
		},

		getCustomFieldOptions : function(actorName) {
			return {
				"parent_div_class"  : "" ,
				"main_element_type" : "li",									                                  // sub element type (defaults to <div>)
				"label_class"		: "",
				"label_parent_class": "",
				"element_class" 	: "",
				"element_parent_class" : "",
				"container" 		: "#" + actorName + "-form", 		                                      // drop container
				"options_wrapper" 	: true,								                                      // delete icon and hover
				"drag_drop_field" 	: true,								                                      // is draggable-droppable ?
				"dependent_hide" 	: true,									                                  // do not expand nested field while render
				"enabled" 			: false,							                                      // dropdown openable?
				"replace_container" : false,								                                  // replace parent container?
				"level" 			: 1,									                                  // default nested field level
				"dropdown_blank" 	: false,								                                  // blank entry needed in dropdown
				"ignore_required" 	: true,									                                  // ignore mandatory check while submit?
				"hide_visible_in_portal" : true							                                      // to show 'visible_in_portal' checkbox in modal/not
			};
		},

        /**
		 * Builds existing form and form field picker via formserv_field_customizer.js
		 *
         * @param {String} actorName
         * @param {Object} actorCustomFields
         */
		initGenericFormBuilder: function(actorName, actorCustomFields, genericCustomFieldsInstance){
			var self = this;
			$.each(actorCustomFields, function initCf(i, cf){
                cf["editable"] = cf["custom"];

      			generic_form_builder.init_cf(cf, self.custom_field_type_map, self.getCustomFieldOptions(actorName), "");
    		});

			//Populating dynamic section fields
			$.each(actorCustomFields, function(index, fieldJson){
				var secFieldSelector = '#generic-custom-item-field-form li.custom-field:nth-child(' + (index+2) + '):not(.section_field)';
				genericCustomFieldsInstance.constructSections(fieldJson, $(secFieldSelector), secFieldSelector);
			});

			jQuery("form#genericUpdateForm").on("change", ".section_select",function (ev) {
				var sectionDropdown = jQuery(this);
				sectionDropdown.valid();
				sectionDropdown.parents(".is_section").find(".add_section").toggleClass("disabledButton",!sectionDropdown.find("option:not(.select2-selected)").length);
			});

            $("#generic-custom-fields-dialog").draggable({
                cancel: ".content-details-sr, .ctrlHolder"
            })
		},

		initOnboardingGroups: function(onboardingGroups) {
            var curActorId = $('.actor-tab.active > a').data('role-id');
            (curActorId == this.INITIATOR) && this.$container.find('select#group-list').select2('val', onboardingGroups);
        },

        /**
         * Inits 'GenericCustomFields' class and prepares form to be created dynamically, support for drag-drop and save
         *
         * @param {String} actorName
         * @returns {Window.GenericCustomFields}
         */
		initGenericCustomFields: function(actorName){
			var self = this;
			var customFieldsInitData = {
				formContainer		  : $("form#" + actorName + "UpdateForm"),		   	                      // "form#reporting_managerUpdateForm"
				displayContainer	  : $("ul#" + actorName + "-custom-item-field-form"),                     // "ul#reporting_manager-custom-item-field-form"
				dialogContainer		  : $("#" + actorName + "-custom-fields-dialog"),	   	                  // "#reporting_manager-custom-fields-dialog"
				propertiesContainer   : $("#" + actorName + "-custom-fields-dialog-item-field-properties"),
				custom_field_options  : this.getCustomFieldOptions(actorName),
				fieldTemplate		  : this.fieldTemplate,
				custom_field_type_map : this.custom_field_type_map,
				custom_field_type_map_inverse: this.custom_field_type_map_inverse,
				moduleName          : "employee_onboarding",
				blockChoiceIdGeneration: true, // block id creation for dropdown and multiselect choices, since the id will be created in formserv,
				restrictDefaultFieldDropInsideDySection: true,
				maxAttachmentLimit: maxAttachmentFieldsLimit,
				checkFieldCountCallBack: function(currentForm){ self.recalcActorFormStickyButtons(currentForm); }
			};
			// needed below fields in window object to use it in constructSections method in itil_drag_drop_custom_fields.js
			window.custom_field_options = customFieldsInitData.custom_field_options;
			window.catalog_field_type_map = this.custom_field_type_map;

			var _genericCustomFields = new GenericCustomFields(customFieldsInitData);
			_genericCustomFields.init();
			return _genericCustomFields;
		},

		renderActorListTemplate: function(actorsData) {
			var self = this;
			actorsData.groups = _.flatten([EOB.groups.agent, EOB.groups.requester]);
			new FieldItemTemplate({
				el: self.$actorListView,
				compiledTemplateFn: self.partials.actorListTemplatePartial,
				data: actorsData,
			});	
		},

		/**
		 * Call this method to crate or update actor details including email template
		 * @param {*} actorId
		 */
		createUpdateActorDetails: function(actorId) {
			var self = this;
			var msg = {};
			var actorObj = actorId ? self.EobApi.getActor(actorId) : new this.EobApi.Actor();
			!self.isInitiator(actorId) && self.saveActorEmail(actorObj);
			actorObj.name = self.selectedActorInfo.actorName;

			return new Promise(function(resolve, reject) {
				actorObj.save().then(function(actor) {
					if(self.isInitiator(actor.id)) {
						var selectedGroups = self.$initiatorGroups.multiSelectOptgroup({getSelectedOptions: true, optionsGroupData: [{groupId: 'agent'},{groupId: 'requester'}]});
						self.EobApi.saveGroups(selectedGroups).then(function(response){
							self.EobApi.groups = response.fromServer.groups;
							resolve(actor);
						});
					} else {
						resolve(actor);
					}
					if(!self.selectedActorInfo.isEditMode) msg.text = I18n.t('js_translations.employee_onboarding.toaster.stakeholder_creation.success', {stakeholder: actor.name});					
				}).catch(function(error) {
					var errorMsg = self.getErrorMessage(error);
					msg = { error: true, text: errorMsg || I18n.t('js_translations.employee_onboarding.something_went_wrong')};
					reject();
				}).finally(function() {
					msg.text && (msg.error ? toastr.error(msg.text) : toastr.success(msg.text));
				});
			});
		},

		/**
		 *  Generates JSON data for actor form save
		 */
		submitActorForm: function(e) {
			e.preventDefault();
			var $currentTarget = $(e.currentTarget);
			var self = this;
			var msg = null;

			// Disable cancel & save buttons when saving is in-progress
			var $saveContinueBtns = $currentTarget.parent().find('.btn-primary');
			this.updateBtnState($saveContinueBtns, 'inprogress');

			var actorId = self.selectedActorInfo.actorId;
			var isEditMode = self.selectedActorInfo.isEditMode;

			var submitData = {
                "form_fields" : this.stakeholderFormFields,
                "groups" : (this.$container.find('select#group-list').val() || []),
                "actor"	 : actorId
			};

			
			self.createUpdateActorDetails(actorId).then(function(Actor) {
				Actor.form.fields = submitData["form_fields"];
				Actor.visibleFields = self.visibleFields;
				Actor.save();
				Actor.form.save().then(onDone).catch(onFail).finally(onComplete);
			}).catch(function() {
				self.updateBtnState($saveContinueBtns, 'done');
			});

            function onDone(res) {
				if(res) {
					msg = { text: isEditMode ? self.strings.toaster['save_success'] : self.strings['save_success'] };
					self.customFormData[actorId] = res.from; // Update local object on success
					self.renderActorListTemplate(self.constructActorJson(self.EobApi.getActors()));
					self.setupStakeholderTabContent(self.EobApi.getActors());
					self.toggleView('$actorListView');
					self.drawLines();
					self.EobApi.getActor(1).form.load().then(function(data) {
						self.renderPlaceholders(data);
					});
					if (self.EobApi.getActors().length == 1) self.$stepsTabs.find('a[data-toggle="tab"]').removeClass('disabled');
					// On actor details update, need to reload initiator fields in Modify Approval tab.
					// To achieve that, in order to call self.setupApprovalTab() the type data is reset to "approval"
					self.$stepsTabs.find('a[data-href="#eob-approval"]').data("type", "approval");
					self.toggleButtonEnablement();
				} else {
					msg = { error: true, text: self.strings.error + ': ' + res.error.join("!! ") };
				}
			}
            function onFail(err) {
				var errorMsg = self.getErrorMessage(err) || self.strings['save_failure'];
				msg = { error: true, text: errorMsg };
			}
            function onComplete() {
				msg.text && (msg.error ? toastr.error(msg.text) : toastr.success(msg.text));
				self.updateBtnState($saveContinueBtns, 'done');
			}

			return false;
		},

		getCamelCasedActorName: function(str){ 											                      // "reporting_manager" --> "reportingManager"
			return str ? str.replace(/_([a-z])/g, function (m, w) { return w.toUpperCase();}) : "";
		},
	
		//Return true if actor is eob initiator
		isInitiator: function(actorId) {
			return actorId ? actorId === 1 : !this.EobApi.getActors().length;
		},

		isCustomTextActorField: function(field) {
			return field.name && field.name.indexOf('actor_') !== -1 && field.name.indexOf('cf_') === -1 && field.field_options.internal === 'false';
		},

		/**
		 * Check for onboarding request
		 * if its in progress prevent these following operation
		 * 1. Delete an actor
		 * 2. Add a new actor
		 */
		checkForOnboardingRequest: function() {
			if(this.EobApi.fromServer.waitingRequests) {
				toastr.error(this.strings.toaster.in_progress_error);
			}
			return this.EobApi.fromServer.waitingRequests;
		},

		onActorTabContinue: function(curActorName, curActorRoleId) {
			var self = this;
			var $rolesTabContent  = this.$formContentTab,
				$targetTabContent = $rolesTabContent.find('.actor-tab-content').addClass('hide');

			function setActiveTabContent() {
				var textField = self.isInitiator(curActorRoleId) ? 'initiator' : 'other';
				var iconIndex = self.findIndex(self.EobApi.getActors(), function(actor) { return actor.id == curActorRoleId});
				iconIndex == -1 ? self.totalActor : iconIndex;
				$targetTabContent
					.find('.form-header')
					.find('.title').text(self.actorFormHeaderText[textField]['title'].replace('%{stakeholder}', curActorName))
					.siblings('.subtitle').text(self.actorFormHeaderText[textField]['subTitle'].replace('%{stakeholder}', curActorName));
				$targetTabContent.find('.form_fields_title')
					.toggle(!self.isInitiator(curActorRoleId))
					.text(self.actorFormHeaderText['other']['form_title'].replace('%{stakeholder}', curActorName));
				$targetTabContent.find('.actor-icon img').attr('src', self.actorIcons[iconIndex]);
                $rolesTabContent.find('.loading-box').hide();
                $targetTabContent.find('#custom_fields_wrapper .field-picker').css({ position: 'relative', top: 'auto' });
                $targetTabContent.addClass('active').removeClass('hide');
                self.setupVisibleFields(curActorRoleId, curActorName);
            }

			function onFetchSuccess(actorFormData) {
                var actorData = {
                    fields : actorFormData["fields"] || [],
                    items  : actorFormData["items"]  || [],
                    groups : actorFormData["groups"] || [],
                    other_actors_item_ids: actorFormData["other_actors_item_ids"] || []
				};
				setActiveTabContent();
				self.customFormData[curActorRoleId] = actorData;	                              		       
				// update local object
				self.renderFormsSection.call(self, curActorName, actorData['fields'], $targetTabContent);
				self.initOnboardingGroups(actorFormData['groups']);
			}

            function onFetchFailure(err, statusText) {
                if(statusText !== 'abort') { 						                                          // Skip error raised from manual ajax aborting
                    $rolesTabContent.find('.loading-box').text(self.strings['something_went_wrong']).css('background', 'none');
                }
			}
			if (curActorRoleId) {

				// add spinner
				$rolesTabContent.find('.loading-box').remove();
				$rolesTabContent.append('<div class=\"loading-box\"></div>').show();

				// remote fetch actor form data
				var actor = this.EobApi.getActor(curActorRoleId);
				actor.form.load()
					.then(onFetchSuccess)
					.catch(onFetchFailure);

			} else {
				setActiveTabContent();
				var fields = self.isInitiator() ? self.EobApi.getInitiatorDefaultField() : [];
				self.renderFormsSection.call(self, curActorName, fields, $targetTabContent);
			}

			var actorCustomFields = self[self.form_builder_name + 'CustomFields'];
			actorCustomFields && actorCustomFields.checkFieldCount();

			return false;
		},

		editActorDetails: function(actorId, actorName) {
			var self = this;
			self.$actorTab.addClass('disabled').removeClass('active');
			if(actorId) {
				self.renderActorEmail(actorId);
				self.toggleView('$rolesTabs');
				self.$rolesTabs.find(".container-title").text(actorName);
				self.$rolesTabs.find('li#' + actorId).removeClass('disabled').trigger(self.nsEvents.click);
				self.$stepsTabs.find('.inner-nav-tabs li#' + actorId).addClass('active').siblings().removeClass('active');
				self.selectedActorInfo = _.extend(self.selectedActorInfo, {actorName: actorName, actorId: actorId, isEditMode: true});
				ItilUtil.determineDropdownExpandDirection(self.$dropdownOptionsContainer, self.$selectedValuesContainer);
			} else {
				self.$rolesTabs.find('.container-title').text(I18n.t('js_translations.employee_onboarding.wizard.stakeholder.who'));
				self.$rolesTabs.find('li:not([id])').removeClass('disabled').first().trigger(self.nsEvents.click);
				self.$rolesTabs.find('.continue-btn .btn-primary').text(self.strings.continue);
			}
		},

        /**
         * Renders form fields in the setup-forms tab, for each actor
         *
         * @param curActorName
         * @param fieldsJson
         * @param $targetTabContent
         */
        renderFormsSection: function(actorName, fieldsJson, $targetTabContent) {

			var $rolesTabContent  = this.$formContentTab;

            function hideSpinner() {  $rolesTabContent.find('.loading-box').hide(); }

            var initer 	 = this['init_' + this.form_builder_name + 'CustomFields'];	                                  // 'init_reportingManagerCustomFields'
            var isInited = (this[this.form_builder_name + 'CustomFields'] !== undefined);                               // Check if actor fields are already inited

			$('#' + this.form_builder_name + '-actor-tab-template').find('.stakeholder-name').text(actorName);
            initer && initer.call(this, fieldsJson, hideSpinner);
            this.floatActorSaveCancelButtons($targetTabContent);
        },

        /* Trigger recalc of save-cancel sticky btns whenever page height tends to change.(fields - add/remove, items - add/remove) */
        recalcActorFormStickyButtons: function(refEl, clearStyles = false) {
            var self = this;
            setTimeout(function() {
                var $btnContainer = $(refEl).closest('.actor-tab-content').find('.save-btn-container');
                $btnContainer.trigger('sticky_kit:recalc');
                self.adjustStickyButtonsPosition();
								// The sticky submit btn styles arent clear when the page context switches
								if (clearStyles && $btnContainer && $btnContainer.length) {
									$btnContainer.removeClass('is_stuck reached-bottom');
									$btnContainer[0].style.cssText = '';
								}
            }, 0);
        },

        adjustStickyButtonsPosition: function(){
            var $btnsContainer = $('body.employee_onboarding .actor-tab-content:visible').find('.save-btn-container');
            var reachedBottom = ($btnsContainer.css('position') === 'absolute');  // position = 'absolute' at bottom & 'fixed' when scrolling
            var hasClass = $btnsContainer.hasClass('reached-bottom');
            reachedBottom
                ? (!hasClass && $btnsContainer.addClass('reached-bottom'))
                : (hasClass && $btnsContainer.removeClass('reached-bottom'));
						// Remove the spacer <div> added by the sticky_kit.js
						setTimeout(function() {
							$btnsContainer.prev().remove();
						});
        },

        floatActorSaveCancelButtons: function($targetTabContent) {
            var self = this;
            var $buttonsContainer = $targetTabContent.find('.save-btn-container');
            $buttonsContainer.trigger("sticky_kit:detach").addClass('hide').stick_in_parent({
                offset_top: $(window).height() - $buttonsContainer.outerHeight(),
                parent: $targetTabContent
            });
            setTimeout(function(){ $buttonsContainer.removeClass('hide'); }, 100);
            $(window)
				.off(this.nsEvents.scroll, self.adjustStickyButtonsPosition)
				.on(this.nsEvents.scroll, self.adjustStickyButtonsPosition);
        },

		updateBtnState: function($btns, state){
			// target buttons to have values in 'data-progress-text' & 'data-active-text' attributes
			$btns.each(function(i, btn){
				var $btn = $(btn);
				var progressText = $btn.data('progressText') || $btn.val();
				var activeText   = $btn.data('activeText')   || $btn.val();
				if(state === 'inprogress') { $btn.addClass('disabled').text(progressText); }
				else if(state === 'done')  { $btn.removeClass('disabled').text(activeText); }
			});
		},

		//  Converts an array (this.onboardingRequesterGroups) to an object
		getOnboardingRequesterGroups: function(){
			var checkListItemsGroupsArray = this.onboardingRequesterGroups;

			// Transforming Employee onboarding groups to an object to avoid traversal for each item
			var groupObj = checkListItemsGroupsArray.reduceRight(function(obj, item) {
				obj[item.group.id] = item.group;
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
					obj[item.group.id] = item.group;
					return obj;
				}, {});
				wsGroups[workspace_id] = groupObj;
			});

			return wsGroups;
		},

        // this function gets the field type id and gives the respective ficon name
        getFieldTypeIcon: function(type, field_attr){
            var fieldText = field_attr ? field_attr : this.custom_field_type_map[type].replace("custom_","");
            return this.custom_fields_type_icon_mapper[fieldText];
        },

		detachEvents: function() {
            $(window).off(this.eventNamespace);
            $(document).off(this.eventNamespace);
            this.$bodyContainer.off(this.eventNamespace);
			this.$container.off(this.eventNamespace);
			this.$checkListItems.off(this.eventNamespace);
			this.$bodyContainer.off(this.eventNamespace);
            $("#empdisable_confirm").off(this.eventNamespace);
		}

	}; //-- end of prototype

    /**
     * FieldItemTemplate
     * @constructor
     */
    function FieldItemTemplate(options) {
        HBSComponent.apply(this, arguments);
    }
    ItilUtil.inherits(FieldItemTemplate, HBSComponent);

	function setupGroupsDropdownChoices(groups) {
		var groupEle = jQuery('#checklist-item-sidepanel').find('.groups select');
		groupEle.select2('val', '');
		groupEle.find('option').remove();
		groupEle.append(new Option('...', ''));
		groups.each(function(group) {
			groupEle.append(new Option(group['group']['name'], group['group']['id']));
		});
	}

	/**
	 * Component : OnboardingChecklistItemsList (for rendering all the checklist items)
	 * @constructor
	 */
	function OnboardingChecklistItemsList(options) {
		HBSComponent.apply(this, arguments);
		this.$el
			.off('click', '.remove-checklist-item', options.onDelete)
			.on('click','.remove-checklist-item', options.onDelete);

		this.$el
			.off('click', '.edit-checklist-item', options.onShow)
			.on('click','.edit-checklist-item', options.onShow);

		this.$el
			.off('click', '.create-checklist-item', options.onCreate)
			.on('click','.create-checklist-item', options.onCreate);
	}
    ItilUtil.inherits(OnboardingChecklistItemsList, HBSComponent);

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

		var custom_data = template && template.employee_onboarding_template.template_data.custom_data;
		this.$el.find('.checklistItem-workspaces').select2();
		this.$el.find('.checklistItem-groups').select2();
		if(!window.singleWorkspaceMode && custom_data){
			var primary_workspace_id = options.data.workspaces[0].display_id;
			var workspace_id = custom_data.workspace_id || primary_workspace_id;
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
			setupGroupsDropdownChoices(groups);
			if (group_id) {
				this.$el.find('.checklistItem-groups').select2('val', group_id);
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

        this.$el.find('#checklistItemName')
            .off('focus input change cut copy paste ', options.onTitleChange)
            .on('focus input change cut copy paste', options.onTitleChange);

        this.$el.find('#checklistItemName')
            .off('blur', options.onTitleBlur)
			.on('blur', options.onTitleBlur);
			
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
		if(template && template.employee_onboarding_template.parent_template_id && template.employee_onboarding_template.parent_template_id != 1) {
			$predecessorTicketDropdown.select2('val', template.employee_onboarding_template.parent_template_id).trigger('change');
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

		this.getItemId = function() {
		    var templateId = template && template.employee_onboarding_template.id;
			if(templateId) { return template.employee_onboarding_template.id; }
		};
		this.getTitle = function() { return self.$el.find('#checklistItemName').val(); };
		this.getGroup = function() { return self.$el.find('#checklistItemGroup').val(); }
		this.getStatus = function() { return self.$el.find('#checklistItemStatus').val(); }
		this.getWorkspace = function() { return self.$el.find('#checklistItemWorkspace').val(); };
		this.getPrecessorTicket = function() { return Number(self.$el.find('#predecessor-ticket-dropdown').val()); }
	}
	ItilUtil.inherits(OnboardingCheckListSidePane, HBSComponent);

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
     * Component : OnboardingHelpPane
     * @constructor
     */
	function OnboardingHelpPane(options) {
        HBSComponent.apply(this, arguments);
        // TODO: Update content dynamically based on active tab if needed
    }
    ItilUtil.inherits(OnboardingHelpPane, HBSComponent);

})(window.jQuery);
