
function ProfileEdit(ctx) {
  this.delegateNameEmail;
  this.nameSpace = '.PROFILE_EDIT';
  this.events = portalUtils.eventsWithNameSpace(this.nameSpace);
  this.pageData = PAGE_DATA || {};
  this.doms = {};
  this.timeInterval = 15 * 60 * 1000; // 15mins
  this.delegateValidateInited = false;
  this.isEditDelegate = false;
  this.custom_opts = {
    "main_element_type": "div",
    "container": "#profile-fields",
    "name_wrapper": "user",
    "options_wrapper": true,
    "replace_container": false,
    "level": 1,
    "custom_text_wrapper": 'custom',
    "dropdown_blank": true,
    "date_only": true
  };
  this.templates = {
    delegateShow                : HBSUtils.getTemplate('support_v2/partials/delegate_show'),
    delegateApproval            : HBSUtils.getTemplate('support_v2/partials/delegate_approval'),
    freshidUserInfo             : HBSUtils.getTemplate('support_v2/partials/freshid_user_details'),
    assets                      : HBSUtils.getTemplate('support_v2/partials/user_asset_list_item'),
    documents                   : HBSUtils.getTemplate('support_v2/partials/user_document_list_item'),
    fieldGroups                 : HBSUtils.getTemplate('support_v2/partials/user_field_groups')
  };
  this.paginationConfig = {
    initialPage: 1,
    perPageCount: 10
  };
  this.notOldSandbox = TEMP_FLAGS.not_old_sandbox;
  this.validatorOpts = {
    invalidHandler: function(form, validator) {
      var errors = validator.numberOfInvalids();
      if (errors) {
        var element = validator.errorList[0].element;
        element.focus();
        if(jQuery(element).hasClass('timepicker'))
          jQuery(element).parent().find('select.timepicker-selector').powerselect().trigger.focus();
      }
    },
    errorPlacement: function(error, element) {
      if(element.hasClass("hasDatePicker") || element.hasClass("timepicker")) 
        error.insertAfter(element.closest('.control-element'));
      else if(element.hasClass("checkbox"))
        error.insertAfter(element.closest('.control-element').siblings('.control-label'));
      else
        error.insertAfter(element);
    },
    ignore: 'fieldset:hidden select, fieldset:hidden input, fieldset:hidden textarea',
    notOldSandbox: this.notOldSandbox,
    showErrors: function (errorMap, errorList) {
      this.defaultShowErrors();
      errorList.forEach(function(error) {
        // adding extra class for power select errors
        if(error.element.tagName === 'SELECT'){
          jQuery('#'+jQuery(error.element).attr('id')+'-error').addClass('powerselect-error');
        }
      });

      if(this.currentForm.id === 'profile-fields' && this.settings.notOldSandbox) {
        jQuery('.user-fields-section:not(.expanded)').each(function() {
          var section = jQuery(this);
          if (section.find('[data-field-name].error').length) {
            section.addClass('expanded');
          };
        });
      }
    }
  };
  if(hasAccess(ctx)) {
    this.ctx = ctx;
    setPageName(ctx);
    this.init(ctx);
  }                      
}

