var shareTicketModal = function(options) {
  this.setProps(options)
  // begin rendering
  this.init();
  this.renderSharerListComponent();
  this.renderSearchSharerMulitselect();
  this.attachEvents();
}

shareTicketModal.prototype.constructor = shareTicketModal;

shareTicketModal.prototype.setProps = function(options) {
  this.ticket = options.ticket;
  this.ctx = CURR_PAGE_CONTEXT.ctx;
	this.apiBaseUrl = API_URLS.ticket.show + '/' + this.ctx.params.ticketId;
  this.refreshTicketDataOnClose = false; // to check once modal closed, refresh ticket data
  var isAllowedAccess = this.ticket.is_accessible_without_share;
  this.permission = {
    canAddNewSharer: isAllowedAccess && !restrict_share_ticket,
    canRemoveSharer: isAllowedAccess && !restrict_share_ticket,
    canSharePublicLink: PORTAL.is_ticket_public_share_config_enabled
  }
  this.setSharers(options.ticket);
}

shareTicketModal.prototype.init = function () { 
  var templateData = { permission:  this.permission, ticket: this.ticket};
  this.shareTicketModalInstance = FSModal({
    template: "share_ticket_modal",
    template_data: templateData,
    hide_submit_button: true,
    hide_cancel_button: true,
    modal_class: 'share-ticket-modal',
  });

  if(this.permission.canSharePublicLink) {
    // add tooltip for copy link action
    this.tooltip = FsTooltip({
      targetParent: document.querySelector('.copy-public-link-icon'),
      targetSelector: '#copy-public-link',
      tooltipText: I18n.t('portal.common.copied'),
      skipDefaultEvent: true
    });
  }
}

shareTicketModal.prototype.renderSharerListComponent = function() {  
  document.getElementById('ticket-sharer-list').innerHTML = PARTIALS.sharer_list({
    ticketSharers: this.sharers,
    permission: this.permission
  });
}

shareTicketModal.prototype.renderSearchSharerMulitselect = function() {
  // if user doesn't have permission to add new sharer
  // skip search powerselect rendering
  if(!this.permission.canAddNewSharer) {
    return;
  }
  var self = this;
  var sharerPowerSelectOpts = {
    el: document.getElementById('search-sharer-multiselect-dropdown'),
    optionTemplate: 'cc_email_option',
    className: 'share-search-power-select',
    inputName: 'sharer-for',
    inputId: 'sharer-input',
    inputClass: 'required email',
    value: '',
    getOptIDs: true,
    multiselect: true,
    placeholder: I18n.t('portal.tickets.share_modal.search_placeholder'),
    ajax: {
      url: API_URLS.ticket.portalUserSearch,
      data: function (t) {
        let data = { query: t };
    
        if (self.ticket.workspace_id) {
          if(FEATURES.msp) {
            data.belongs_to_workspace_ids = self.ticket.workspace_id 
          }
          else {
            data.workspace_id = self.ticket.workspace_id;
          }
        }
    
        if (self.ticket.group_id) {
          data.group_id = self.ticket.group_id;
        }
    
        return data;
      },
      method: 'GET'
    },
    templateData: function (response) {
      var currentlySelectedOptions = jQuery('#search-sharer-multiselect-dropdown').powerselect('idValues');
      return response.results.filter(function(user) {
        return !(self.sharerIds.includes(user.id) || currentlySelectedOptions.includes(user.id));
      }).map(function(user)  {
        return {
          id: user.id,
          displayText:  user.name || user.email,
          text: user.email,
          name: user.name,
          email: user.email,
        };
      });
    }
  }; 
  new PowerSelect(sharerPowerSelectOpts);
  // calculate the powerselect width as it is positioned absolute, to show all the powerselect options
  setTimeout(function() {
    var shareSearchPowerSelectEle = document.getElementsByClassName('share-search-power-select');
    var shareSaveBtnEle = document.getElementById('share-save');
    if(shareSearchPowerSelectEle && shareSearchPowerSelectEle.length ) {
      var shareSaveBtnWidth = shareSaveBtnEle ? shareSaveBtnEle.getBoundingClientRect().width : 0;
      shareSearchPowerSelectEle[0].style = 'width: calc(100% - ' + (shareSaveBtnWidth + 48) +'px)';
    }
  });
}


