function JourneyFormActivity(ctx) {

  this.getActivityDetailsApiUrl = API_URLS.journey_requests.getActivityDetails;
  this.getTaskFormConfigApiUrl = API_URLS.journey_requests.getTaskFormConfig;
  this.getJourneyDataApiUrl = API_URLS.journey_requests.getTaskJourneyData;
  this.getTaskDetailsApiUrl = API_URLS.journey_requests.taskFormData;
  // Task-scoped catalog item API (no portal workspace scoping) only when ITSM multiple portals is enabled;
  // otherwise keep legacy /support/v2/catalog/items/:id (and guest /support/guests/catalog_items/:id).
  this.useTaskScopedCatalogItemApi = !!PORTAL.esm_multiple_portals_itsm;
  this.getServiceItemConfigApiUrl = this.useTaskScopedCatalogItemApi
    ? API_URLS.journey_requests.getTaskCatalogItemShow
    : API_URLS.catalog.show;
  this.serviceItemBusinessRulesApiUrl = API_URLS.business_rules.service_request;
  this.evaluateBusinessRulesApiUrl = API_URLS.business_rules.users;

  if (PORTAL.is_guest_user) {
    this.getActivityDetailsApiUrl = API_URLS.journey_requests.getGuestActivityDetails;
    this.getTaskFormConfigApiUrl = API_URLS.journey_requests.guestTaskFormConfig;
    this.getTaskDetailsApiUrl = API_URLS.journey_requests.guestTaskFormData;
    this.getJourneyDataApiUrl = API_URLS.journey_requests.getGuestTaskJourneyData;
    this.getServiceItemConfigApiUrl = this.useTaskScopedCatalogItemApi
      ? API_URLS.guest_portal.task_catalog_items
      : API_URLS.guest_portal.catalog_items;
    this.serviceItemBusinessRulesApiUrl = API_URLS.guest_portal.business_rules.service_request;
    this.evaluateBusinessRulesApiUrl = API_URLS.guest_portal.business_rules.users;
  }

  this.field_type_map = FORM_OPTIONS.field_type_map;
  this.custom_opts = {
    "main_element_type": "div",
    "replace_container": false,
    "dropdown_blank": true,
    'applyCharacterLimitForUrl': true,
    "module": "journey",
    "maxAttachmentLimit": FORM_OPTIONS.max_attachment_size_limit,
    onAttachmentChange: function (serviceItemId) {
      var brExecutor = BRExecutorRegistry.getExecutorByItemId(serviceItemId);
      if (brExecutor) {
        brExecutor.executeBusinessRules(String(serviceItemId));
      }
    }
  };

  this.custom_opts_activity_form = Object.assign({}, this.custom_opts, {
    "container": "#activity-data-form-fields",
    "parent_container": "#activity-data-form-fields",
    "config_id": ctx.params.taskId,
    "is_value_mapping": true,
    "isTwoColumnLayout": true,
  });
  this.hasBothForms = false;

  this.journeyDataTitle = I18n.t('portal.journey.journey_data');
  this.currency = PORTAL.currency;
  this.LOOKUP_FIELD_TYPES = {
    SINGLE_SELECT_LOOKUP_FIELD: 501,
    MULTI_SELECT_LOOKUP_FIELD: 502
  };

  this.serviceItemsCount = 0;
  this.serviceItemDataMap = {};
  this.serviceItemDataById = {};
  this.isServiceFormRendered = false;
  this.serviceItemFieldChoiceMap = {};

  this.businessRuleScriptLoaded = false;
  this.isBusinessRulesEnabled = FEATURES.business_rules && TEMP_FLAGS.esm_jnys_br_for_sr_items;

  this.validateOptions = DynamicFormBuilder.validateOptions;

  this.ctx = ctx;
  if (hasAccess(ctx)){
    this.init();
  } else {
    page.redirect(PAGE_URLS.home);
  }
}