ProfileEdit.prototype = {
  init: function(context){
    var self = this;
    self.removeEvents();
    performServerCall({
      url: API_URLS.profile.show,
      type : 'GET',
      getPageData: true
    }).then(function(data){
      self.pageData = data;
      var templateData = {
        user_info: USER_INFO,
        features: FEATURES,
        pageURLS: PAGE_URLS,
        avatarId: self.pageData.avatar_id,
        updateURL : API_URLS.profile.update,
        breadcrumbs: {
          list: [{
            url: PAGE_URLS.home,
            content: I18n.t('portal.home')
          },
          {
            url: context.pathname,
            content: I18n.t('portal.user_dropdown.my_profile'),
            lastLink: true
          }]
        },
        notOldSandbox: self.notOldSandbox
      };
  
      if (FEATURES.fresh_id_v2) {
        templateData.freshid_url = self.pageData.freshid_url;
      }

      self.handleDelegationinfo(templateData);

      self.initProfileV2(templateData);
  
      self.afterRender();
      self.approvalDelegateInit();
      self.passwordResetInit();
      self.bindEvents();  
      self.renderSections();
      self.renderFields();
      if(!jQuery.isEmptyObject(self.pageData.delegation)){
        self.setLocalDelegateData(true);
      }
    }).catch(function(error){ 
      console.log(error);
    });  

  },

  bindEvents: function(){
    var self = this;
    self.doms.profileSubmit.on(self.events.CLICK, function(e){
      // self.profileFormSubmit();
      self.doms.profileFields.submit();
    });

    self.doms.profileFields.on('submit', function() {
      if( !jQuery(this).valid() )
        return false;
    });

    jQuery('#remove-delegation').on(self.events.CLICK, function(){
      self.removeDelegete();
    });

    jQuery('#edit-delegation').on(self.events.CLICK, function(){
      self.editDelegation();
    });

    jQuery('#change-avatar').on(self.events.CLICK, function(){
      self.doms.updateUserAvatar.trigger(self.events.CLICK);
    });

    self.doms.removeAvatar.on(self.events.CLICK, function(){
      self.removeUserAvatar();
    });

    self.doms.updateUserAvatar.on(self.events.CHANGE, function(e){
      self.setUserAvatar(this);
    });

    // asset tabs
    var tabMenu = new TabMenu(document.getElementById('user-info-tabs'));

    // assetTabs pagination-callback to set total count & no-data
    self.assetTabs.forEach(function(tab) {
      (function (tab) {
        var callbackName = 'user_assets.' + tab;
        PAGINATE_CALLBACKS[callbackName] = function(data) {
          if (data.meta.total_entries) {
            jQuery('#' + tab + ' .count').text(data.meta.total_entries).removeClass('hide');
          } else {
            jQuery('#' + tab + '-con').text(I18n.t('portal.profile.no_' + tab + '_to_show'));
          }
          PAGINATE_CALLBACKS[callbackName] = null;
        };
      })(tab);
    });

    // tab URL Params history
    self.handleAssetTabsEventCallback = self.handleAssetTabsUrlHistory.bind(self);
    jQuery(tabMenu.tabs).on(self.events.CLICK, self.handleAssetTabsEventCallback);
  },

  renderSections: function(){
    if(!this.notOldSandbox){
      return;
    }
    
    var fieldsByGroupId = this.pageData.fields.reduce(function(fieldsByGroupId, field) {
      if(!fieldsByGroupId[field.user_field_group_id]) {
        fieldsByGroupId[field.user_field_group_id] = [];
      }
      fieldsByGroupId[field.user_field_group_id].push(field);
      return fieldsByGroupId;
    }, {});

    var userFieldGroups = this.pageData.user_field_groups.filter(function(fieldGroup) { return fieldGroup.name !== 'fg_basic_information' && fieldsByGroupId[fieldGroup.id] && fieldsByGroupId[fieldGroup.id].length });

    jQuery('#profile-fields').append(this.templates.fieldGroups({ fieldGroups: userFieldGroups }));

    jQuery('.user-fields-section').on(this.events.CLICK, '.toggle-user-fields-section', function () {
      jQuery(this).closest('.user-fields-section').toggleClass('expanded');
    });

    jQuery('.user-fields-section').first().addClass('expanded');
  },

  renderFields: function(){
    var self = this;
    var userObj = self.pageData.freshid_fields;
    if (!userObj) {
      userObj = {};
      jQuery.each(self.pageData.fields, function(index, field){
        userObj[field.name] = field.value;
      });
    }
    var fieldsConfig = [{
      value: userObj.job_title,
      labelKey: 'portal.common.title'
    },{
      value: userObj.time_zone,
      labelKey: 'portal.common.time_zone'
    },{
      value: userObj.language,
      labelKey: 'portal.common.language'
    }];

    if(this.notOldSandbox) {
      fieldsConfig.splice(1, 0, { value: userObj.email, labelKey: 'portal.requester.email'});
    }
    jQuery('#freshid-user-info').html(self.templates.freshidUserInfo({userObj : userObj, fieldsConfig: fieldsConfig}));

    jQuery.each(self.pageData.fields, function(index, field){
      if( (field.field_type === 'default_time_format') || (field.field_type === 'default_time_zone') || (field.field_type ==='default_language') || ( field.field_type === 'default_location_id')) {
        field.show_only_options = true;
      }
      if( FEATURES.fresh_id_v2 && field.name === 'secondary_email' ) {
        field.id = field.id + '_secondary_email';
      }
      field.custom_name = field.default ? "user["+ field.name + "]" : "user[custom_field]["+ field.name+"]";
      if(self.notOldSandbox) {
        self.custom_opts.container = '.fields-group-content-' + field.user_field_group_id;
      }
      PortalFormBuilder.init_cf(field, self.custom_opts, field.value);
    });

    self.doms.profileSubmit.on(self.events.CLICK, function(){
      PortalFormBuilder.get_field_data('#profile-fields');
    });

    triggerFSEvent({
      event: FSEVENTS.PAGEUPDATE,
      detail: {
        ctx: this.ctx,
        page: PAGE_NAME[this.ctx.routePath],
        data: this.pageData
      }
    });

    // submit on field change
    jQuery('#profile-fields [data-field-name], #profile-fields [name="user[avatar_attributes][content]"]').on('change', function(){
      // Handle unchecked checkbox state (form submission data doesn't include this by default)
      if (this.type === 'checkbox' && !this.checked) {
        jQuery(this).after('<input type="hidden" name="' + this.name +'" value="off" />');
      }
      self.doms.profileFields.submit();
    });
  },

  approvalDelegateInit: function(){
    var self = this;

    jQuery('#delegate-approval').on(self.events.CLICK, function(){
      self.delegateModalInit({}, 'delegate-approvals');
      self.bindDelegateEvents(false);
    });
  },

  delegateModalInit: function(delegateData, modalClass){
    var self = this;
    var type; 
    var postURL;
    var startDate;
    var endDate;
    if( modalClass === 'delegate-approvals-update'){
      type = 'PUT';
      postURL = API_URLS.profile.updateDelegation;
    } else {
      type = 'POST';
      postURL = API_URLS.profile.createDelegation;
    }
    self.handleDelegationinfo(delegateData);
    var templateHTML = self.templates.delegateApproval(delegateData);
    var delegateModal = FSModal({
      title: delegateData['delegateHeader'],
      template: 'delegate_approval',
      template_data: delegateData,
      modal_class: modalClass,
      submit_label: I18n.t('portal.profile.delegate'),
      submit_callback: function(){
        self.delegationRequest(jQuery('#delegate-approval-form'), delegateModal, postURL, type);
      }
    });
    self.setDateInterval(modalClass);
    var delegateEndDate = jQuery('#delegate-end-date-alt'),
        delegateStartDate = jQuery('#delegate-start-date-alt');
    if( modalClass === 'delegate-approvals-update'){
      startDate = self.getTimeWithOutZone(self.pageData.delegation.start_date);
      delegateStartDate.val(DateUtils.setDatePicker(new Date(startDate)));
      jQuery('#delegate-start-time').val(DateUtils.setTimePicker(DateUtils.setStartTime(new Date(startDate), self.timeInterval))).trigger('change');
      if(self.pageData.delegation.end_date != null){
        endDate = self.getTimeWithOutZone(self.pageData.delegation.end_date)
        delegateEndDate.val(DateUtils.setDatePicker(new Date(endDate)));
        delegateEndDate.parents('.date-time-box').children('.btn-clear').addClass('date-available');
        jQuery('#delegate-end-time').val(DateUtils.setTimePicker(new Date(endDate))).trigger('change');
      }
    } else {
      delegateStartDate.val(DateUtils.setDatePicker(new Date()));
      delegateStartDate.parents('.date-time-box').children('.btn-clear').addClass('date-available');
      jQuery('#delegate-start-time').val(DateUtils.setTimePicker(DateUtils.setStartTime(new Date(), self.timeInterval ))).trigger('change');
    }
  },

  setDateInterval: function(modalType) {
    var self = this;
    var dgStartTime;
    dgStartTime = (modalType === 'delegate-approvals-update') ? new Date(self.getTimeWithOutZone(self.pageData.delegation.start_date)) : new Date();
    new DateInterval({
        interval: self.timeInterval,
        step: 15,
        fromDate: '#delegate-start-date-alt',
        toDate: '#delegate-end-date-alt',
        fromTime: '#delegate-start-time',
        toTime: '#delegate-end-time',
        fromDateContainer: '.start-date-picker',
        toDateContainer: '.end-date-picker',
        startTime: dgStartTime
    });

  },

  showDelegationDetails: function(delegateData){
    if(Object.keys(delegateData).length != 0) {   
      jQuery('#after-delegation').html(this.templates.delegateShow(delegateData));
      jQuery('.delegate-approvals-sec').removeClass('hide');
      jQuery('#before-delegation').addClass('hide');
    }
  },

  editDelegation: function(){
    this.delegateModalInit(this.pageData.delegation, 'delegate-approvals-update');
    if(typeof(this.pageData.delegation.delegatee) !== 'undefined' ){
      this.delegateNameEmail = this.pageData.delegation.delegatee.name+' '+this.pageData.delegation.delegatee.email
    }
    this.bindDelegateEvents(true);
  },

  bindDelegateEvents: function(isEdit){
    var users = [];
    var agents = [];
    var requesters = [];
    var titleText = I18n.t('portal.common.agents');
    var delegateeVal = isEdit? this.delegateNameEmail : '';
    this.isEditDelegate = isEdit;
    new PowerSelect({
      el: jQuery('#delegatee-id-alt')[0],
      autocomplete: true,
      placeholder: I18n.t('portal.profile.select_delegatee'),
      inputClass: 'required',
      inputId: 'delegate-to',
      value: delegateeVal,
      ajax: {
        url: API_URLS.search.agents_and_requesters,
        data: function(t) { 
          var params = {q: t};
          // Add workspace_id for MSP accounts to fetch users of the current workspace
          if (FEATURES.msp && USER_INFO && USER_INFO.workspace_ids && USER_INFO.workspace_ids.length > 0) {
            params.belongs_to_workspace_id = USER_INFO.workspace_ids[0];
            params.include_workspaces = true;
            params.include_agents = true;
          }
          return params;
        }.bind(this),
        method: 'GET'
      },
      templateData: function(data) {
        //hack to show all users, as we are not supporting custom html data in powerselect 
        if(data[0] && data[0].children.length != 0) {
          agents = data[0].children.map(function(user) {
            return {
              text: '<b>' + user.name + '</b><div>&nbsp' + user.email + '</div>',
              val: user
            }
          });

          titleText = data[0].children[0].helpdesk_agent? I18n.t('portal.common.agents') : customTranslate('portal.common.requesters');

          agents.unshift({
            text: '<b class="option-title">'+ titleText +'</b>',
            val: '',
            ignore: true
          });
        } else {
          agents = [];
        }

        if(data[1] && data[1].children.length != 0) {
          requesters = data[1].children.map(function(user) {
            return {
              text: '<b>' + user.name + '</b><div>&nbsp' + user.email + '</div>',
              val: user
            }
          });
          requesters.unshift({
            text: '<b class="option-title">' + customTranslate('portal.common.requesters') + '</b>',
            val: '',
            ignore: true
          });
        } else {
          requesters = [];
        }

        return agents.concat(requesters);
      },
      escapeMarkup: true
    });
    if(isEdit){
      jQuery('#delegate-to, #delegatee-id, #delegate-start-date, #delegate-start-time, #start-date-picker .timepicker-select .search-select , #delegate-start-date-alt').attr('disabled', true);
      document.querySelector('#delegate-end-date-alt').dispatchEvent(this.getEvent());
    }
    if(!this.delegateValidateInited) {
      var validatorOpts = {
        invalidHandler: function(form, validator) {
          var errors = validator.numberOfInvalids();
          if (errors) {
            var element = validator.errorList[0].element;
            element.focus();
            if(jQuery(element).hasClass('timepicker'))
              jQuery(element).parent().find('select.timepicker-selector').powerselect().trigger.focus();
          }
        },
        errorPlacement: function(error, element) {
          if (element.hasClass("hasDatePicker") || element.hasClass("timepicker"))
            error.insertAfter(element.closest('.date-time-box'));
          else if(element.hasClass("search-select"))
            error.appendTo(element.closest('#delegatee-id-alt'));
          else
            error.insertAfter(element);
        },
        showErrors: function (errorMap, errorList) {
          this.defaultShowErrors();
          errorList.forEach(function(error) {
            // Link error message with powerselect
            if(error.element.tagName === 'SELECT')
              jQuery(error.element).powerselect('validated');
  
            // Link error message with Timepicker
            else if(error.element.classList.contains('timepicker'))
              jQuery(error.element).trigger('invalid');
          });
        },
        ignore: 'fieldset:hidden select, fieldset:hidden input, fieldset:hidden textarea',
      };
      jQuery('#delegate-approval-form').validate(validatorOpts);
      this.delegatevalidateInited = true;
    }

    jQuery('#delegatee-id-alt').on('update', function() {
      jQuery('#delegate-note').toggleClass('hide', jQuery(this).powerselect('value').val.contract_privilege);
    });


  },

  delegationRequest: function($form, delegeteModal, postURL, type){
    var self = this;
    var formData = [];
    var currentDelegateeVal;
    var convertedStartDate;
    var convertedEndDate;
    $form.submit(function(e){
      e.preventDefault();
      if($form.valid()){
        currentDelegateeVal = jQuery('#delegatee-id-alt').powerselect('value');
        if(typeof(currentDelegateeVal.val) !== 'undefined') {
          jQuery('#delegatee-id').val(currentDelegateeVal.val.id);
        }
        convertedStartDate = Date.parseExact(jQuery("#delegate-start-date-alt").val(), DateUtils.DATE_PARSE_STRING)
        convertedEndDate = Date.parseExact(jQuery('#delegate-end-date-alt').val(), DateUtils.DATE_PARSE_STRING)
        jQuery('#delegate-start-date').val(convertedStartDate.toString('dd-MM-yyyy')+' '+jQuery('#delegate-start-time').val());
        if(convertedEndDate && convertedEndDate != "") {
          jQuery('#delegate-end-date').val(convertedEndDate.toString('dd-MM-yyyy')+' '+jQuery('#delegate-end-time').val());
        }
        formData = $form.serializeArray();
        performServerCall({
          url: postURL,
          type: type,
          data: formData
        }).then(function(response){
          if(typeof(response) === 'object') {
            new FSToastr({
              message: I18n.t('portal.profile.delegation_success_msg'),
              type: "success"
            }, true);
            delegeteModal.hide();
            self.setLocalDelegateData(false, response.delegation);
          }
        });
      }
    });
    $form.submit();
  },

  setLocalDelegateData: function(isPageData, updatedData) {
    var delegateData = {};
    var $delegateeId = jQuery('#delegatee-id-alt').powerselect('value');
    if(isPageData) { // for page load with delegation data 
      delegateData = {
        name        : this.pageData.delegation.delegatee.name || '',
        email       : this.pageData.delegation.delegatee.email || '',
        start_date  : Date.parse(this.pageData.delegation.start_date) || '',
        end_date    : Date.parse(this.pageData.delegation.end_date) || ''
      }
    } else {
      if(!this.isEditDelegate) { // Create new delegation 
        delegateData = {
          name : $delegateeId.val.name,
          email : $delegateeId.val.email,
          start_date : updatedData.start_date,
          end_date : updatedData.end_date
        }
        this.pageData.delegation.delegatee = {};
        this.pageData.delegation.end_date = updatedData.end_date;
        this.pageData.delegation.start_date = updatedData.start_date;
        this.pageData.delegation.delegatee.name = $delegateeId.val.name;
        this.pageData.delegation.delegatee.email = $delegateeId.val.email;
        this.pageData.delegation.notes = updatedData.notes;

      } else { // Edit exsting delegation 
        delegateData = {
          name        : this.pageData.delegation.delegatee.name,
          email       : this.pageData.delegation.delegatee.email,
          start_date  : this.pageData.delegation.start_date,
          end_date : Date.parseExact(jQuery('#delegate-end-date-alt').val(), DateUtils.DATE_PARSE_STRING) 
        }
        this.pageData.delegation.end_date = updatedData.end_date;
        this.pageData.delegation.notes = updatedData.notes;
      }
    }
    this.showDelegationDetails(delegateData);       
  },

  removeDelegete: function(){
    performServerCall({
      url: API_URLS.profile.destroyDelegation,
      type: 'DELETE',
    }).then(function(response){
      if( response.delegate === null){
        new FSToastr({
          message: I18n.t('portal.profile.delegate_off_msg'),
          type: "success"
        }, true);
        jQuery('.delegate-approvals-sec').addClass('hide');
        jQuery('.delegation-approval-banner').addClass('hide-imp');
        jQuery('#before-delegation').removeClass('hide');
      } 
    });
  },

  profileFormSubmit: function(){
    var self = this;
    var formData = new FormData(self.doms.profileFields[0]);
    if(self.doms.profileFields.valid()){
      performServerCall({
      url  : API_URLS.profile.update,
      processData: false,
      contentType: false,
      type : 'POST',
      data : formData
    }).then(function(response){
      new FSToastr({
          message: I18n.t('portal.profile.update_success'), 
          type: "success"
        }, true);
      });
    }
  },

  passwordResetInit: function(){
    var self = this;
    var $passwordResetForm;
    jQuery('#change-password').on(self.events.CLICK, function(){
      var passwordResetModal = FSModal({
        title: I18n.t('portal.profile.change_password'),
        template: 'password_reset',
        modal_class: 'password-reset-modal',
        template_data: {'password_reset_url': API_URLS.profile.updatePassword },
        submit_label: I18n.t('portal.confirm'),
        submit_callback: function(){
          $passwordResetForm = jQuery('#password-reset');
          if($passwordResetForm.valid()){
            $passwordResetForm.submit();
          }         
        }
      });
      jQuery('#password-reset').validate(self.validatorOpts);
    });

  },

  setUserAvatar: function(input){
    var self = this;
    if (input.files && input.files[0]) {
      var reader = new FileReader();
      reader.onload = function (e) {
        jQuery('.user-info-card .user-profile-pic, .user-profile-holder').addClass('hide-imp');
        self.doms.updatedImage.attr('src', e.target.result).removeClass('hide');
        self.doms.removeAvatar.removeClass('hide');
        jQuery('.default-avatar-box').addClass('hide');
      }
      reader.readAsDataURL(input.files[0]);
    }
  },

  removeUserAvatar: function(){
    this.doms.updatedImage.attr('src', '').val('').addClass('hide');
    this.doms.removeAvatar.addClass('hide');
    jQuery('.user-info-card .user-profile-pic, .user-info-card .user-profile-holder').addClass('hide-imp');
    jQuery('#user-avatar-attributes-destroy').val('1');
    jQuery('.default-avatar-box').removeClass('hide');
  },

  setValidators: function() {
    
    $.validator.addMethod("password_confirmation", function(value, element){
      return ($(element).val() == $("#password").val());
    }, I18n.t('portal.validator.password_do_not_match'));

  },
  
  afterRender: function(){
    this.doms = {
      profileSubmit              : jQuery('#profile-submit'),
      profileFields              : jQuery('#profile-fields'),
      updatedImage               : jQuery('#updated-image'),
      removeAvatar               : jQuery('#remove-avatar'),
      updateUserAvatar           : jQuery('#update-user-avatar')
    };
    this.doms.profileFields.validate(this.validatorOpts);
    this.setValidators();
  }, 

  getEvent: function () {
    var event;
    if (typeof (Event) === 'function') {
      event = new Event('change');
    }
    else {
      event = document.createEvent('Event');
      event.initEvent('change', true, true);
    }
    return event;
  },

  removeEvents: function(){
    jQuery(window).off(this.nameSpace);
    jQuery(document).off(this.nameSpace);
  },

  getTimeWithOutZone: function(dateTime){
    if (dateTime.length > 20) {
      return dateTime.substr(0, 19);
    }
  },

  initProfileV2: function(templateData) {
    // config tabs
    this.assetTabs = [];
    if (PORTAL.show_documents) {
      this.assetTabs.push('documents');
    }
    if (FEATURES.cmdb_enabled) {
      this.assetTabs.push('assets', 'softwares');
    }
    var urlParams = new URLSearchParams(window.location.search);
    var currentTab = urlParams.get('tab');
    templateData['assetTabs'] = this.assetTabs;
    templateData['currentTab'] = currentTab;

    $(PAGE_MAIN).html(PAGES_TEMPLATES.profile_edit_v2(templateData));
    DOC_BODY.setAttribute('class', 'enhanced-layout');

    // init pagination
    var pageno;
    var self = this;
    this.assetTabs.forEach(function(tab) {
      pageno = currentTab === tab && urlParams.get('page') || self.paginationConfig.initialPage;
      self.paginateUserAssetsTab(self, pageno, tab);
    });
  },

  paginateUserAssetsTab: function(self, page, tab) {
    new FsPagination({
      pageno: Number(page),
      ulId: 'ul-' + tab + '-list',
      urlKey: 'user_assets.' + tab,
      liClass: 'obj-row obj-list-item',
      perPage: self.paginationConfig.perPageCount,
      navId: 'nav-' + tab + '-list',
      filterOpts: {
        tab: tab
      },
      tmpl: self.templates[(tab === 'softwares' ? 'assets' : tab)]
    });
  },

  handleAssetTabsUrlHistory: function(e, historyCtx) {
    var currentPageNo = jQuery('#nav-' + e.target.id + '-list .current').attr('data-page-no');
    if (historyCtx) {
      if (!currentPageNo) return;
      // paginate tab data
      var params = new URLSearchParams(historyCtx.querystring);
      var toPageNo = params.get('page') || currentPageNo != 1 && 1;
      if (toPageNo && toPageNo != currentPageNo) {
        this.paginateUserAssetsTab(this, toPageNo, params.get('tab'));
      }
    } else {
      // update URL 'tab, pagination param'
      var path = window.location.pathname;
      if (e.target.id !== 'user-profile') {
        path += '?tab=' + e.target.id;
      }
      if (currentPageNo && currentPageNo != 1) {
        path += ('&page=' + currentPageNo + '&per_page=' + this.paginationConfig.perPageCount);
      }
      window.history.pushState({ path: path }, '', path);
    }
  },

  handleDelegationinfo: function(templateData) {
    var delegationInfos = [
      {
        header: I18n.t('portal.profile.delegate_approval'),
        description: I18n.t('portal.profile.delegate_approval_msg'),
        check: !TEMP_FLAGS.is_delegate_eob_eof || (!EOB_EOF_DATA.onboarding && !EOB_EOF_DATA.offboarding)
      },
      {
        description: I18n.t('portal.profile.delegate_eob_eof_info'),
        check: EOB_EOF_DATA.onboarding && EOB_EOF_DATA.offboarding
      },
      {
        description: I18n.t('portal.profile.delegate_eob_info'),
        check: EOB_EOF_DATA.onboarding && !EOB_EOF_DATA.offboarding
      },
      {
        description: I18n.t('portal.profile.delegate_eof_info'),
        check: EOB_EOF_DATA.offboarding && !EOB_EOF_DATA.onboarding
      }
    ];
    var delegatedInfo = delegationInfos.find(function(info) { return info.check });
    templateData['delegateHeader'] = delegatedInfo.header || I18n.t('portal.profile.delegate_settings');
    templateData['delegateDesc'] = delegatedInfo.description;
  }
}

function profileEdit(ctx) {
  if(USER_INFO.is_agent && !USER_INFO.occassional_agent_without_daypass)
    window.location.href = PAGE_URLS.profile;
  else {
    // ProfileV2 tabs navigation
    if (jQuery('[page="profile_edit"].enhanced-layout').length) {
      var tab = new URLSearchParams(window.location.search).get('tab') || 'user-profile';
      jQuery('#user-info-tabs .tablist button#' + tab).trigger('click', ctx);
    } else {
      new ProfileEdit(ctx);
    }
  }
}

function detachUserAssetsTabEvent(ctx, next) {
  !page.current.startsWith(PAGE_URLS.profile) && jQuery('#user-info-tabs .tablist button').off();
  next();
}