shareTicketModal.prototype.attachEvents = function() {
  // close modal
  document.getElementById('share-modal-close-btn').addEventListener('click', this.closeModalHandler.bind(this));

  // add new sharer handler
  if (this.permission.canAddNewSharer && !restrict_share_ticket) {
    document.getElementById('share-save').addEventListener('click', this.addNewSharersHandler.bind(this));
  }
  
  // remove sharer handler
  if (this.permission.canRemoveSharer && !restrict_share_ticket) {
    document.getElementById('ticket-sharer-list').addEventListener('click', this.removeSharerHandler.bind(this));
  }
  
  if(this.permission.canSharePublicLink) {
    // copy public share link
    document.getElementById('copy-public-link').addEventListener('click', this.copyPublicLinkHandler.bind(this));
  }
}

shareTicketModal.prototype.setSharers = function(ticket) {
  this.sharers = ticket.ticket_sharers || [];
  this.sharerIds = this.sharers.map((sharer) => sharer.id);
  // ticket requester shouldn't be listed in user suggestion dropdown options
  this.sharerIds.push(ticket.requester_id);
}

/**
 * event listner handers
 */
shareTicketModal.prototype.closeModalHandler = function (){
  this.shareTicketModalInstance.hide();
  if(this.refreshTicketDataOnClose) {
    ticketShow(this.ctx);
  }
}

shareTicketModal.prototype.addNewSharersHandler = function(event) {
  var selectedSharersIds = jQuery('#search-sharer-multiselect-dropdown').powerselect('idValues').join();
  // attaching the ticket cc_emails, otherwise if we send the cc_emails as empty text
  // in backend it will be reset all the cc_emails
  var cc_emails = (this.ticket.cc_emails || []).map(function(cc){
    return cc.email;
  }).join();
  if(selectedSharersIds) {
    event.target.setAttribute('disabled', true);
    var payload = {
      helpdesk_ticket: {
        sharer_ids: selectedSharersIds,
        cc_email: { cc_emails }
      }
    };
    this.saveNewSharer(payload).finally(function() {
      event.target.removeAttribute('disabled');
    });
  }
}

shareTicketModal.prototype.removeSharerHandler = function(event) {
  var removeSharerBtnEle = event.target.closest('[data-remove-sharer-id]');
  if(removeSharerBtnEle) {
    removeSharerBtnEle.setAttribute('disabled', true);
    this.removeSharer(removeSharerBtnEle.getAttribute('data-remove-sharer-id')).finally(function() {
      removeSharerBtnEle.removeAttribute('disabled');
    });
  }
}

shareTicketModal.prototype.copyPublicLinkHandler = function (event) {
  var self = this;
  if(this.ticket.public_url) {
    portalUtils.copyToClipboard(this.ticket.public_url);
    // add aria-label for the button as copied for screen-reader
    event.target.setAttribute('aria-label', I18n.t('portal.common.copied'));
    // show tooltip
    this.tooltip.showTooltip(event);
    
    // hide tooltip after 2 sec
    setTimeout(function() {
      self.tooltip.hideTooltip();
      event.target.removeAttribute('aria-label');
    }, 2000);
  }
}

// api requests
shareTicketModal.prototype.fetchTicket = function() {
  var self = this;
  return performServerCall({
    url: self.apiBaseUrl,
    type: "GET",
    getPageData: true
  }).then(function(response){
    self.setSharers(response.ticket);
    return response;
  });
}

shareTicketModal.prototype.saveNewSharer = function(payload) {
  var self = this;
  var errorMessages = ['invalid_users', 'current_user_not_part_of_any_department', 'shared_users_not_part_of_current_user_departments'];
  return performServerCall({
    url: self.apiBaseUrl + '/add_people',
    type: 'PUT',
    data: payload
  }).then(function(response) {
    self.refreshTicketDataOnClose = true;
    return self.fetchTicket();
  }).then(function() {
    self.renderSharerListComponent();
    // reset sharer-multiselect selected values
    jQuery('#search-sharer-multiselect-dropdown').powerselect('setMultiSelectSearchValue', [], []);
  }).catch(function(err) {
    var err_msg = JSON.parse(err.responseText).error;
    var message = I18n.t('portal.common.something_went_wrong');
    if (err_msg === 'max_limit_exceeded') {
      message = I18n.t('portal.max_sharer_emails_added');
    } else if (errorMessages.includes(err_msg)) {
      message = I18n.t('portal.' + err_msg);
    }
    new FSToastr({
      message, 
      type: 'error'
    }, true);
  });
}

shareTicketModal.prototype.removeSharer = function(sharerId) {
  var self = this;
  return performServerCall({
    url: self.apiBaseUrl + '/sharers/'+ sharerId,
    type: 'DELETE'
  }).then(function() {
    self.refreshTicketDataOnClose = true;
    return self.fetchTicket();
  }).then(function() {
    self.renderSharerListComponent();
  }).catch(function() {
    new FSToastr({
      message: I18n.t('portal.common.something_went_wrong'),
      type: 'error'
    }, true);
  })
}