JourneyFormActivity.prototype = {
  init: function () {
    setPageName(this.ctx);
    const self = this;

    var queryParams = new URLSearchParams(window.location.search);
    this.isNavigatedFromCompleteActionItems = (queryParams.get('source') === 'action_items');

    self.isTaskDetailsPage = self.ctx.params.taskId && !self.ctx.params.activityId;
    self.isRedirectedFromAgentPortal = self.ctx.pathname.includes('sr_form');
    $(PAGE_MAIN).html(PAGES_TEMPLATES.journey_form_activity({
      requestDetailsRoutePath: self.getRedirectPath()
    }));
    self.$journeyFormActivity = jQuery("#journey-form-activity").addClass('loading');
    self.$activityForm = jQuery("#activity-form").addClass('loading');
    self.$journeyData = jQuery("#journey-data-section").addClass('loading');
    self.serviceFormWrapper = $('.service-form-wrapper');
    self.serviceFormWrapper.attr('id', 'service-request-container');

    // For old urls which might be redirected from the customers email, it will try to take to the task details page, 
    // so we need to redirect to the complete action items page. Note: all detail views are activity details pages.
    // Also, if the activity id is not present or is not a number, then we need to redirect to the complete action items page.
    var isActivityIdNotPresent = !this.ctx.params.activityId || (isNaN(parseInt(this.ctx.params.activityId)));
    if(isActivityIdNotPresent){
      page.redirect(`${PAGE_URLS.complete_action_items}?type=journey_tasks&page=1&per_page=10&filter_view=pending`);
      return;
    }

    if (self.isTaskDetailsPage) {
      self.fetchTaskInfo(self.ctx.params.taskId, true);
    } else {
      var getActivityDetailsApiUrl = self.getActivityDetailsApiUrl.replace('[request_id]', this.ctx.params.reqId).replace('[activity_id]', this.ctx.params.activityId);

      performServerCall({
        url: getActivityDetailsApiUrl,
        type: "GET",
        getPageData: true
      }).then(function (response) {
        self.activityDetails = response.journey_request_activity;
        self.journeyRequest = response.journey_request;
        self.journeyRequestMeta = response.meta;
        self.fetchTaskInfo(self.activityDetails.data.display_id);
        self.renderActivityHeader();
      }).catch(function (error) {
        if (error.status == 400) {
          notFound();
        }
      });
    }
  },

  getRedirectPath: function() {
    var queryParams = '';
    queryParams = `page=1&per_page=10&filter_view=pending`;
    if (PORTAL.is_guest_user) {
      var queryParams = new URLSearchParams(window.location.search);
      return `${PAGE_URLS.journeys_guest_action_items}?token=${queryParams.get('token')}`;
    } else {
      if (this.isRedirectedFromAgentPortal) {
        return PAGE_URLS.home;
      } else if (this.isTaskDetailsPage || this.isNavigatedFromCompleteActionItems) {
        return `${PAGE_URLS.complete_action_items}?type=journey_tasks${queryParams ? `&${queryParams}` : ''}`;
      }
      return `${PAGE_URLS.journey_requests}/${this.ctx.params.reqId}`;
    }
  },

  setActivityRbac: function() {
    var self = this;
    var meta = self.journeyRequestMeta || {};

    // If the logged in user is not the assignee of the task i.e. the journey owner is accessing the task, then we need to check if the journey owner has the privileges (as per RBAC) and permission (can update for task in global settings) to update the task form data.
    var userPrivileges = meta && meta.privileges ? meta.privileges : [];
    var userPermissions = meta && meta.permissions ? meta.permissions : [];
    var canUserUpdate = userPrivileges.includes('EDIT_JOURNEY_REQUESTS') && userPermissions.includes('EDIT_JOURNEY_REQUEST_ACTIVITY');

    // For a requester, editing will be allowed if the activity is in progress. Once completed, it will be non-editable. For an agent (journey owner), he can update both data form and service form if the activity is in progress and the agent has can update privilege as per RBAC and global settings. Once completed, only data form will be editable.
    var isActivityInProgress =  self.taskFormData && self.taskFormData.status === 1;
    var isLoggedInUserTaskAssignee = (USER_INFO && USER_INFO.user_id === self.taskFormData.owner_id); // to check if the logged in user is the task assignee or not (if not then the user may be journey owner)
    // canUserUpdate is for mvp until the time agent portal has service item update functionality.

    var isFormDataEditable = self.journeyRequest.status === 'IN_PROGRESS' || (self.journeyRequest.status === 'COMPLETED' && isActivityInProgress);

    self.canUpdateFormData = isLoggedInUserTaskAssignee ? isActivityInProgress : canUserUpdate && isFormDataEditable; // Used only for data form

    // When the user redirects from agent portal then we have to always allow the data form edit. Service form will be editable only if the activity is not completed
    var isJREditable = ['IN_PROGRESS', 'COMPLETED'].includes(self.journeyRequest.status);
    self.canUpdateServiceFormData = (isLoggedInUserTaskAssignee || canUserUpdate) && isActivityInProgress && isJREditable; // used only for service form update
    
    self.isReadOnlyForm = !self.canUpdateFormData && !self.canUpdateServiceFormData;
  },

  setTaskRbac: function() {
    var self = this;
    var isActivityInProgress =   self.taskFormData.status === 1; // Task is in Open state
    self.canUpdateFormData = isActivityInProgress;

    self.canUpdateServiceFormData = isActivityInProgress;
    self.isReadOnlyForm = !self.canUpdateFormData && !self.canUpdateServiceFormData;
  },

  fetchTaskInfo: function(taskId, isTaskView) {
    var self = this;

    var formConfigPromise = performServerCall({
      url: self.getTaskFormConfigApiUrl.replace('[task_id]', taskId),
      type: "GET",
    }).then(function (response) {
      self.taskFormConfig = response;
    })
    .catch(handleError)
    .finally(function(){
      self.$activityForm.removeClass('loading');
      self.submitFormBtn = jQuery('.submit-activity-form');
    });
    const formDataPromise = self.fetchFormData(taskId);

    const promises = [getServiceItemLocations(self), formConfigPromise, formDataPromise];
    Promise.all(promises).then(function (responses) {
      self.custom_opts_activity_form['location_lf_options'] = responses[0];
      self.custom_opts['location_lf_options'] = responses[0];
      if (isTaskView) {
        self.setTaskRbac();
        self.renderTaskHeader();
      } else {
        if (PORTAL.is_guest_user) { // Because for a guest user we don't have logged in user info
          self.setTaskRbac();
        } else {
          self.setActivityRbac();
        }
      }

      self.editMode = self.taskFormData.status === 3; // task status is completed means form is being edited.
      self.taskFormData = self.formatFormData(self.taskFormConfig, self.taskFormData);
      self.renderForm(taskId);
    });

    performServerCall({
      url: self.getJourneyDataApiUrl.replace('[request_id]', this.ctx.params.reqId).replace('[task_id]', taskId),
      type: "GET",
      getPageData: true
    }).then(function (response) {
      self.journeyData = self.formatJourneyData(response);
      self.renderJourneyData();
    });
  },

  formatFormData: function (formConfig, formData) {
    var self = this;
    var fieldMap = this.generateFieldMap(formConfig);
    var customFields = formData && formData.custom_fields;

    if (!customFields) return formData;

    jQuery.each(customFields, function (fieldName, value) {
      var field = fieldMap[fieldName];
      var type = field && field.type;

      if (type === self.LOOKUP_FIELD_TYPES.SINGLE_SELECT_LOOKUP_FIELD && value) {  // single select lookup field
        customFields[fieldName] = {
          id: value.id,
          name: value.value
        };
      } else if (type === self.LOOKUP_FIELD_TYPES.MULTI_SELECT_LOOKUP_FIELD && value && value.length > 0) {  // multi select lookup field
        var formattedArray = [];
        jQuery.each(value, function (_, entry) {
          formattedArray.push({
            id: entry.id,
            name: entry.value
          });
        });
        customFields[fieldName] = formattedArray;
      }
    });

    return formData;
  },

  generateFieldMap: function (formConfig) {
    var fieldMap = {};

    function extractFields(fields) {
      if (!fields) return;

      jQuery.each(fields, function (_, field) {
        fieldMap[field.name] = field;
        if (field.fields && field.fields.length > 0) {
          extractFields(field.fields);
        }
      });
    }

    extractFields(formConfig && formConfig.fields);

    return fieldMap;
  },

  renderTaskHeader: function() {
    const self = this;
    var isGuestUser = PORTAL.is_guest_user;
    var breadcrumbs = [];

    if (!isGuestUser) {
      breadcrumbs.push({
        url: PAGE_URLS.home,
        content: I18n.t('portal.home')
      }, {
        url: `${PAGE_URLS.complete_action_items}?type=journey_tasks`,
        content: I18n.t('portal.card.complete_items.title')
      }, {
        content: self.taskFormData.title,
        lastLink: true
      });
    } else {
      var queryParams = new URLSearchParams(window.location.search);
      breadcrumbs.push({
        url: `${PAGE_URLS.journeys_guest_action_items}?token=${queryParams.get('token')}`,
        content: I18n.t('portal.card.complete_items.title')
      }, {
        content: self.taskFormData.title,
        lastLink: true
      })
    }

    self.$journeyFormActivity.removeClass('loading');

    $("#activity-header").html(PARTIALS.journey_activity_header({
      breadcrumbs: {
        list: breadcrumbs
      },
      showBreadcrumbs: true,
      title: self.taskFormData.title,
      dueDate: getFormatedDate({
        datetime: self.taskFormData.due_date,
        formatType: 'dateTimeWithoutSecsAt',
        showTime: true
      })
    }));
  },

  renderActivityHeader: function() {
    const self = this;
    var breadcrumbs;
    if(!self.isRedirectedFromAgentPortal) {
      breadcrumbs = this.initBreadcrumbs();
    }

    self.$journeyFormActivity.removeClass('loading');

    $("#activity-header").html(PARTIALS.journey_activity_header({
      breadcrumbs: breadcrumbs,
      showBreadcrumbs: !self.isRedirectedFromAgentPortal,
      title: self.activityDetails.title,
      showStatusTag: self.activityDetails.status === "CANCELLED",
      status: self.activityDetails.status,
      dueDate: getFormatedDate({
        datetime: self.activityDetails.due_date,
        formatType: 'dateTimeWithoutSecsAt',
        showTime: true
      })
    }));
  },

  renderForm: function (taskId) {
    const self = this;
    self.attachEvents(taskId);
    $('#activity-form').validate(self.validateOptions);
    $("#activity-form-title").html(self.taskFormData.title);

    self.dataFormConfig = self.taskFormConfig.fields.find(function (field) { return field.field_class === 'ACTIVITY_FORM'});
    self.hasDataForm = !!self.dataFormConfig;

    self.serviceFormConfig = self.taskFormConfig.fields.find(function (field) { return field.field_class === 'SERVICE_FORM' });
    self.hasServiceForm = !!self.serviceFormConfig;

    self.setInitialView();
    self.hasDataForm ? self.renderDataForm() : self.renderServiceForm();

    triggerFSEvent({
      event: FSEVENTS.PAGEUPDATE,
      detail: {
        ctx: self.ctx,
        page: PAGE_NAME[self.ctx.routePath],
        data: self.taskFormConfig
      }
    });
  },

  setInitialView: function () {
    const self = this;
    self.hasBothForms = self.hasDataForm && self.hasServiceForm;
    if (!self.hasDataForm || !self.hasServiceForm) {
      self.$activityForm.find('.next-btn,.back-btn').hide();
    }
    self.setCurrentForm(self.hasDataForm ? 'data-form' : self.hasServiceForm ? 'service-form' : null);
  },

  setCurrentForm: function(formType) {
    const self = this;
    if(formType === 'data-form') {
      self.$activityForm.find('#activity-data-form-fields').show();
      self.serviceFormWrapper.hide();
      if(self.hasBothForms) {
        self.$activityForm.find('.next-btn').show();
        self.$activityForm.find('.submit-btn,.back-btn').hide();
      }
      else{
        self.$activityForm.find('.submit-btn').show();
      }
    } else if(formType === 'service-form') {
      self.$activityForm.find('#activity-data-form-fields').hide();
      self.serviceFormWrapper.show();
      if(self.hasBothForms) {
        self.$activityForm.find('.next-btn').hide();
        self.$activityForm.find('.submit-btn,.back-btn').show();
      } else {
        self.$activityForm.find('.submit-btn').show();
      }
    }
    if (self.isReadOnlyForm) {
      self.toggleUpdate(true);
    }
  },
  toggleUpdate: function(disable){
    this.$activityForm.find('.submit-btn').attr('disabled', disable);
  },

  renderJourneyData: function () {
    var isJourneyDataAvailable = this.journeyData.length > 0;
    this.$journeyData.removeClass('loading');
    this.$journeyData.toggleClass('no-journey-data', !isJourneyDataAvailable);

    $("#journey-data").html(PARTIALS.journey_data({
      fieldsData: this.journeyData,
      journeyDataTitle: this.journeyDataTitle,
      isJourneyDataAvailable: isJourneyDataAvailable
    }));
  },

  formatJourneyData: function (journeyData) {
    return journeyData.map((field) => {
      if (FORM_OPTIONS.field_type_map[field.field_type] === 'custom_attachment') {
        field.isAttachment = true;
      }
      field.field_label = DOMPurify.sanitize(field.field_label);

      var sanitizedFieldValue = DOMPurify.sanitize(field.field_value);
      field.value = sanitizedFieldValue ? sanitizedFieldValue : '-';

      return field;
    });
  },

  initBreadcrumbs: function () {
    var queryParams = '';
    if (this.isNavigatedFromCompleteActionItems) {
      queryParams = `type=journey_tasks&page=1&per_page=10&filter_view=pending`;
      var baseUrl = PORTAL.is_guest_user ? PAGE_URLS.journeys_guest_action_items : PAGE_URLS.complete_action_items;
      var list = [];
      if (!PORTAL.is_guest_user) {
        list.push({
          url: PAGE_URLS.home,
          content: I18n.t('portal.home')
        });
      } else {
        var queryParams = new URLSearchParams(window.location.search);
        queryParams += `&token=${queryParams.get('token')}`;
      }
      list.push({
        url: `${baseUrl}?${queryParams ? `${queryParams}` : ''}`,
        content: I18n.t('portal.card.complete_items.title')
      });
      list.push({
        content: this.activityDetails.title,
        lastLink: true
      });
      return {
        list: list
      };
    }

    return {
      list: [{
        url: PAGE_URLS.home,
        content: I18n.t('portal.home')
      },
      {
        url: PAGE_URLS.journey_requests,
        content: I18n.t('portal.home_tabs.journey')
      },
      {
        url: `${PAGE_URLS.journey_requests}/${this.journeyRequest.display_id}`,
        content: this.journeyRequest.title,
      },
      {
        content: this.activityDetails.title,
        lastLink: true
      }]
    };
  },

  attachEvents: function (taskId) {
    var self = this;

    self.$activityForm.find('.submit-activity-form').on('click', function (event) {
      event.preventDefault();
      var form = $('#activity-form');
      if (self.canUpdateFormData && form.valid() && self.formAttachmentFieldsValid()) {
        if(self.businessRuleScriptLoaded) {
          // This needs to run only when at least one service item has business rules.
          // Also, serializeJSON is available only when the business rule script is loaded.
          var requestedItemValues = form.serializeJSON()['requested_item_values'];
          if (requestedItemValues) {
            var hasBRException = false;
            Object.keys(requestedItemValues).forEach(function(itemId) {
              var brExecutor = BRExecutorRegistry.getExecutorByItemId(itemId);
              if (brExecutor) {
                hasBRException = brExecutor.executeValidationRules() || hasBRException;
              }
            });
            if (hasBRException) {
              return;
            }
          }
        }
        var formData = DynamicFormBuilder.prepareFormDataDTO(form);
        self.injectMandatoryDisabledValuesIntoFormData(formData);
        var payload = self.transformFormDataPayload(formData);
        self.saveFormData(payload, taskId);
      }
      // Placeholder for submit logic
    });

    self.$activityForm.find('.back-btn').on('click', function (event) {
      event.preventDefault();
      self.setCurrentForm('data-form');
    });

    self.$activityForm.find('.next-btn').on('click', function (event) {
      event.preventDefault();
      if(self.dataFormValid()) {
        self.setCurrentForm('service-form');

        if (!self.isServiceFormRendered) {
          self.renderServiceForm();
        }
      }
    });
  },

  // Data Form related methods placeholder
  renderDataForm: function () {
    const self = this;
    self.custom_opts_activity_form.read_only_form = !self.canUpdateFormData;

    // Clear container before rendering to prevent duplicate fields on re-navigation
    jQuery('#activity-data-form-fields').empty();

    if (self.dataFormConfig && self.dataFormConfig.fields && self.dataFormConfig.fields.length) {   
      var fields = DynamicFormBuilder.formatFieldType(self.dataFormConfig.fields);  
      jQuery.each(fields, function (_index, field) {
        DynamicFormBuilder.init_cf(field, self.custom_opts_activity_form,  self.taskFormData);
      });
    }
  },

  formAttachmentFieldsValid: function(){
    const self = this;
    var areFormAttachmentFieldsValid = true;
    if (typeof areAttachmentFieldsValid === 'function') {
      areFormAttachmentFieldsValid = areAttachmentFieldsValid(self.$activityForm, I18n.t("portal.validator.required"));
    }
    return areFormAttachmentFieldsValid;
  },

  dataFormValid: function(){
    const self = this;
    
    // Temporarily detach the service form fields
    var serviceFormFields = self.$activityForm.find('.service-form-wrapper');
    var previousSibling = serviceFormFields.prev();
    serviceFormFields.detach();
    
    // Run validation without the service form fields
    var formValid = self.$activityForm.valid();
    var areFormAttachmentFieldsValid = self.formAttachmentFieldsValid();
    
    // Reattach the service form fields back to their original position
    if (previousSibling.length) {
      previousSibling.after(serviceFormFields);
    } else {
      // If no previous sibling, it was the first child - prepend to parent
      serviceFormFields.parent().prepend(serviceFormFields);
    }
    
    return formValid && areFormAttachmentFieldsValid;
  },

  handleFormDataSaveSuccess: function(){
    this.toggleUpdate(true);
    new FSToastr({
      message: I18n.t('portal.journey.plain_task_success_msg'),
      type: "success"
    }, true);
    page.redirect(this.getRedirectPath());
  },

  handleFormDataSaveError: function(){
    this.toggleUpdate(false);
    new FSToastr({
      message: I18n.t('portal.journey.journey_form_activity_save_error_msg', {
        support_email: PORTAL.support_email
      }),
      type: "error"
    }, true);
  },

  fetchFormData: function(taskId){
    var self = this;
    return performServerCall({
      url: self.getTaskDetailsApiUrl.replace('[task_id]', taskId),
      type: "GET"
    })
    .then(function(response){
      self.taskFormData = response.it_task;
      
      var additionalData = self.taskFormData.additional_data;
      if (additionalData && additionalData.service_items) {
        self.serviceItemDataById = self.collectServiceItemDataById(additionalData.service_items);
      }

    })
    .catch(handleError);
  },

  saveFormData: function (requestPayload, taskId){
    const self = this;
    this.toggleUpdate(true);

    performServerCall({
      url: self.getTaskDetailsApiUrl.replace('[task_id]', taskId),
      type: "PUT",
      contentType: "application/json",
      data: JSON.stringify(requestPayload)
    })
    .then(self.handleFormDataSaveSuccess.bind(self))
    .catch(self.handleFormDataSaveError.bind(self))
  },

  // Service Form related methods

  renderServiceForm: function() {
    var self = this;
    var serviceFormFieldClass = 'service-form-field';
    self.serviceFormWrapper.show();

    // Clear container before rendering to prevent duplicate fields on re-navigation
    jQuery('#activity-service-form-fields').empty();

    if (self.serviceFormConfig.fields && self.serviceFormConfig.fields.length) {
      var serviceFormFields = self.serviceFormConfig.fields;
      serviceFormFields = self.formatFieldType(serviceFormFields, true);
      var serviceFieldsContainer = $('#activity-service-form-fields');
      self.serviceFormWrapper.toggleClass('read-only', !self.canUpdateServiceFormData);

      jQuery.each(serviceFormFields, function (index, field) {
        var fieldContainerElem = jQuery("<div />").attr('id', field.name);
        if(field.type !== 'custom_section') {
          fieldContainerElem.addClass(serviceFormFieldClass);
        }
        fieldContainerElem.appendTo(serviceFieldsContainer);
        var customOptions = jQuery.extend(true, {}, self.custom_opts);
        customOptions.container = `#${field.name}`;
        customOptions.is_value_mapping = true;
        customOptions.wrapper_classes = serviceFormFieldClass;
        customOptions.includeWrapperElem = true;
        customOptions.read_only_form = !self.canUpdateServiceFormData;
        DynamicFormBuilder.init_cf(field, customOptions, self.taskFormData);
        self.setMandatorySRFieldsAsSelectedAndDisabled(field, fieldContainerElem);
      });
      self.addEventForDynamicField();
      self.hasServiceForm = true;
    }
    self.isServiceFormRendered = true;
  },

  /**
   * Mandatory SR fields are selected and disabled. This method sets them as selected and disabled.
   */
  setMandatorySRFieldsAsSelectedAndDisabled: function (field, fieldContainerElem) {
    if (field.type !== 'custom_checkbox' || !field.required) {
      return;
    }
    var effectiveFieldName = (field.custom ? 'custom_fields_' : '') + (field.custom_name || field.name);
    var $checkbox = fieldContainerElem.find('input[type=checkbox]');
    if (!$checkbox.length || $checkbox.attr('name') !== effectiveFieldName) {
      return;
    }
    var wasAlreadyChecked = $checkbox.prop('checked');
    $checkbox.prop('checked', true).prop('disabled', true);
    $checkbox.data('mandatoryCheckbox', true);
    if (!wasAlreadyChecked) {
      $checkbox.trigger('change');
    }
  },

  /**
   * Mandatory disabled checkbox values are not sent to the server. This method injects them into the form data.
   */
  injectMandatoryDisabledValuesIntoFormData: function (formData) {
    var self = this;
    var form = self.$activityForm;
    var customFieldPrefix = 'custom_fields_';
    form.find('input[type=checkbox][disabled]:checked').each(function () {
      var $input = $(this);
      var name = $input.attr('name');
      if (!$input.data('mandatoryCheckbox') || !name) {
        return;
      }
      if (name.indexOf(customFieldPrefix) !== -1) {
        formData.custom_fields = formData.custom_fields || {};
        formData.custom_fields[name.replace(new RegExp('^' + customFieldPrefix), '')] = true;
      } else {
        formData[name] = true;
      }
    });
  },

  triggerReadMore: function (element) {
    element.readmore({
      collapsedHeight: 0,
      moreLink: '<input type="button" class="read-more" value="' + I18n.t("portal.read_more") + '"/>',
      lessLink: '<input type="button" class="read-more" value="' + I18n.t("portal.read_less") + '"/>'
    });
  },

  updateServiceItemQuantity: function() {
    var requestedItemList = $('#items-requested');
    var priceCalcContainer = requestedItemList.find('.price-calc');
    jQuery.each(this.serviceItemDataById, function(itemId, itemData) {
      var quantity = priceCalcContainer.find(`#quantity-text-${itemId}`);
      if (quantity) {
        quantity.text(itemData.quantity);
      }
    });
    this.updateTotals(requestedItemList);
  },

  collectServiceItemDataById: function (serviceItemsByServiceFieldName) {
    var serviceItemDataById = {};

    $.each(serviceItemsByServiceFieldName, function(_, serviceItems) {
      $.each(serviceItems, function(_, item) {
        if (item.item_id && item.custom_fields) {
          serviceItemDataById[item.item_id] = item;
        }
      });
    });
  
    return serviceItemDataById;
  },

  formatFieldType: function (fields, isServiceFormField = false) {
    const self = this;
    return fields.map(field => {
      field.type = self.field_type_map[field.type];

      if (isServiceFormField) {
        field.onFieldChange = function(previousValue, currentValue, options) {
          var fieldConfig = options.field;
          var container = options.container;
          var element = options.element;

          switch (fieldConfig.type) {
            case "custom_checkbox":
              self.handleCheckboxChange(currentValue, fieldConfig, container, element);
              break;
            case "custom_dropdown":
              self.handleSingleDropdownChange(previousValue, currentValue, fieldConfig, container, element);
              break;
            case "custom_multi_select_dropdown":
              self.handleMultiDropdownChange(previousValue, currentValue, fieldConfig, container, element);
              break;
          }
        }
      }

      if (field.fields && field.fields.length) {
        field.fields = this.formatFieldType(field.fields, isServiceFormField);
      }
      return field;
    })
  },

  handleCheckboxChange: function (currentValue, fieldConfig, container, element) {
    var serviceItemId = fieldConfig.field_options.id;
    if(currentValue) {
      var prefillData = fieldConfig.field_options.prefill_data;
      this.renderServiceItem(serviceItemId, container, prefillData, element);
    } else {
      this.removeServiceItem(serviceItemId, container);
    }
  },

  handleSingleDropdownChange: function (previousValue, currentValue, fieldConfig, container, element) {
    var self = this;
    var updatedPrevValue = self.canUpdateServiceFormData ? previousValue : null;
    if (updatedPrevValue) {
      this.removeServiceItem(updatedPrevValue, container);
    }
    if(currentValue) {
      var selectedChoice = fieldConfig.choices.find(function (choice) { return choice.id == currentValue });
      var prefillData = selectedChoice.choice_options.prefill_data;
      this.renderServiceItem(currentValue, container, prefillData, element);
    }
  },

  handleMultiDropdownChange: function (previousValue, currentValue, fieldConfig, container, element) {
    var self = this;
    var updatedPrevValue = self.canUpdateServiceFormData ? previousValue : [];
    var addedItemIds = currentValue.filter(val => !updatedPrevValue.includes(val));
    var removedItemIds = updatedPrevValue.filter(val => !currentValue.includes(val));

    jQuery.each(addedItemIds, function (_, itemId) {
      var selectedChoice = fieldConfig.choices.find(function (choice) { return choice.id == itemId });
      var prefillData = selectedChoice.choice_options.prefill_data;
      self.renderServiceItem(itemId, container, prefillData, element);
    });

    jQuery.each(removedItemIds, function (_, itemId) {
      self.removeServiceItem(itemId, container);
    });
  },

  renderServiceItem: function (itemId, container, prefillData, element) {
    var self = this;
    var serviceItemContainer = jQuery("<div />").addClass('service-item-container loading');
    serviceItemContainer.toggleClass('fields', true);
    serviceItemContainer.appendTo(container);

    // add loader for service item form
    var loader = jQuery("<div />").addClass('service-form-loader');
    loader.html(PARTIALS.journey_form_data_loader());
    loader.appendTo(serviceItemContainer);

    var serviceItemData = self.serviceItemDataMap[itemId];

    if (serviceItemData) {
      self.handleFetchServiceItemSuccess(serviceItemData, itemId, prefillData, serviceItemContainer);
    } else {
      element.attr("disabled", true);
      self.submitFormBtn.attr('disabled', true);
      var controlElem = element.closest('.control-element').addClass("disabled");

      // Fetch service item data
      var catalogItemBaseUrl = self.useTaskScopedCatalogItemApi
        ? self.getServiceItemConfigApiUrl.replace('[task_id]', self.ctx.params.taskId)
        : self.getServiceItemConfigApiUrl;
      var catalogItemUrl = catalogItemBaseUrl + '/' + itemId;
      performServerCall({
        url: catalogItemUrl,
        type: "GET"
      }).then(function (itemDataResponse) {
        self.serviceItemDataMap[itemId] = itemDataResponse;

        var brSetupPromise = self.isBusinessRulesEnabled
          ? self.setupBusinessRules(itemDataResponse)
          : Promise.resolve();

        return brSetupPromise.then(function () {
          self.handleFetchServiceItemSuccess(itemDataResponse, itemId, prefillData, serviceItemContainer);
        });
      }).finally(function () {
        self.submitFormBtn.attr('disabled', self.isReadOnlyForm);
        element.prop('disabled', element.data('mandatoryCheckbox') ? true : !self.canUpdateServiceFormData);
        controlElem.removeClass('disabled');
      });
    }
  },

  setupBusinessRules: function (itemDataResponse) {
    var self = this;

    return performServerCall({
      url: self.serviceItemBusinessRulesApiUrl + itemDataResponse.id + '&form_type=' + (self.editMode ? 'edit_form' : 'new_form'),
      type: "GET"
    }).then(function (brResponse) {
      var rules = brResponse && brResponse.business_rules || [];
      if (!rules.length) return null;

      // load business rules script and get user evaluation promises in parallel
      var promises = [ ...self.getUserEvaluationPromises(rules), self.loadBusinessRulesScript() ];

      return Promise.all(promises).then(function (responses) {
        var sensitiveBrConditions = {
          requester: responses[0] ? { journey_requester: responses[0], current: 'journey_requester' } : {},
          requested_for: responses[1] ? { journey_requested_for: responses[1], current: 'journey_requested_for' } : {}
        };
        self.registerBusinessRulesExecutor(brResponse, itemDataResponse, sensitiveBrConditions);
      });
    }).catch(function () {
      // Graceful fallback — form renders without BR
      return null;
    });
  },

  loadBusinessRulesScript: function () {
    var self = this;
    if (self.businessRuleScriptLoaded) {
      return Promise.resolve();
    }
    return new Promise(function (resolve) {
      $LAB.script(BUSINESS_RULES_CDN).wait(function () {
        self.businessRuleScriptLoaded = true;
        resolve();
      });
    });
  },

  getUserEvaluationPromises: function(rules) {
    var self = this;

    var getUserEvaluationPromise = function(evaluateOn) {
      // rules with at least one condition has evaluate_on as requester/requested_for excluding reversible rules (to avoid repeating brIds)
      var brIds = rules.filter(rule => (rule.condition_data.any || rule.condition_data.all || []) // [] when there are no conditions
        .some(condition => condition.evaluate_on === evaluateOn) && !rule.is_reversible)
        .map(rule => rule.id);

      if (brIds.length === 0) {
        return null;
      }
      return performServerCall({
        url: self.evaluateBusinessRulesApiUrl,
        type: "POST",
        data: {
          source: { type: 'journey_request', id: self.journeyRequest.display_id },
          br_ids: brIds.join(','),
          evaluate_on: evaluateOn
        }
      });
    }

    return [ getUserEvaluationPromise('requester'), getUserEvaluationPromise('requested_for') ];
  },

  registerBusinessRulesExecutor: function (serviceItemBusinessRulesData, serviceItemData, sensitiveBrConditionsState) {
    var serviceItemBusinessRules = serviceItemBusinessRulesData && serviceItemBusinessRulesData.business_rules;
    var serviceItemId = serviceItemData.display_id;
    var serviceItemFields = serviceItemData.fields;
    var srFields = {};
    srFields[serviceItemId] = serviceItemFields;
    var self = this;

    // Locations look up field choices should be updated for the buisiness rules.
    function updateLocationLFOptions(fields) {
      fields.forEach(function(field) {
        if (field.field_options) {
          if (field.field_options.data_source === "1" && !field.choices.length) {
            // location field
            field.choices = frameLocationLFOptions(self.custom_opts['location_lf_options'], []);
          } else if (field.field_options.isSection === "true") {
            // nested section
            updateLocationLFOptions(field.fields);
          }
        }
      });
    }

    updateLocationLFOptions(srFields[serviceItemId]);
    
    var userData = serviceItemBusinessRulesData.user;
    var config = {
      formSelector: '#activity-form',
      formItemId: serviceItemId,
      form_type: this.editMode ? 'edit_form' : 'new_form',
      moduleName: 'journey_form_task',
      areAttachmentsMandatory: { [serviceItemId]: serviceItemData.attachment_mandatory },
      itemCosts: serviceItemBusinessRulesData.items_data.costs,
      deliveryTimes: serviceItemBusinessRulesData.items_data.delivery_times,
      displayIds: serviceItemBusinessRulesData.items_data.display_ids,
      sensitiveBrConditionsState: sensitiveBrConditionsState,
      validateOnSubmit: true
    };
    
    var serviceItemBRExecutor = new ServiceRequestBusinessRules(serviceItemBusinessRules, srFields, userData, config);
    serviceItemBRExecutor.cacheDOM();
    BRExecutorRegistry.register(serviceItemBRExecutor, { itemId: serviceItemId });
  },

  getSRFormElementSelector: function (name, formId) {
    return '[data-field-name$="' + formId + '~' + String(name) + '"]';
  },

  handleFetchServiceItemSuccess: function (serviceItemData, itemId, prefillData, serviceItemContainer) {
    var self = this;
    var serviceItemFields = JSON.parse(JSON.stringify(serviceItemData.fields));
    var serviceItemId = serviceItemData.display_id;
    var id = `service-item-${serviceItemId}`;
    serviceItemContainer.attr('id', id);
    serviceItemContainer.removeClass('loading');

    // service item info
    var serviceDescElem = jQuery("<div />").addClass(`service-description-container service-description-${serviceItemId}`);
    var shortDesc = jQuery("<div />").addClass('short').text(serviceItemData.short_description);
    var sanitizedDescHtml = DOMPurify.sanitize(serviceItemData.description);
    var longDesc = jQuery("<div />").addClass('long').html(sanitizedDescHtml);
    var itemNameElem = jQuery("<span />").addClass('item-name').text(serviceItemData.name);
    itemNameElem.appendTo(serviceDescElem);
    shortDesc.appendTo(serviceDescElem);
    longDesc.appendTo(serviceDescElem);
    serviceDescElem.appendTo(serviceItemContainer);
    self.triggerReadMore(longDesc);
    var parsedPrefillData = prefillData ? JSON.parse(prefillData) : [];

    if(!self.serviceItemFieldChoiceMap[itemId]) {
      self.serviceItemFieldChoiceMap[itemId] = {};
    }

    var flattenedItemFields = [];
    self.processSIFields(serviceItemFields, flattenedItemFields, itemId);
    serviceItemContainer.data({ 'prefillData': parsedPrefillData, 'itemFields': flattenedItemFields, 'itemId': itemId });

    var customFieldsData = self.serviceItemDataById[itemId] || {};
    var customOptions = jQuery.extend(true, {}, self.custom_opts);
    customOptions.container = `#${id}`;
    customOptions.catalog_id = serviceItemId;
    customOptions.module = 'service_catalog';
    customOptions.is_section_child = true;
    customOptions.is_value_mapping = true;
    customOptions.read_only_form = !self.canUpdateServiceFormData;

    // add formula field building context logic
    customOptions.formulaFieldContext = portalUtils.buildFormulaFieldContext(serviceItemData.display_id, serviceItemData, { module: 'SR', getSelector: this.getSRFormElementSelector, evaluateAllFormulasOnLoad: self.canUpdateServiceFormData });

    // Attachment fields have no single input with data-field-name; their value is a list of .attachment-item nodes.
    // Rich text is built by PortalFormBuilder which sets element.val(this.field_value) then invokes Froala, so the value
    // must be in the value mapping at build time (same as edit mode when customFieldsData.custom_fields has values).
    // We merge attachment and rich text prefill into the value mapping here so init_cf receives it at build time.
    var mergedCustomFields = Object.assign({}, customFieldsData.custom_fields || {});
    jQuery.each(parsedPrefillData, function (_, prefillEntry) {
      var key = prefillEntry.service_item_form_field_name;
      var itemField = flattenedItemFields.find(function (f) { return f.name === key; });
      if (!itemField || mergedCustomFields[key] !== undefined && mergedCustomFields[key] !== null) {
        return;
      }
      if (itemField.type === 'custom_attachment') {
        var val = prefillEntry.pre_fill_value;
        if (typeof val === 'string' && val) {
          try { val = JSON.parse(val); } catch (e) {
            console.error('Error parsing prefill data for attachment field', e);
          }
        }
        // Plugin expects an array; normalize single object to one-element array
        if (Array.isArray(val)) {
          mergedCustomFields[key] = val;
        } else if (val && typeof val === 'object' && val.id != null) {
          mergedCustomFields[key] = [val];
        } else {
          mergedCustomFields[key] = [];
        }
      } else if (itemField.type === 'custom_rich_text' && prefillEntry.pre_fill_value != null && prefillEntry.pre_fill_value !== '') {
        mergedCustomFields[key] = prefillEntry.pre_fill_value;
      }
    });

    jQuery.each(serviceItemFields, function (index, field) {
      PortalFormBuilder.init_cf(field, customOptions, mergedCustomFields);
    });

    this.updateSelectedItemList(itemId, true, serviceItemData);
    if (!self.canUpdateServiceFormData) {
      self.updateServiceItemQuantity();
    } else {
      // prefill data only when the form is being submitted for the first time else always show saved values
      self.prefillServiceItemFields(serviceItemId, serviceItemContainer);
    }

    var brExecutor = BRExecutorRegistry.getExecutorByItemId(serviceItemId);
    if (brExecutor) {
      // Need to update the fields after form is rendered as some necessary changes are made on fields in the PortalFormBuilder.init_cf
      brExecutor.fields = {[serviceItemId]: serviceItemFields};
      brExecutor.createModuleObjects();
      brExecutor.executeBusinessRules('' + serviceItemId);
      if (self.canUpdateServiceFormData) {
        brExecutor.startValidatorWithContainer(`#service-item-${serviceItemId}`);
      } else {
        // powerselect fields are enabled by the business rules. Need to be disabled when the form is read only.
        jQuery('.dropdown [data-field-name]').powerselect('disable');
      }
    }
  },

  removeServiceItem: function (itemId, container) {
    jQuery(container).find(`#service-item-${itemId}`).remove();
    this.updateSelectedItemList(itemId, false);
  },

  updateSelectedItemList: function (itemId, isSelected, serviceItemData) {
    var self = this;
    var MAX_QUANTITY = 999999999;
    var requestedItemList = $('#items-requested');
    var priceCalcContainer = requestedItemList.find('.price-calc');
    if(!isSelected) {
      self.serviceItemsCount--;
      requestedItemList.find('#item_' + itemId).remove();
    } else {
      self.serviceItemsCount++;
      var price = serviceItemData.cost || "-";
      var itemRow = $('<div/>', { 'id': 'item_' + itemId, 'class': 'requested-item' }).appendTo(priceCalcContainer);
      var nameCol = $('<div/>', { 'class': 'name', 'title': serviceItemData.name, 'text': serviceItemData.name });

      var quantityCol = requestedItemList.find('#quantity-selector').clone();
      quantityCol.removeAttr('style');
      quantityCol.attr({
        id: 'quantity-selector-' + itemId
      });
      quantityCol.find('.quantity-value').attr({
        id: 'quantity-input-' + itemId,
        name: 'quantity-value-' + itemId,
        value: 1
      });
      quantityCol.find('.quantity-text').attr({
        id: 'quantity-text-' + itemId
      });

      quantityCol.on('change', '.quantity-value', function (event) {
        event.stopPropagation();
        var value = event.target.value;
        if (!value || parseInt(value) < 1) {
          value = 1;
        }
        if (value && parseInt(value) > MAX_QUANTITY) {
          value = MAX_QUANTITY;
        }
        event.target.value = value;
        self.updateTotals(requestedItemList);

        self.getBRExecutorAndExecute(itemId);
      });
      quantityCol.on('click', '.btn', function () {
        var quantityValue = $(this).siblings('.quantity-value');
        var quantity = parseInt(quantityValue.val());
        if (this.dataset.btn === 'add') {
          quantity += 1;
          if (quantity > MAX_QUANTITY) {
            quantity = MAX_QUANTITY;
          }
        } else if (quantity > 1) {
          quantity -= 1;
        }
        quantityValue.val(quantity);
        self.updateTotals(requestedItemList);

        self.getBRExecutorAndExecute(itemId);
      });

      var isQuantityVisible = serviceItemData && serviceItemData.quantity_visibility;
      if (!isQuantityVisible) {
        // Quantity is implicitly 1 when not visible; show "1" but disable changes.
        quantityCol.find('.quantity-value').val(1).prop('readonly', true).hide();
        quantityCol.find('.btn').hide();
        quantityCol.find('.quantity-text').text('1').show();
      }

      var priceCol = $('<div/>', {
        'class': 'price',
        'text': (price === '-') ? price : (self.currency + price)
      });

      itemRow.append(nameCol);
      itemRow.append(quantityCol);
      itemRow.append(priceCol);
    }
    requestedItemList.find('.price-calc-wrapper').toggle(!!self.serviceItemsCount);
    this.updateTotals(requestedItemList);
  },

  getBRExecutorAndExecute: function (itemId) {
    var brExecutor = BRExecutorRegistry.getExecutorByItemId(itemId);
    if (brExecutor) {
      brExecutor.executeBusinessRules(itemId);
    }
  },

  // this method updates the total cost and quantity of all requested items
  updateTotals: function (requestedItemsContainer) {
    var self = this;
    var requestedItems = requestedItemsContainer.find('.requested-item');
    var totalCost = 0;
    var totalQuantity = 0;
    if (requestedItems && requestedItems.length > 0) {
      $.each(requestedItems, function (index, rowEl) {
        var price = $(rowEl).find('.price').text();
        price = price.replace(self.currency, "");
        var quantity;
        if(self.canUpdateServiceFormData) {
          quantity = $(rowEl).find('.quantity-selector .quantity-value').val() || 1;
        } else {
          quantity = $(rowEl).find('.quantity-selector .quantity-text').text();
          if (!quantity || String(quantity).trim() === '') {
            quantity = 1; // quantity is implicitly 1 when the selection toggle is disabled
          }
        }
        quantity = parseInt(quantity, 10);
        totalCost += (price === "-") ? 0 : parseFloat(price) * quantity;
        totalQuantity += quantity;
      });
    }

    totalCost = self.currency + totalCost.toFixed(2);
    requestedItemsContainer.find('#total-cost').text(totalCost);
    requestedItemsContainer.find('#total-quantity').text(totalQuantity);
  },

  processSIFields: function (fields, flattenedFields, itemId, isDynamicSectionField, dynamic_fields_mapping) {
    var self = this;

    fields.forEach(function (field) {
      var isParentDynamicSectionField = field.field_options.isSection;
      if (isParentDynamicSectionField) {
        field.field_options.dynamic_fields_mapping = [];
      } else if (isDynamicSectionField) {
        field.field_options.is_dynamic_field = true;
        dynamic_fields_mapping.push(field.name);
      }
      flattenedFields.push(field);
      self.addToServiceItemFieldChoiceMap(field, itemId);

      if (Array.isArray(field.fields)) {
        var nestedFlattenedFields = self.processSIFields(
          field.fields,
          flattenedFields,
          itemId,
          isParentDynamicSectionField,
          field.field_options.dynamic_fields_mapping
        );
  
        flattenedFields.push.apply(flattenedFields, nestedFlattenedFields);
      }
    });
  },

  // Methods for prefilling data
  addToServiceItemFieldChoiceMap: function (field, itemId) {
    var self = this;
    var fieldName = field.name;

    if (field.choices && field.choices.length) {
      if (!self.serviceItemFieldChoiceMap[itemId][fieldName]) {
        self.serviceItemFieldChoiceMap[itemId][fieldName] = {};
      }

      jQuery.each(field.choices, function (_, choice) {
        self.serviceItemFieldChoiceMap[itemId][fieldName][choice.id] = choice.label;
      });
    }
  },

  prefillServiceItemFields: function (itemId, serviceItemContainer) {
    var itemData = serviceItemContainer.data();
    this.prefillFieldValues(itemId, itemData.prefillData, itemData.itemFields, false);
  },

  prefillFieldValues: function (itemId, prefillData, itemFields, canPrefillDynamicFields) {
    var self = this, prefillItem, $itemContainer, $targetField, $targetFieldParent, dynamicFields;
    var textFieldSelectors = '.text, .number, .decimal, .paragraph, .url';

    // Attachment and rich text prefill are applied in handleFetchServiceItemSuccess by merging into
    // mergedCustomFields so PortalFormBuilder.init_cf receives values at build time (same as edit mode).
    jQuery.each(prefillData, function (i, field) {
      prefillItem = itemFields.find(function (itemField) { return itemField.name === field.service_item_form_field_name });
      
      if (!prefillItem || !prefillItem.field_options) {
        return;
      }
      
      //prefill dynamic fields only after parent dropdown field is prefilled
      if (!prefillItem.field_options.is_dynamic_field || (prefillItem.field_options.is_dynamic_field && canPrefillDynamicFields)) {
        $itemContainer = jQuery(`#service-item-${itemId}`);
        $targetField = $itemContainer.find('[data-field-name="' + itemId + '~' + field.service_item_form_field_name + '"]');
        $targetFieldParent = $targetField.closest('.custom-field');

        if ($targetField.length > 0) {
          if ($targetFieldParent.is(textFieldSelectors)) {
            $targetField.val(field.pre_fill_value);
          }
          else if ($targetFieldParent.hasClass('checkbox')) {
            $targetField.prop('checked', field.pre_fill_value === 'selected');
          }
          else if ($targetFieldParent.hasClass('custom_date_time')) {
            self.setDateTimeValue({ $targetFieldParent: $targetFieldParent, prefillValue: field.pre_fill_value });
          }
          else if ($targetFieldParent.hasClass('dropdown')) {
            if (($targetFieldParent.hasClass('autocomplete_dropdown') || $targetFieldParent.hasClass('custom_lookup_bigint') || $targetFieldParent.hasClass('custom_multi_lookup')) && field.enriched_lookup_data && field.enriched_lookup_data.length > 0) {
              self.setEnrichedLookupValue({ $targetField, $targetFieldParent: $targetFieldParent, enrichedLookupData: field.enriched_lookup_data });
            } else {
              var isJourneyDataPrefill = field.journey_data != null;
              self.setDropdownValue({ $targetField, fieldValue: field.pre_fill_value, fieldConfig: prefillItem, itemId, isJourneyDataPrefill: isJourneyDataPrefill });
              if (prefillItem.field_options.dynamic_fields_mapping && prefillItem.field_options.dynamic_fields_mapping.length > 0) {
                dynamicFields = prefillData.filter(function (dyField) { return prefillItem.field_options.dynamic_fields_mapping.indexOf(dyField.service_item_form_field_name) != -1 });
                self.prefillFieldValues(itemId, dynamicFields, itemFields, true);
              }
            }
          }
        }
      }
    });
  },

  setDropdownValue: function ({ $targetField, fieldValue, fieldConfig, itemId, isJourneyDataPrefill }) {
    var self = this;
    var prefillValue;

    if (isJourneyDataPrefill) {
      prefillValue = fieldConfig.type === "custom_multi_select_dropdown"
        ? self.resolveMultiSelectPrefillByLabel(fieldValue, fieldConfig)
        : self.resolveSingleSelectPrefillByLabel(fieldValue, fieldConfig);
      if (prefillValue == null || (Array.isArray(prefillValue) && prefillValue.length === 0)) {
        return;
      }
    } else {
      prefillValue = fieldConfig.type === "custom_multi_select_dropdown"
        ? JSON.parse(fieldValue || null)
        : self.getSingleSelectDDPrefillValue(itemId, fieldConfig.name, fieldValue);
    }

    if ($targetField.data('select2')) {
      $targetField.select2('val', prefillValue).trigger('change');
    } else {
      $targetField.val(prefillValue).trigger('change');
    }
    self.addEventForDynamicField();
  },

  setEnrichedLookupValue: function ({ $targetField, $targetFieldParent, enrichedLookupData }) {
    var data = typeof enrichedLookupData === 'string' ? JSON.parse(enrichedLookupData) : enrichedLookupData;
    if (!data || !data.length || !$targetField.length || typeof $targetField.powerselect !== 'function') {
      return;
    }
    var isMultiSelect = $targetFieldParent && $targetFieldParent.hasClass('custom_multi_lookup');
    if (isMultiSelect) {
      var idValues = data.map(function (item) { return item.id; });
      var valueList = data.map(function (item) { return item.value; });
      $targetField.powerselect('setMultiSelectSearchValue', idValues, valueList);
    } else {
      $targetField.powerselect('setSearchFieldValue', {
        id: data[0].id,
        text: data[0].value,
        val: data[0].value
      });
    }
    $targetField.closest('.custom-field').find('.lookup-field-clear').removeClass('hide');
  },

  setDateTimeValue: function ({ $targetFieldParent, prefillValue }) {
    if (typeof DateUtils === 'undefined' || !prefillValue || !$targetFieldParent || !$targetFieldParent.length) {
      return;
    }
    var $dateTimeBox = $targetFieldParent.find('.date-time-box');
    var $dateInput = $dateTimeBox.find('.hasDatePicker.date');
    var $timeInput = $dateTimeBox.find('.datetimepair.time');
    if (!$dateInput.length) {
      return;
    }
    var parsed;
    if (DateUtils.parseIsoToUserTimezoneDateTime) {
      parsed = DateUtils.parseIsoToUserTimezoneDateTime(prefillValue);
    } else {
      parsed = { date: DateUtils.setDatePicker(new Date(prefillValue)), time: '' };
      if (/T\d{2}:\d{2}/.test(prefillValue)) {
        parsed.time = DateUtils.setTimePicker(new Date(prefillValue));
      }
    }
    $dateInput.val(parsed.date);
    if ($timeInput.length && parsed.time !== undefined && parsed.time !== '') {
      $timeInput.val(parsed.time);
      var $timeSelect = $dateTimeBox.find('select.timepicker-selector');
      if ($timeSelect.length && typeof $timeSelect.val === 'function') {
        var timeOptionValue = (parsed.time || '').replace(/\s/g, '').toLowerCase();
        $timeSelect.val(timeOptionValue).trigger('change');
      }
    }
  },

  getSingleSelectDDPrefillValue: function (itemId, fieldName, choiceId) {
    return this.serviceItemFieldChoiceMap[itemId] &&
      this.serviceItemFieldChoiceMap[itemId][fieldName] &&
      this.serviceItemFieldChoiceMap[itemId][fieldName][choiceId];
  },

  findChoiceByLabel: function (value, choices) {
    if (value == null) {
      return null;
    }
    var normalized = String(value).trim().toLowerCase();
    var list = choices || [];
    return list.find(function (c) {
      var labelNorm = (c.label != null) ? String(c.label).trim().toLowerCase() : '';
      var nameNorm = (c.name != null) ? String(c.name).trim().toLowerCase() : '';
      return labelNorm === normalized || nameNorm === normalized;
    }) || null;
  },

  resolveSingleSelectPrefillByLabel: function (fieldValue, fieldConfig) {
    var choice = this.findChoiceByLabel(fieldValue, fieldConfig.choices);
    if (!choice) {
      return null;
    }
    return choice.value !== undefined ? choice.value : choice.id;
  },

  resolveMultiSelectPrefillByLabel: function (fieldValue, fieldConfig) {
    var labels = (fieldValue != null && fieldValue !== '')
      ? String(fieldValue).split(',').map(function (s) { return s.trim(); })
      : [];
    var choices = fieldConfig.choices || [];
    return labels.map(function (label) {
      var choice = this.findChoiceByLabel(label, choices);
      return choice ? choice.id : null;
    }.bind(this)).filter(function (id) { return id != null; });
  },

  addEventForDynamicField: function () {
    // prefill dynamic section fields whenever parent dropdown field value changes
    var self = this, $dropdownField, itemData, selectedItem;
    $('#activity-service-form-fields .custom-field.dropdown select:not(.nested_field, [multiple])').on('change', function () {
      $dropdownField = $(this);
      itemData = $dropdownField.closest('.service-item-container').data();
      selectedItem = itemData && itemData.itemFields && itemData.itemFields.find(function (itemField) { return `${itemData.itemId}~${itemField.name}` === $dropdownField.attr('data-field-name') });
      if (selectedItem && selectedItem.field_options.dynamic_fields_mapping && selectedItem.field_options.dynamic_fields_mapping.length > 0) {
        dynamicFields = itemData.prefillData.filter(function (dyField) { return selectedItem.field_options.dynamic_fields_mapping.indexOf(dyField.service_item_form_field_name) != -1 });
        self.prefillFieldValues(itemData.itemId, dynamicFields, itemData.itemFields, true);
      }
    });
  },

  transformFormDataPayload: function(formData) {
    var self = this;
    const formattedPayload = { additional_data: {} };
    Object.assign(formattedPayload, formData || {});
    // When status is 1 ( open), then change to 3 (completed) as per backend requirement.
    if(self.taskFormData.status === 1) {
      formattedPayload.status = 3;
    }
    if(self.hasServiceForm) {
      self.addTaskServiceFormData(formattedPayload);
    }

    return { it_task: formattedPayload };
  },

  addTaskServiceFormData: function (formattedPayload) {
    var self = this;
    var serviceFormData = self.collectServiceItemsFormData(formattedPayload);
    
    var additionalPayloadData = {};
    var addSIDataByServiceFieldName = function (field) {
      if (field.type === 'custom_dropdown' || field.type === 'custom_multi_select_dropdown') {
        jQuery.each(field.choices, function (_index, choice) {
          self.addServiceItemFormData(choice.id, field.name, serviceFormData, additionalPayloadData)
        })
      } else if (field.type === 'custom_checkbox') {
        self.addServiceItemFormData(field.field_options.id, field.name, serviceFormData, additionalPayloadData);
      } else if (field.type === 'custom_section') {
        jQuery.each(field.fields, function (_index, nestedField) {
          addSIDataByServiceFieldName(nestedField);
        });
      }
    }

    // Iterate through all configured service form fields to prepare the payload of service items form data by service form field name
    jQuery.each(self.serviceFormConfig.fields, function (_index, field) {
      addSIDataByServiceFieldName(field);
    });

    // Attach final service_items structure to payload
    formattedPayload.additional_data = { service_items: additionalPayloadData };
  },

  collectServiceItemsFormData: function (formattedPayload) {
    var serviceFormData = {};
    var initialiseServiceItemPayload = function (id) {
      if (!serviceFormData[id]) {
        serviceFormData[id] = { custom_fields: {} };
      }
    }

    Object.entries(formattedPayload).forEach(([key, value]) => {
      const quantityMatch = key.match(/^quantity-value-(\d+)$/);
      const fieldMatch = key.match(/^requested_item_values\[(\d+)]\[requested_item_value_attributes]\[([^\]]+)]$/);

      if (quantityMatch) {
        const id = quantityMatch[1];
        initialiseServiceItemPayload(id);
        serviceFormData[id].quantity = parseInt(value, 10);
        delete formattedPayload[key];
      } else if (fieldMatch) {
        const [_, id, fieldName] = fieldMatch;
        // Skip formula fields - their values are computed and should not be submitted
        var $field = jQuery('[name="' + key + '"]');
        if($field.length === 0 && key) {
          $field = jQuery('[name="' + key.replace(/\]$/, '_date]') + '"]');
        }
        if ($field.length && $field.attr('data-formula') === 'true') {
          delete formattedPayload[key];
          return;
        }
        initialiseServiceItemPayload(id);
        serviceFormData[id].custom_fields[fieldName] = value;
        delete formattedPayload[key];
      }
    });

    return serviceFormData;
  },

  addServiceItemFormData: function (choiceId, fieldName, serviceFormData, additionalPayloadData) {
    var serviceItemFormData = serviceFormData[choiceId];
    if (serviceItemFormData) {
      var serviceFieldData = additionalPayloadData[fieldName] || [];

      serviceFieldData.push({
        item_id: choiceId,
        quantity: serviceItemFormData.quantity,
        custom_fields: serviceItemFormData.custom_fields
      });
      
      additionalPayloadData[fieldName] = serviceFieldData;
    }
  }
}

function journeyFormActivity(ctx) {
  if (!PORTAL.is_guest_user && !FEATURES.journeys) {
    page.redirect(PAGE_URLS.home);
    return false;
  }
  else {
    new JourneyFormActivity(ctx);
  }
}

function clearJourneyFormActivity(ctx, next) {
  $('#activity-service-form-fields .custom-field.dropdown select:not(.nested_field, [multiple])').off('change');
  BRExecutorRegistry.clearAllExecutors();
  next();
}
