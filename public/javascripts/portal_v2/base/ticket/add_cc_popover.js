var addCCPopover = function(options) {
  this.setProps(options);
  this.init();
  this.renderUserSearchComponent();
  this.renderCcEmailListComponent();
  this.attachEvents();
}

addCCPopover.prototype.constructor = addCCPopover;

addCCPopover.prototype.setProps = function(options) {
  this.ctx = CURR_PAGE_CONTEXT.ctx;
	this.apiBaseUrl = API_URLS.ticket.show + '/' + this.ctx.params.ticketId;
  this.targetId = options.targetId;
  this.triggerId = options.triggerId;
  this.ticket = options.ticket;
  this.refreshTicketDataOnClose = false;
  // store on going deleting cc emails
  this.deletingCCEmails = new Map();
  this.requesterField = options.ticket_fields && options.ticket_fields.find(function(field) {
    return field.field_type === 'default_requester'
  });
  this.permission = {
    canAddNewCC: !this.ticket.archived && this.ticket.is_accessible_without_share,
    canRemoveCC: !this.ticket.archived && this.ticket.is_accessible_without_share
  }
  this.restrictCCOptions = this.requesterField.field_options.portalcc && (this.requesterField.field_options.portalcc_to === 'company' && requester_has_no_department);
  this.setTicketCcs(this.ticket);
}

addCCPopover.prototype.setTicketCcs = function(ticket) {
  this.ticketCcs = ticket.cc_emails || [];
  this.ticketCcEmails = this.ticketCcs.map(function(cc) {
    return cc.email;
  })
}

addCCPopover.prototype.init = function() {
  var templatePartials = PARTIALS.add_cc_popover({
    permission: this.permission
  });
  new FsPopover({ 
    template: templatePartials,
    targetId: this.targetId, 
    triggerId: this.triggerId,
    className: 'add-cc-popover',
    windowPaddingOffset: 32,
    afterClose: this.afterClosePopover.bind(this)
  })
}

addCCPopover.prototype.renderCcEmailListComponent = function() {  
  document.getElementById('ticket-cc-emails-list').innerHTML = PARTIALS.ticket_cc_email_list({
    ccEmails: this.ticketCcs,
    permission: this.permission
  });
  if(this.restrictCCOptions) {
    jQuery('.cc-email-popover-list-item button').hide(); //hide the remove CC buttons
  }
}

addCCPopover.prototype.renderUserSearchComponent = function() {
  // skip rendering power-select component, if user doesn't have canAddNewCC permission
  if(!this.permission.canAddNewCC) {
    return;
  }
  var self =this;
  var canCcAnyEmail = !(this.requesterField && this.requesterField.field_options.portalcc && this.requesterField.field_options.portalcc_to === 'company');
  var addCcPowerSelectOpts = {
    el: document.getElementById('search-cc-emails-multiselect-dropdown'),
    className: 'cc-search-power-select',
    inputName: 'cc-email',
    inputId: 'cc-email-input',
    value: '',
    getOptIDs: true,
    optionTemplate: 'cc_email_option',
    placeholder: I18n.t('portal.tickets.add_cc_placeholder'),
    multiselect: true,
    addFreeText: true,
    validateFreeText: function(currentInputValue) {
      // check if the entered value is valid email
      if(currentInputValue && isValidEmail(currentInputValue)) {
        // check if currentInputValue is not part of existing ccEmails nor in the currentlySelectedOptions options 
        var currentlySelectedOptions = jQuery('#search-cc-emails-multiselect-dropdown').powerselect('valueList')
        return !(self.ticketCcEmails.includes(currentInputValue) || currentlySelectedOptions.includes(currentInputValue));
      } else {
        return false;
      }
    }
  }; 

  if(!canCcAnyEmail) {
    if(this.restrictCCOptions) {
      jQuery('.cc-search-add-container').hide();//hide the search users power select when requester is not part of any dept
    }
    // disabled addFreeText, add ajax config, template data and placeholder
    // in case, only department users can be cc'ed in the ticket
    // to perform serach operations
    addCcPowerSelectOpts.addFreeText = false;
    addCcPowerSelectOpts.placeholder = I18n.t('portal.tickets.add_dep_cc_placeholder');

    addCcPowerSelectOpts.ajax = {
      method: 'GET',
      url: API_URLS.ticket.ccSearch,
      data: function (t) {
        var obj = { query: t };
        if(FEATURES.msp) {
          obj.belongs_to_workspace_ids = this.ticket.workspace_id;
        }
        return obj; 
      }.bind(this)
    };
    
    addCcPowerSelectOpts.templateData = function (response) {
      var currentlySelectedOptions = jQuery('#search-cc-emails-multiselect-dropdown').powerselect('value');
      var filteredResults =  response.cc_emails.filter(function(user) {
        return !(self.ticketCcEmails.includes(user.email) || currentlySelectedOptions.includes(user.email));
      });
      return filteredResults.map(function(user){
        return  {
          id: user.email,
          displayText:  user.name || user.email,
          text: user.email,
          name: user.name,
          email: user.email
        }
      });
    }
  }
  
  this.powerSelectInstance = new PowerSelect(addCcPowerSelectOpts);
}



