!(function($){
	window.UserFieldGroups = function(fieldMap, fieldMapInverse){
		this.fieldTemplate = {
			label:                    I18n.t("js_translations.ticket_fields.untitled"),
			label_in_portal:          "",
			custom:                   true,
			required:                 false,
			editable:                 true,
			visible_in_portal:        true,
			field_options:{
				agent_field:          false,
				visible_in_portal:    true,
				date_only:            true
			},
			editable_in_portal:       true,
			editable_in_agent_portal: true,
			visible_in_agent_portal:  true,
			visible:                  true,
			required_for_closure:     false,
			id:                       null,
			choices:                  [],
			levels:                   [],
			field_type:               "",
			action:                   "create"
		};
		this.tab = {
			activeTab: 'requesterFields',
			inActiveTab: 'agentFields'
		};
		this.customFieldOptions = {};
		this.fieldMap = fieldMap;
		this.fieldMapInverse = fieldMapInverse;
		this.eventNamespace = 'USERS_CUSTOM_FIELDS';
		this.events = ['click', 'mouseover', 'mousedown', 'keyup', 'change', 'submit'];
		this.nsEvents = {};
		this.fieldGroupInstances = {
			requester: [],
			agents: []
		};
		this.formName;
		this.formNames = ['requester', 'agents'];
		this.adminRoles;
		this.defaultEmailField = {
			id: -1,
			name: 'primary_email',
			label: 'Email',
			field_type: 'default_email',
			field_options: '{"freshid_field": true}',
			position: 0,
			deleted: false,
			field_group: 1,
			user_field_group_id: 1,
			dom_type: 'text',
			editable: false,
			agent_default_field: true,
			custom_dom_type: 'custom_text'
		};
		this.max_field_groups_count = 20;
		this.agentFieldsRendered = false;
		this.currentMovedFieldData = { label: '' }; 
	};
  
	UserFieldGroups.prototype = {
		init: function(field_options, formName, adminRoles) {
			this.formName = formName;
			this.adminRoles = adminRoles;
			this.createEventNamespace();
			this.setFieldGroupIdForDefaultEmailField(field_options);
			this.renderRequesterFieldGroups(field_options, formName);
			this.detachEvents();
			this.bindEvents();
			this.bindValidators();
			this.checkFieldGroupsCount();
			this.getAgentFormFields();
			this.redirectToAgentTab();
			this.formSubmit();
			this.hideCheckIconOnSecondaryEmail();
		},

		createEventNamespace: function(){
			var self = this;
			var nsEvent = function(e) { return e + '.' + self.eventNamespace; };
			this.events.forEach(function(e){ self.nsEvents[e] = nsEvent(e); });
		},

		setFieldGroupIdForDefaultEmailField: function(field_options) {
			// Setting Basic information group id for email field
			this.defaultEmailField.user_field_group_id = field_options.fields[0].user_field_group_id;
		},

		renderRequesterFieldGroups: function(field_options, formName) {
			var fields = [this.defaultEmailField].concat(field_options.fields);
			this.listFieldGroups(fields, field_options.user_field_groups, formName);
			this.afterFieldsRender();
			this.handleFieldGroupsSort(formName);
		},

		afterFieldsRender: function() {
			var $basicInfoFieldGroup = jQuery('#'+this.formName+'_custom_field > li').first();
			// Make the first field group as expanded;
			$basicInfoFieldGroup.first().removeClass('collapsed');
			// Make the first email field as disabled;
			$basicInfoFieldGroup.find('input[name="primary_email"]').closest('li').attr('id', 'primary-email');

			// Hide the change department head and secondary email field in agent fields since we are not supporting it in that form
			if(this.tab.activeTab === 'agentFields') {
				jQuery('#agents_custom_field').find('input[name="change_department_head"], input[name="email"]').closest('li').hide();
			}
		},

		listFieldGroups: function(field_options, fieldGroups, formName) {
			var self = this;
			var fields = {};
			var orderedFieldGroups = [];
			field_options.forEach(function(field){
				if(fields[field.user_field_group_id]) {
					fields[field.user_field_group_id].push(field);
				} else {
					fields[field.user_field_group_id] = [field];

					// Get ordered Field groups
					var fieldGroup = fieldGroups.find(function(fieldGroup) { return fieldGroup.id == field.user_field_group_id; });
					self.addRoleInfo(fieldGroup);
					orderedFieldGroups.push(fieldGroup);
				}
			});

			/* Getting empty field groups, which we won't find it in fields,
				When we get the ordered field group from backend this can be removed */
			fieldGroups.forEach(function(unorderedFieldGroup) {
				var doesGroupExist = orderedFieldGroups.find(function(orderedFieldGroup) {
					return orderedFieldGroup.id == unorderedFieldGroup.id;
				});
				if(!doesGroupExist) {
					self.addRoleInfo(unorderedFieldGroup);
					orderedFieldGroups.push(unorderedFieldGroup);
				}
			});

			/* This flag will be used inside user_drag_drop_custom_fields.js
				to disable sorting for the fields in the first field group i.e Basic information */
			orderedFieldGroups[0].unsortableFields = true;

			var fieldGroupsHtml = HBSUtils.getTemplate('user_fields/field_groups_list')({
				fieldGroups: orderedFieldGroups,
				formName: formName,
				formId: formName+'_custom_field',
			});
			var $fieldGroupsContainer = jQuery('#field-groups-container-'+formName);
			$fieldGroupsContainer.html(fieldGroupsHtml);

			var $fieldsContainer, fieldsContainerData, fgFieldsContainerId;
			$fieldGroupsContainer.find('> ul li.fg-container').each(function(index, fieldGroup){
				$fieldsContainer = jQuery(fieldGroup).find('.fg-fields-container-'+formName);
				fieldsContainerData = jQuery(fieldGroup).data('fg-info');
				fgFieldsContainerId = $fieldsContainer.attr('id');
				self.initFormBuilder(fields[fieldsContainerData.id] || [], formName, fgFieldsContainerId);
			});

		},

		// Include roles related data in field group object
		addRoleInfo: function(fieldGroup) {
			fieldGroup.edit_access_roles = [];
			fieldGroup.view_access_roles = [];
			this.adminRoles.forEach(function(role){
				if(fieldGroup.edit_access_role_ids.length && fieldGroup.edit_access_role_ids.includes(role.role.id)) {
					fieldGroup.edit_access_roles.push(role);
				}
				if(fieldGroup.view_access_role_ids.length && fieldGroup.view_access_role_ids.includes(role.role.id)) {
					fieldGroup.view_access_roles.push(role);
				}
			});
		},
	
		initFormBuilder: function(field_options, fName, fgFieldsContainerId){
			this.getCustomFieldOptions(fName, fgFieldsContainerId);
			this.genericFormBuilder(field_options);
			this.initGenericCustomFields(fName, fgFieldsContainerId);
		},

		getCustomFieldOptions: function(fName, containerId){
			this.customFieldOptions = {
				"parent_div_class"      : "" ,
				"main_element_type"     : "li",
				"label_class"           : "",
				"label_parent_class"    : "",
				"element_class"         : "",
				"element_parent_class"  : "",
				"container"             : "#"+containerId,
				"form_name"             : fName,
				"options_wrapper"       : true,
				"drag_drop_field"       : true,
				"dependent_hide"        : true,
				"enabled"               : false,
				"replace_container"     : false,
				"level"                 : 1,
				"dropdown_blank"        : false,
				"ignore_required"       : true
			};
		},
	
		genericFormBuilder: function(fields) {
			var self = this;
			var field_options;
			jQuery.each(fields,function(index,field){
				jQuery.extend(true, field, {"custom_dom_type":"custom_"+field.dom_type});
				field_options = JSON.parse(field.field_options);
				field.field_options = field_options;
				// Adding class to agent default fields to disable drag-and-drop
				self.customFieldOptions.parent_div_class = field.agent_default_field ? 'agent-default-field' : '';

				users_generic_form_builder.init_cf(field, self.fieldMap, jQuery.extend(true, { buildBotNode: false }, self.customFieldOptions) ,"");
			});
		},
	
		initGenericCustomFields: function(formName, fgFieldsContainerId){
			var custom_fields_init_data = {
				formContainer: $("form#updateform_"+formName),
				dialogContainer: $("div#NewCustomFieldsDialog_"+formName),
				propertiesContainer: $("#ItemFieldProperties_"+formName),
				displayContainer: $("#"+fgFieldsContainerId),
				fieldTemplate: this.fieldTemplate,
				custom_field_options: this.customFieldOptions,
				custom_field_type_map: this.fieldMap,
				custom_field_type_map_inverse: this.fieldMapInverse,
				custom_fields_container_class: '.fg-fields-container-'+formName,
				sortingConfirmModal: this.fieldSortAcrossGroupConfirmModal.bind(this),
				checkFieldCountCallBack: this.checkFieldCountCallBack.bind(this)
			};
			var genericCustomFields = new GenericCustomFields(custom_fields_init_data);
			var detachPropertiesPopupEvents = this.fieldGroupInstances[formName].length === 0;
			genericCustomFields.init(detachPropertiesPopupEvents);
			this.fieldGroupInstances[formName].push(genericCustomFields);
		},

		/* This method is used to sort the field group instance as per the field group appearence in ui
			to position all fields in order to sent the ordered fields to backend */
		sortFieldGroupInstances: function(formName) {
			var self = this;
			var sortedInstances = [];
			var fieldGroupInstance;
			jQuery('#'+formName+'_custom_field > li').each(function(index, fieldGroup){
				// Iterate the field groups in the dom and find the instance of the each field group and push it to the sortedInstances array
				fieldGroupInstance = self.fieldGroupInstances[formName].find(function(instance){
					var instaceFieldGroupId = jQuery(instance.displayContainer).closest('li.fg-container').data('fg-info').id;
					var domFieldGroupId = jQuery(fieldGroup).data('fg-info').id;
					return instaceFieldGroupId === domFieldGroupId;
				});
				sortedInstances.push(fieldGroupInstance);
			});
			this.fieldGroupInstances[formName] = sortedInstances;
		},
	
		/* Get all fields in the field groups of agent / requester using the stored instance */
		getFullCustomFieldJson: function(isRequesterFormActive) {
			var allfields = [];
			var fieldsToSkip = ['primary_email'];
			var formName = isRequesterFormActive ? this.formNames[0] : this.formNames[1];
			var nextPosition = 0;
			var fields = [];
			this.sortFieldGroupInstances(formName);
			this.fieldGroupInstances[formName].forEach(function(fieldGroupInstance){
				nextPosition = allfields.length;
				fields = fieldGroupInstance.getCustomFieldJson(nextPosition, fieldGroupInstance.displayContainer, fieldsToSkip);
				allfields = allfields.concat(fields);
			});
			return allfields;
		},
	
		formSubmit: function(){
			var self = this;
			jQuery(document).on(self.nsEvents.click, '.save-custom-form', function(e){
				e.preventDefault();
				var isRequesterFormActive = jQuery("#requesterFields").hasClass('active');
				var $form;
				if(isRequesterFormActive){
					$form = jQuery('form#updateform_requester');
				} else {
					$form = jQuery('form#updateform_agents');
				}
				var jsonData = self.getFullCustomFieldJson(isRequesterFormActive);
				$form.find("#field_values").val(jsonData.fs_toJSON());
				this.value = I18n.t("js_translations.saving");
				if($form.valid()) {
					$form.submit();
				}
			});
		},
	
		getAgentFormFields: function() {
			var self = this;
			jQuery(document).on(self.nsEvents.click,'#agentFieldsTab', function(e){
				if (!self.agentFieldsRendered) {
					var fieldGroups = [], fields = [], formName = self.formNames[1];
					jQuery.ajax({
						type: 'GET',
						contentType: "application/json",
						url: '/agents/fields?include=user_field_groups',
						success: function(data) {
							self.defaultEmailField.field_options = ItilUtil.jsonStringifyWrapper(self.defaultEmailField.field_options);
							fields = [self.defaultEmailField].concat(data.fields);
							fieldGroups = data.user_field_groups;
							self.listFieldGroups(fields, fieldGroups, formName);
							self.afterFieldsRender();
							self.handleFieldGroupsSort(formName);
						}
					});
					self.agentFieldsRendered = true;
				}
			});
		},
	
		setActiveTab: function(tabId) {
			if(tabId === 'agentFields') {
				this.tab.activeTab = 'agentFields';
				this.tab.inActiveTab = 'requesterFields';
				this.formName = this.formNames[1];
			} else {
				this.tab.activeTab = 'requesterFields';
				this.tab.inActiveTab = 'agentFields';
				this.formName = this.formNames[0];
			}
		},
	
		changeTab: function(tab){
			var self = this;
			self.setActiveTab(tab);
			jQuery('.nav-tabs li,.tab-content .tab-pane').removeClass('active');
			jQuery("#"+tab).addClass('active');
			jQuery("#"+tab+"Tab").parent('li').addClass('active');
		},

		detachEvents: function(){
			jQuery(document).off('.'+this.eventNamespace);
		},

		// Existance validation for Field group name
		bindValidators: function() {
			var self = this;
			jQuery.validator.addMethod("uniqueName", function(value, element, param) {
				var fgId = jQuery('#fg-sidepane-trigger').attr('data-fgId');
				return self.isExistingFieldGroupName(value, fgId);
			}, I18n.t('js_translations.user_field_groups.validation.unique_name'));
		  	jQuery.validator.addClassRules("uniqueName", { uniqueName: true });
		},

		// This method iterates the field group names from the field group containers present in the DOM
		// and check for the existance of the given name.
		// During edit, it skips the current field group.
		isExistingFieldGroupName: function(name, skipId) {
			var fgContainers = jQuery('#requesterFields .fg-container');
			for(var i = 0; i < fgContainers.length; i++) {
				var fgContainer = jQuery(fgContainers[i]);
				if(skipId && fgContainer.attr('data-fg-id') === skipId) {
					continue;
				}
				if(fgContainer.attr('data-fg-name') === name) {
					return false;
				}
			}
			return true;
		},

		// This checks for the count of the field group containers persent in the DOM 
		// and if it exeedes the max_field_groups_count, it disables the new field group link and adds a tooltip.
		// This is done during the initial render and New field group creation.
		checkFieldGroupsCount: function() {
			var fgCount = jQuery('#requesterFields .fg-container').length;

			if(fgCount >= this.max_field_groups_count) {
				jQuery('.add-new-fg').addClass('tooltip')
				.attr('title', I18n.t('js_translations.user_field_groups.max_count_reached', {count: this.max_field_groups_count}))
				.attr('disabled', true);
			}
		},
	
		bindEvents: function(){
			var self = this;

			// Field group expand/collapse button click callback
			jQuery(document).on(self.nsEvents.click, '.fg-header', function(e){
				// Prevent collapse/expand when clicked on header privilege info popup
				if(e.target.class === 'fg-visibility-info' || jQuery(e.target).parents('.fg-visibility-info').length) {
					return;
				}
				var $fgContainer = jQuery(this).closest('.fg-container');
				$fgContainer.toggleClass('collapsed');
			});

			jQuery("a[data-toggle='tabs']").on(self.nsEvents.click, function(){
			if(!JSON.parse(localStorage.getItem('isFormModified'))) {
				var activateTab = jQuery(this).data('content');
				self.changeTab(activateTab);
			} else {
				ItilUtil.showFDPrompt($("#users_form_submit_confirm"));
			}
			});
	
			jQuery(document).on(self.nsEvents.click, '#save-users-warning-msg-submit', function(){
				self.changeTab(self.tab.inActiveTab);
				window.location.reload();
			});

			// Before dragging field group collapse all field groups
			jQuery(document).on(self.nsEvents.mousedown, '.ficon-reorder1:not([disabled])', function(e) {
				jQuery('.fg-container').addClass('collapsed');
				
				var isElementInView = function(element) {
					var elementRect = element.getBoundingClientRect();
					var offsetTop = 358; // Top headers total height
					// Check if the element is fully visible
					var isVisibleinView = elementRect.top >= offsetTop;
					return isVisibleinView;
				}

				var scrollToCenterInViewportIfNeeded = function(targetElement) {
					if (!isElementInView(targetElement)) {
						// If the element is not fully visible, scroll to field which should visible in center within the viewport
						var elementRect = targetElement.getBoundingClientRect();
						// Calculate the scroll position to center the element in the viewport
						var scrollTop = window.scrollY + elementRect.top - (window.innerHeight / 2) + (elementRect.height / 2);
						window.scrollTo({ top: scrollTop, left: 0 });
					}
				}

				scrollToCenterInViewportIfNeeded(e.target);
			});

			jQuery(document).on(self.nsEvents.click, '.show-more-roles', function(){
				jQuery(this).addClass('hide').siblings('.more-roles').removeClass('hide');
			});

			var $popup;
			jQuery(document).on(self.nsEvents.mouseover, '.visibility-icon', function(){
				$popup = jQuery(this).next('.fg-visibility-info');
				// Invisibly show the popup so its true height can be calculated
				$popup.addClass('make-popup-hidden')
				// Remove previously added css top property to redetermine it
				$popup.removeAttr('style');
				// Determine whether the popup was appeared below window based on current scroll position
				// element top from window + element height > window visible area height + window scroll top
				if ($popup.offset().top + $popup.outerHeight() > jQuery(window).innerHeight() + jQuery(window).scrollTop()){
					$popup.css({ top: jQuery(this).position().top - $popup.outerHeight() + 38 });
				}
				// Make the popup visible
				$popup.removeClass('make-popup-hidden');
			});

			// fgSidepaneTrigger is a hidden element which is used to trigger the sidemodal from different sources (new link, edit buttons)
			// When creating/editing a field group, this element is set with the current field group data and performed click using script 
			// and values are consumed by the sidemodal.
			// Same applies for delete. But as this is a modal dialog, different trigger is used.
			var fgSidepaneTrigger = jQuery('#fg-sidepane-trigger');
			var fgDeleteTrigger = jQuery('#fg-delete-trigger');

			jQuery(document).on(self.nsEvents.click, '.add-new-fg', function() {
				// new field group click
				fgSidepaneTrigger.attr('data-action', 'create').trigger('click');

				jQuery('#addUpdateFGModal').find('.modal-title').text(I18n.t('js_translations.user_field_groups.new_field_group'));
				
				// setting default value for visiblilty (All admins)
				jQuery('#fgAccess').val('1').trigger('change');
			});

			jQuery(document).on(self.nsEvents.click, '.fg-edit', function(e) {
				e.stopPropagation();
				// edit field group click
				var fgInfo = JSON.parse(jQuery(this).closest('li').attr('data-fg-info'));
				fgSidepaneTrigger.attr({'data-action': 'update', 'data-fgId': fgInfo['id']}).trigger('click');

				jQuery('#addUpdateFGModal').find('.modal-title').text(I18n.t('js_translations.user_field_groups.edit_field_group'));
				
				// setting field group values in the sidemodal form
				jQuery('#fgName').val(fgInfo['label']);
				jQuery('#fgAccess').val(fgInfo['visibility']).trigger('change');
				jQuery('#view_access_role_ids').val(JSON.parse(fgInfo['view_access_role_ids'])).trigger('change');
				jQuery('#edit_access_role_ids').val(JSON.parse(fgInfo['edit_access_role_ids'])).trigger('change');
			});

			jQuery(document).on(self.nsEvents.click, '.fg-delete', function(e) {
				e.stopPropagation();
				// delete field group click
				var fgId = jQuery(this).closest('li').attr('data-fg-id');
				var fgName = jQuery(this).closest('li').attr('data-fg-name');
				fgDeleteTrigger.attr({'data-fgId': fgId, 'data-fg-name': fgName}).trigger('click');
				jQuery('#fgNameDelete').attr('placeholder', fgName);
			});

			// Whe the sidemodal opens, we format the select2 dropdown options with the icon and option text.
			jQuery(document).on('shown.bs.modal.'+self.eventNamespace, '#addUpdateFGModal', function() {
				var format = function(option) {
					var optionEle = jQuery(option.element);
					return '<div class="visibility-icon ' + optionEle.data('visibility') + ' mr10"> <span class="' + optionEle.data('icon') + '"></span> </div>' 
												+ option.text.trim();
				}
	
				jQuery('#fgAccess').select2({
					formatResult: format,
					formatSelection: format
				});
			});

			jQuery(document).on(self.nsEvents.change, '#fgAccess', function() {
				var showRoles = jQuery(this).val() === '2';	// Specific admin roles
				jQuery('.fg-access-roles').toggle(showRoles);
			});

			jQuery(document).on(self.nsEvents.submit, '#fgForm', function(event) {
				event.preventDefault();
				var formData = jQuery('#fgForm').serializeJSON();
				delete formData.authenticity_token;
				formData.visibility = +formData.visibility;
				formData.view_access_role_ids = formData.visibility !== 1 && formData.view_access_role_ids && formData.view_access_role_ids.map(Number) || [];
				formData.edit_access_role_ids = formData.visibility !== 1 && formData.edit_access_role_ids && formData.edit_access_role_ids.map(Number) || [];

				var action = fgSidepaneTrigger.attr('data-action');
				if(action === 'create') {
					self.createFieldGroup(formData);
				} else {
					var fgId = fgSidepaneTrigger.attr('data-fgId');
					self.updateFieldGroup(formData, fgId);
				}
			});

			jQuery(document).on(self.nsEvents.keyup, '#fgNameDelete', function() {
				var enteredFGName = jQuery(this).val();
				var fgName = fgDeleteTrigger.attr('data-fg-name');
				// the following condition is to determine to add (true) or to remove (false) the 'disabled' class
				jQuery('#deleteFGModal-submit').toggleClass('disabled', enteredFGName !== fgName);
			});

			jQuery(document).on(self.nsEvents.submit, '#fgDeleteForm', function(event) {
				event.preventDefault();
			});

			jQuery(document).on(self.nsEvents.click, '#deleteFGModal-submit', function() {
				self.deleteFieldGroup(fgDeleteTrigger.attr('data-fgId'));
			});

			$(document).on('shown.bs.modal.'+self.eventNamespace, '#itil_confirm_target.field-move-confirm', function(e){
				jQuery('#field-settings-change-info #uf-name').text(ItilUtil.unEscapeSpecialChars(self.currentMovedFieldData.label));
			});

			jQuery(document).on('pjax:start.'+self.eventNamespace, function() {
				jQuery(document).off('.'+self.eventNamespace);
			});
			
		},

		deleteFieldGroup: function(fgId) {
			var self = this;
			privateApiAjax({
				url: API_V2_PATH + '/user-field-groups/' + fgId,
				type: 'DELETE',
				contentType: "application/json",
				success: function() {
					toastr.success(I18n.t('js_translations.user_field_groups.deleted'));
					jQuery('#deleteFGModal').modal('hide');
					jQuery('[data-fg-id="' + fgId + '"]').remove();

					// On successful deleting of the field group, we save the user fields form.
					// This effectivley saves the changes and refresh the page there by rendering the form again.
					// This is to deal with the re-ordering of the fields of the subsequent field groups.
					// We don't manually update. We let the initial render takes care of it.
					jQuery('.save-custom-form').trigger('click');
				},
				error: function(err) {
					self.handleError(err);
				}
			});
		},

		createFieldGroup: function(formData) {
			var self = this;
			privateApiAjax({
				url: API_V2_PATH + '/user-field-groups',
				type: 'POST',
				contentType: "application/json",
				data: ItilUtil.jsonStringifyWrapper(formData),
				success: function(response) {
					toastr.success(I18n.t('js_translations.user_field_groups.created'));
					jQuery('#addUpdateFGModal').modal('hide');

					var fg = response.user_field_group;
					// appending in requester form
					self.appendFieldGroup(self.formNames[0], fg);

					if(self.agentFieldsRendered) {
						// appending in agents form when agentFieldsRendered
						self.appendFieldGroup(self.formNames[1], fg);
					}

					self.checkFieldGroupsCount();	// to disable new link if the max fg count is reached.
				},
				error: function(err) {
					self.handleError(err);
				}
			});
		},

		appendFieldGroup(formName, fg) {
			this.addRoleInfo(fg);

			var newFGHtml = HBSUtils.getPartials('user_fields')['_field_group']({
				fg: fg,
				formName: formName
			});
			var fieldGroupsContainer = jQuery('#'+ formName +'_custom_field');
			fieldGroupsContainer.append(newFGHtml);

			var fieldsContainer = jQuery(newFGHtml).find('.fg-fields-container-'+ formName);
			var fgFieldsContainerId = fieldsContainer.attr('id');
			// sending empty array for fields to insert the newly created group.
			this.initFormBuilder([], formName, fgFieldsContainerId);
		},

		updateFieldGroup(formData, fgId) {
			var self = this;
			privateApiAjax({
				url: API_V2_PATH + '/user-field-groups/' + fgId,
				type: 'PUT',
				contentType: "application/json",
				data: ItilUtil.jsonStringifyWrapper(formData),
				success: function(response) {
					toastr.success(I18n.t('js_translations.user_field_groups.updated'));
					jQuery('#addUpdateFGModal').modal('hide');

					var fg = response.user_field_group;
					self.addRoleInfo(fg);

					var fgContainer = jQuery('.fg-container-' + fg.id);	// Will be two containers. one each in agnet and requester forms.
					fgContainer.find('.fg-info').text(fg.label);
					var fgVisibilityInfoHtml = HBSUtils.getPartials('user_fields')['_visibility_info']({
						fg: fg
					});
					fgContainer.find('.fg-visibility').html(fgVisibilityInfoHtml);
					fgContainer.closest('li').attr('data-fg-name', fg.label);
					fgContainer.closest('li').attr('data-fg-info', ItilUtil.protoJSONStringify(fg));
				},
				error: function(err) {
					self.handleError(err);
				}
			});
		},

		handleError(err) {
			err_msg = JSON.parse(err.responseText)
			err_msg = (err_msg.errors && err_msg.errors[0]) || err_msg;
			if (err_msg.message){
				toastr.error(err_msg.message)
			} else {
				toastr.error(I18n.t('js_translations.common.something_went_wrong'))
			}
		},

		/* 
			This method will be used to show two things
			1. we will show confirmation popup, when we move a field from one field group to another
			2. we will show error toaster message when we move a default field to another group
		*/
		fieldSortAcrossGroupConfirmModal: function(fieldInfo, $sortable, gcInstance){
			var $field = jQuery(fieldInfo.item);
			var fieldData = $field.data('raw');
			var fieldNewContainer = $field.closest('ul[id^="fg-fields-container-"]');
			var fieldOldContainer = jQuery('li.draggingfield').closest('ul[id^="fg-fields-container-"]');
			var fieldNewContainerData = fieldNewContainer.closest('li.fg-container').data('fg-info');

			if(fieldNewContainer[0].id != fieldOldContainer[0].id) {
				if($field.hasClass('default-field')) {
					$sortable.sortable('cancel');
					ItilUtil.showToastr(I18n.t('js_translations.user_field_groups.default_field_can_not_be_moved'), 'error');
				} else {
					$field.addClass('field-group-changed');
					this.currentMovedFieldData = fieldData;
					/*
						We use a placeholder for the field name here. When showing the modal, we will insert the actual content inside the specific span.
					   This is because sometimes the field name contains HTML tags that would be executed if inserted directly, so we insert the field name as text later when displaying in the modal.
					*/
					var settingsInfo = I18n.t('js_translations.user_field_groups.access_settings_change', { field_name: '<span id="uf-name"></span>', field_group_name: fieldNewContainerData.label });
					var content = '<p class="fg-change-confirm-info-1 mb20" id="field-settings-change-info">'+settingsInfo+'</p>'+'<p class="fg-change-confirm-info-2 mb12">'+I18n.t('js_translations.user_field_groups.update_position')+'</p>';
					this.sortingConfirmModal($sortable, content, fieldInfo, gcInstance);
				}
			}
		},

		// Disable or enable the field group sort based on the fields count in the field group
		checkFieldCountCallBack: function($displayContainer) {
			var $fieldGroup = $displayContainer.closest('li.fg-container');
			var fieldGroupData = $fieldGroup.data('fg-info');
			var fieldGroupFields = $displayContainer.find('> li').filter(function(index, li){ return jQuery(li).css('display') != 'none' });
			if(!fieldGroupData.default) {
				if(fieldGroupFields.length === 0) {
					$fieldGroup.addClass('unsortable').find('.ficon-reorder1')
						.addClass('disabled')
						.removeAttr('data-original-title')
						.attr('title', I18n.t('js_translations.user_field_groups.group_can_not_reorderd'));
				} else {
					$fieldGroup.removeClass('unsortable').find('.ficon-reorder1')
						.removeClass('disabled')
						.removeAttr('data-original-title')
						.attr('title', I18n.t('js_translations.workflows.reorder.label'));
				}
			}
		},
	
		redirectToAgentTab: function(){
			var hashPath = window.location.hash;
			if(hashPath === '#agentsField') {
				jQuery('#agentFieldsTab').trigger('click');
				this.changeTab('agentFields');
			} 
		},

		hideCheckIconOnSecondaryEmail: function() {
			if(this.formName === this.formNames[0]) {
				var isSecondaryEmail;
				jQuery(document).on(this.nsEvents.click, '.fg-fields-wrapper > ul > li', function() {
					isSecondaryEmail = $(this).find('input[type=email]').length > 0;
					jQuery('#ItemFieldProperties_requester .checkbox-section').toggleClass('hideTickIcon', isSecondaryEmail);
				});
			}
		},

		handleFieldGroupsSort: function(formName) {
			var self = this;
			var $fieldGroupsContainer = jQuery('#'+formName+'_custom_field');
			$fieldGroupsContainer
				.smoothSort({
					revert: true,
					items: 'li.fg-container:not(.unsortable)',
					scroll: true,
					handle: ".ficon-reorder1:not([disabled])",
					start: function(ev, ui) {
						var fgInfo = ui.item.data('fg-info');
						var $ph = $fieldGroupsContainer.find('.ui-sortable-placeholder');
						// Add the below class too show the disabled view for the first 2 default field group
						$fieldGroupsContainer.addClass('disable-default-fg');
						$ph.addClass("parent-drag formServeSortPlaceholder");
						$ph.html('<div class="ui-dragging-text">'+((fgInfo.label.length > 23) ? fgInfo.label.substr(0,21)+".." : fgInfo.label)+'</div>');
					},
					stop: function(ev, ui) {
						var $draggingGroup = $fieldGroupsContainer.find('.draggingfield')
						var draggingGroupData = $draggingGroup.data('fg-info');
						var nextSiblingGroupData = $draggingGroup.next() && $draggingGroup.next().data('fg-info');
						var prevSiblingGroupData = $draggingGroup.prev() && $draggingGroup.prev().data('fg-info');
						$fieldGroupsContainer.removeClass('disable-default-fg');
						/* When the draggged element is dropped next or previous to its current position it treated as position changed, but it is not,
							so checking the next or previous sibling data to verify whether they are different position to show the confirmation popup */
						if((nextSiblingGroupData && nextSiblingGroupData.id == draggingGroupData.id) || (prevSiblingGroupData && prevSiblingGroupData.id == draggingGroupData.id)) return;
						var $field = jQuery(ui.item);
						$field.addClass('field-group-changed');
						var content = '<p class="fg-change-confirm-info-1 mb20">'+I18n.t('js_translations.user_field_groups.field_group_updated')+'</p>'+'<p class="fg-change-confirm-info-2 mb12">'+I18n.t('js_translations.user_field_groups.update_field_group_position')+'</p>';
						self.sortingConfirmModal($fieldGroupsContainer, content, ui);
						localStorage.setItem("isFormModified", true);
						
					}
				}).droppable();
		},

		sortingConfirmModal: function ($sortable, content, ui, gcInstance) {
			var $field = jQuery(ui.item);
			ItilUtil.createConfirmModal({
				title: I18n.t('js_translations.user_field_groups.please_confirm'),
				content: content,
				backdrop: 'static',
				keyboard: false,
				submit_label: I18n.t('js_translations.proceed'),
				classes: gcInstance ? 'field-move-confirm' : '',
				confirmCallback: function(){
					$field.removeClass('field-group-changed');
				},
				cancelCallback: function(){
					if(gcInstance) {
						/* This block is used when we drop a field in empty field group from other field group and if we cancel the sorting,
							we need to show the empty field group container */
						var $fieldsContainer = $field.closest('ul.accordion');
						var hasOneField = $fieldsContainer.find('> li').filter(function(index, li){ return jQuery(li).css('display') != 'none' }).length == 1; 
						if(hasOneField) {
							$fieldsContainer.removeClass('stuffed');
						}
					}
					$field.removeClass('field-group-changed');
					$sortable.sortable('cancel');
					// Check the fieldCount of container where we dragged the field
					gcInstance && gcInstance.checkFieldCount();
				}
			});
		}
	};
}(window.jQuery));
