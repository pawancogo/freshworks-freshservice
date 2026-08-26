var requesterFieldBuilder = function(options) {
  var default_options = {
    reqInputId         : 'helpdesk_ticket_email',
    reqInputClass      : 'required email',
    reqInputName       : this.name,
    reqNameInputName   : 'helpdesk_ticket[name]',
    callbackDepartment : function(){}
  }
  this.options = Object.assign(default_options, options);
  this.render(options.feed_json);
}

requesterFieldBuilder.prototype = {

  render: function(feed_json){
    var opts = feed_json.field_options;
    var addCCEnabled = PORTAL.logged_in && opts.portalcc && (opts.portalcc_to === 'all'|| (opts.portalcc_to === 'company' && USER_INFO.departments.length));

    this.options.container.append(PARTIALS.requester_field({
      label            : feed_json.label,
      reqInputId       : this.options.reqInputId,
      reqInputName     : this.options.reqInputName,
      reqNameInputName : this.options.reqNameInputName,
      searchEnabled    : FEATURES.requester_search,
      addCCEnabled     : addCCEnabled,
      user_email       : (PORTAL.logged_in) ? USER_INFO.email : ''
    }));

    
    
    if(FEATURES.requester_search) {
      this.enableRequesterSearch();
    }

    if(addCCEnabled) {
      document.getElementById('ticket-add-cc').addEventListener('click', function(ev){
        document.getElementById('cc-container').classList.toggle('show');
        var pressed = ev.currentTarget.getAttribute('aria-pressed');
        ev.currentTarget.value = I18n.t('portal.tickets.' + ((pressed == 'true') ? 'add_cc':'hide_cc'));
        ev.currentTarget.toggleAria('pressed');
      });
  
      this.construct_addCc(feed_json.field_options);  
    }

    // If email is new requester then a "name" field will be shown to the user as an optional input in the request form
    var checkRequester = this.checkRequester.bind(this);
    document.getElementById(this.options.reqInputId).addEventListener('blur', function() {
      setTimeout(checkRequester,0)
    });
  },

  enableRequesterSearch: function(){
    var autocomplete_container = document.querySelector('.req-search');

    // Enabling Autocomplete inside the email textbox
    var emailAutoComplete = new PowerSelect({
      el: autocomplete_container,
      autocomplete: true,
      ajax: {
        url: API_URLS.ticket.requesterSearch,
        data: function(t) {
          var params = {q: t};
          if(this.options.workspaceId) {
            params.belongs_to_workspace_id = this.options.workspaceId;
          }
          return params
        }.bind(this),
        method: 'GET'
      },
      templateData: function(data) {
        var results = data.results.filter(function(req) { return req.email !== null });   // Filtering out forgotten user
        return results.map(function(requester) {
          return {
            text: '<b>' + requester.details + '</b><div>' + requester.email + '</div>',
            val: requester.email
          }
        });
      },
      inputName: this.options.reqInputName,
      inputId: this.options.reqInputId,
      inputClass: this.options.reqInputClass,
      placeholder: I18n.t('portal.tickets.email'),
      escapeMarkup: true,
      value: PORTAL.logged_in ? USER_INFO.email : ''
    });

    var reqField = document.getElementById(this.options.reqInputId);
    var _self = this;
    autocomplete_container.addEventListener('update', function(){
      reqField.value = emailAutoComplete.selectedOption.val;
      if(_self.checkRequesterInitiated) {
        _self.checkRequester();
        jQuery(reqField).valid();
      }
    });
  },

  // Verifies the requester for entered Email
  checkRequester: function() {
    var loaderTarget = document.querySelector('.default_requester .power-select') || document.getElementById(this.options.reqInputId);
    this.checkRequesterInitiated = true;

    // Toggles the name input container for new Requester
    var toggleName = function(enable) { 
      var inpName = document.querySelector('#name_field input');
      inpName.disabled = !enable;
      inpName.parentElement.classList.toggle('slideDown', enable);
      loaderTarget.classList.remove('loading');

      clearTimeout(window.nameFieldAnimationTimer);
      window.nameFieldAnimationTimer = setTimeout(function() {
        $(inpName.parentElement).toggle(enable);
        window.nameFieldAnimationTimer = null;
      }, 400);
    };

    // var email = ev.currentTarget.value;
    var email = document.getElementById(this.options.reqInputId).value;

    if(!isValidEmail(email)) {
      toggleName(false);
      return
    }
      
    loaderTarget.classList.add('loading');
    var updateDepartment = this.options.callbackDepartment;
    var _self = this;

    var serverCall = performServerCall({
      url: API_URLS.ticket.verifyEmail,
      data: {
        v: email
      },
      method: 'GET'
    })
    serverCall.then(function(data) {
      _self.checkRequesterInitiated = false;
      toggleName(!data.user_exists);
      updateDepartment(data.user_departments);
      if(FEATURES.msp && this.options.callbackRequesterChange) {
        this.options.callbackRequesterChange(data.workspace_id)
      }
    }.bind(this));
    serverCall.catch(function() {
      _self.checkRequesterInitiated = false;
      toggleName(false);
    });
  },

  construct_addCc: function(options) {
    var ccContainer = document.querySelector('#cc-container');
    this.canCcAnyEmail = options.portalcc_to === 'all';
    var ccOptions = {
      el: ccContainer.querySelector('.cc-emails-container'),
      multiselect: true,
      addFreeText: true,
      validateFreeText: function(val){
        return isValidEmail(val);
      },
      autocomplete: true,
      placeholder: I18n.t('portal.tickets.add_cc_placeholder'),
      inputId: 'cc-emails',
      optionTemplate: 'cc_email_option'
    }

    if(options.portalcc_to === 'company') {
      ccOptions.placeholder = I18n.t('portal.tickets.add_dep_cc_placeholder');
      ccOptions.addFreeText = false;
    }
    ccOptions.ajax = {
      url: API_URLS.ticket.ccSearch,
      data: function(term) {
        var params = { query: term };
          if(this.options.workspaceId) {
            params.belongs_to_workspace_ids = this.options.workspaceId;
          }
          return params
      }.bind(this),
      method: 'GET'
    };
    ccOptions.templateData = function(params){
      return CcFieldUtils.getTemplateData(params.cc_emails, '.cc-emails-container', this.canCcAnyEmail);
    }.bind(this);

    new PowerSelect(ccOptions);
    this.attachCcSelectEvents();

    this.previouscCValueList = [];
    this.externalEmailMap = {};
    jQuery(ccOptions.el).on('change update', function() {
      var ccEmails = (jQuery(this).powerselect('value'));
      ccContainer.querySelector('[name="cc_emails"]').value = ccEmails.join(',');
    });

    this.popItemTimeout = null;

    jQuery(ccOptions.el).on('keydown', function(e) {
      if((e.keyCode === portalUtils.KEYS.BACKSPACE) && (e.target.value.trim().length === 0)) {
        clearTimeout(this.popItemTimeout);
        this.popItemTimeout = setTimeout(function() {
          jQuery(e.currentTarget).powerselect('popItem');
        }.bind(this), 300);
      }    
    }.bind(this));
  },

  attachCcSelectEvents: function() {
    var ccSelectElement = $('.cc-emails-container');
    ccSelectElement.on('SelectRemoteDataRendered', CcFieldUtils.focusFirstOption.bind(null, ccSelectElement.get(0)));

    if (this.canCcAnyEmail) {
      ccSelectElement.on('update', this.onCcUpdate.bind(this));
    }
  },

  onCcUpdate: function(ev) {
    var self = this;
    var ccField = ev.currentTarget;

    CcFieldUtils.updateHighLightExternalEmails(ccField, this.previouscCValueList, this.externalEmailMap, true, null, false, this.options.workspaceId);

    this.previouscCValueList = [].concat($(ccField).powerselect('valueList'));
  }
}