addCCPopover.prototype.attachEvents = function() {
  // add cc
  if(this.permission.canAddNewCC && !this.restrictCCOptions) {
    document.getElementById('cc-save').addEventListener('click', this.addNewCCHandler.bind(this));
  }
  
  // remove cc
  if(this.permission.canRemoveCC && !this.restrictCCOptions) {
    document.getElementById('ticket-cc-emails-list').addEventListener('click', this.removeCCHandler.bind(this));
  }
}

// event handlers
// add new cc event handler
addCCPopover.prototype.addNewCCHandler = function() {
  var ccSaveBtn = document.getElementById('cc-save');
  // in case of addFreeText, get the select emails from valueList else from idValues, for power select
  let valuePath = this.powerSelectInstance.config.addFreeText ? 'valueList': 'idValues'
  var selectedCcEmails = jQuery('#search-cc-emails-multiselect-dropdown').powerselect(valuePath);
  if(selectedCcEmails.length) {
    ccSaveBtn.setAttribute('disabled', true)
    var ccEmailPayload = [];
    // merge both new cc_emails and existing emails emails
    this.ticketCcs.forEach(function(cc) {
       ccEmailPayload.push(cc.email)
    });
    selectedCcEmails.forEach(function(email) {
      ccEmailPayload.push(email);
    });
    var payload = {
      helpdesk_ticket: {
        sharer_ids: '',
        cc_email: { cc_emails:  ccEmailPayload.join()}
      }
    };
    this.saveCcEmails(payload).finally(function() {
      ccSaveBtn.removeAttribute('disabled');
    });
  }
}

/**
 * remove cc event handler, grabbing the remove cc_email by data attributes
 * as since event binded on the cc_emails list container
 * */ 
addCCPopover.prototype.removeCCHandler = function (event) {
  var self = this;
  var removeCCBtnEle = event.target.closest('[data-remove-cc-email]');
  if(removeCCBtnEle) {
    removeCCBtnEle.setAttribute('disabled', true);
    var toBeRemoveCcEmail = removeCCBtnEle.getAttribute('data-remove-cc-email');
    self.deletingCCEmails.set(toBeRemoveCcEmail, true);
    // collect all the cc emails, except all the deleting state cc emails
    var ccEmailPayload = this.ticketCcs.filter(function(cc) {
      return !self.deletingCCEmails.has(cc.email);
    }).map(function(ccEmail){
      return ccEmail.email;
    });
    var payload = {
      helpdesk_ticket: {
        sharer_ids: '',
        cc_email: { cc_emails:  ccEmailPayload.join()}
      }
    };
    this.saveCcEmails(payload)
    .finally(function() {
      // once request success/faliure remove the currently deleted emails from deletingCCEmails map
      self.deletingCCEmails.delete(toBeRemoveCcEmail);
      // remove the disable attribute, once request completed
      removeCCBtnEle.removeAttribute('disabled');
    })
  }
}

addCCPopover.prototype.afterClosePopover = function() {
  if(this.refreshTicketDataOnClose) {
    ticketShow(this.ctx);
  }
}

// api requests

/**
 * Fetch the tickets data
 */
addCCPopover.prototype.fetchTicket = function() {
  var self = this;
  return performServerCall({
    url: self.apiBaseUrl,
    type : "GET",
    getPageData: true
  }).then(function(response){
    self.setTicketCcs(response.ticket);
    return response;
  });
}

/**
 * save cc email, for both new or remove, the same api will be invoking, with merged cc_emails list
 * @param {*} payload - cc_payload
 */
addCCPopover.prototype.saveCcEmails = function(payload) {
  var self = this;
  return performServerCall({
    url: self.apiBaseUrl + '/add_people',
    type: 'PUT',
    data: payload
  }).then(function(response) {
    self.refreshTicketDataOnClose = true;
    var toasterType = 'success';
    var message = '';
    var errorResponses = response.dropped_emails;
    if (errorResponses && errorResponses.length) {
      message = '<b>' + I18n.t('portal.tickets.cc_emails_success') + '</b>';
      message += '<b>' + I18n.t('portal.tickets.cc_emails_failure') + ':</b>';
      errorResponses.forEach(function (item) {
        message += '<br/>' + item;
      });
      toasterType = 'error';
    } else {
      if (response.added_emails.length) {
        message += '<b>' + I18n.t('portal.added_emails_to_cc', { added_emails: response.added_emails.length }) + '</b><br/>';
      }
      if (response.removed_emails.length) {
        message += '<b>' + I18n.t('portal.removed_emails_from_cc', { removed_emails: response.removed_emails.length }) + '</b>';
      }
    }

    new FSToastr({
      message,
      type: toasterType
    }, true);
    return self.fetchTicket();
  }).then(function(response) {
    self.renderCcEmailListComponent();
    // reset sharer-multiselect selected values
    jQuery('#search-cc-emails-multiselect-dropdown').powerselect('setMultiSelectSearchValue', [], []);
  }).catch(function(err) {
    var err_msg = JSON.parse(err.responseText).error;
    var message = I18n.t('portal.common.something_went_wrong');
    if (err_msg === 'max_limit_exceeded') {
      message = I18n.t('portal.max_cc_emails_added', { max_count: 50 });
    }
    new FSToastr({
      message, 
      type: 'error'
    }, true);
  });
}
