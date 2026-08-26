function ticketNew(ctx) {

  if(!(this instanceof ticketNew)) {
    CURR_ROUTE_FUNC_CONTEXT = new ticketNew(ctx);
    return CURR_ROUTE_FUNC_CONTEXT;
  }

  if(!PORTAL.loggedIn && FEATURES.incident_enabled!==undefined && !FEATURES.incident_enabled) {
    page.show(PAGE_URLS.login);
    return false
  }

  setPageName(ctx);
  this.init(ctx);

}

// Ticket New Functions
window.addEventListener('DOMContentLoaded', function() {
  // Inheriting Ticket Form Prototype
  ticketNew.prototype = Object.create(ticketForm.prototype);

  // Adding ticket new related functions to the base object
  Object.assign(ticketNew.prototype, {
    init: function(ctx) {
      this.ctx = ctx;
      this.clickedSubmitButton = false;
      this.froalaImageUploadInprogress = false;
      // used for prevent duplication tickets
      this.isTicketSubmitting = false;
      this.render();
      var queryParams = getParams(ctx.path);
      var workspaceParam = queryParams.workspace_id ? ('?workspace_id=' + queryParams.workspace_id) : (FEATURES.msp && USER_INFO) ? ('?workspace_id=' + USER_INFO.workspace_ids[0]) : '';
      performServerCall({
        url: API_URLS.ticket.new + workspaceParam,
        method: 'GET',
        getPageData: true
      }).then(function(fieldsData){
        if (fieldsData && fieldsData.no_portal_workspaces_mapped) {
          this.showNoPortalWorkspacesMessage(fieldsData.no_portal_workspaces_mapped_message);
          return;
        }

        if(queryParams.description) {
          var descriptionField = fieldsData.ticket_fields.filter(function(field) {
            return field.field_type === 'default_description';
          })[0];
          if (descriptionField)
            descriptionField.value = queryParams.description.replace(/\+/g, ' ');
        }

        this.addWorkspaceField(fieldsData, queryParams.workspace_id);
        if (!fieldsData.ticket_fields || fieldsData.ticket_fields.length === 0) {
          this.showNoPortalWorkspacesMessage();
          return;
        }
        this.renderForm(fieldsData);
        this.addFroalaListeners();
      }.bind(this));

      document.getElementById('ticket-new-title').focus();

      // Redirect to Home page on clicking cancel button
      document.getElementById('btn-cancel').addEventListener('click', function(){
        page.show('/support/home');
      });
    },

    // Renders the layout of the page
    render: function() {
      $(PAGE_MAIN).html(PAGES_TEMPLATES.ticket_new({
        cmdb_enabled: FEATURES.cmdb_enabled,
        enableSolnSuggest: this.shouldEnableSolutionSuggest(),
        breadcrumbs: {
          list: [{
            url: PAGE_URLS.home,
            content: I18n.t('portal.home')
          },
          {
            // url: '#',
            content: I18n.t('portal.incident.report_issue'),
            lastLink: true
          }]
        },
        device42_cmdb_fields: [
          { name: 'asset_ids', id: 'helpdesk-ticket-cmdb-assets' },
          { name: 'device_ids', id: 'helpdesk-ticket-cmdb-devices' },
          { name: 'resource_ids', id: 'helpdesk-ticket-cmdb-resources' },
          { name: 'businessapp_ids', id: 'helpdesk-ticket-cmdb-services' }
        ]
      }));

      this.container       = document.getElementById('ticket-new-main');
      this.form            = document.getElementById('new-ticket-form');
      this.fieldsContainer = document.getElementById('new-ticket-fields');
      this.sidebar         = document.querySelector('.suggested-articles');
    },

    // Called from the ticketForm (ticket_form.js) after the render of the form is complete
    afterFormRender: function() {
      if(this.form.querySelector('[name="helpdesk_ticket[subject]"]')) {
        this.populateSubject();
        this.initSuggestSolutions();
      }
      this.renderAttachment();
      this.renderDraftWsInfoBanner();
      this.renderCapcha();
      if(FEATURES.cmdb_enabled)
        this.showAssociatedAsset();

      triggerFSEvent({
        event: FSEVENTS.PAGEUPDATE,
        detail: {
          ctx: this.ctx,
          page: PAGE_NAME[this.ctx.routePath],
          data: this.ticket_fields
        }
      });
    },

    //Configuration Data for Business Rules
    getConfigsForBusinessRules: function(){
      return {formSelector: '#new-ticket-form', submitSelector: '#btn-submit', moduleName: 'helpdesk_ticket', form_type: 'new_form'};
    },

    showNoPortalWorkspacesMessage: function(message) {
      var msg = message || I18n.t('portal.no_workspaces_mapped_to_portal');
      var fieldsEl = this.fieldsContainer || document.getElementById('new-ticket-fields');
      var bodyEl = document.getElementById('ticket-new-body');
      if (bodyEl) {
        bodyEl.classList.add('no-portal-ticket-empty');
      }
      if (fieldsEl) {
        fieldsEl.innerHTML = PARTIALS.no_portal_workspaces_empty_state({ message: msg });
      }
    },

    // This event(imageBeforeUpload, imageUploaderror, imageInserted) checks if an image upload is in progress for froala editor.
    // If a user clicks "submit" while an upload is ongoing,
    // form submission is delayed until the upload completes.
    imageBeforeUpload: function(event) {
      this.froalaImageUploadInprogress = true;
    },

    imageInserted: function(event) {
      if (event.detail.froalaPendingUploads !== 0) {
        return; // Early return if uploads are still pending
      }
      // froalaImageUploadInprogress is used before submiting the ticket so as soon as the froala upload is done
      // we are resetting it to false. so we'll avoid state clash.
      this.froalaImageUploadInprogress = false;
      if (this.clickedSubmitButton) {
        this.validateTicketForm();
      }
    },

    addFroalaListeners: function() {
      // imageInserted and ImageUploadError are doing the same thing so mapped to one
      this.boundImageBeforeUpload = this.imageBeforeUpload.bind(this);
      this.boundImageInserted = this.imageInserted.bind(this);
      // Add event listeners with the bound references
      document.addEventListener("imageBeforeUpload", this.boundImageBeforeUpload);
      document.addEventListener("imageInserted", this.boundImageInserted);
      document.addEventListener("imageUploaderror", this.boundImageInserted);
    },

    unbindEvents: function() {
      document.removeEventListener("imageBeforeUpload", this.boundImageBeforeUpload);
      document.removeEventListener("imageInserted", this.boundImageInserted);
      document.removeEventListener("imageUploaderror", this.boundImageInserted);
    },

    // Renders the attachment only if description in available
    renderAttachment: function(){
      if (this.form.querySelector('#ticket-attachments')) return;
      var descField = this.fieldsContainer.querySelector('fieldset.default_description');

      if(descField) {
        var attachmentContainer = document.createElement('fieldset');
        attachmentContainer.className = 'ticket-field attachment';
        attachmentContainer.id = 'ticket-attachments';

        this.fieldsContainer.insertBefore(attachmentContainer, descField.nextSibling);
        this.ticketAttachments = new FSAttachments('ticket-attachments');
      }

      $('#ticket-attachments').on('AttachmentDone', this.callAttachmentHandler.bind(this));
    },

    renderDraftWsInfoBanner: function() {
      if (!this.draftWsInfoConfig || localStorage.getItem('hideWsInfoSupportTicket')) return;
    
      var workspaceField = document.querySelector('fieldset.default_workspace');
      var draftWsBanner = document.querySelector('.workspace-info-banner');
      var fieldForm = document.querySelector('#ticket-new-body');
      draftWsBanner && draftWsBanner.remove();
      var bannerContainer = document.createElement('div');
      bannerContainer.className = 'ws-info-banner-container';
      if (workspaceField) {
        var banner = PARTIALS.insetup_ws_banner({
          bannerText: this.draftWsInfoConfig
        });
        bannerContainer.innerHTML = banner;

        $(this.container).on('click', '.workspace-info-banner .ficon-close', this.handleCloseWsInfoBanner.bind(this));  
      
        this.container.insertBefore(bannerContainer, fieldForm);
      }
    },
    
    handleCloseWsInfoBanner: function() {
      var draftWsBanner = document.querySelector('.workspace-info-banner');
      draftWsBanner.classList.add('hide-info');
      localStorage.setItem('hideWsInfoSupportTicket', true);
    },

    callAttachmentHandler: function(event) {
      var failedCount = Object.keys(event.detail.failedMap).length
      if (failedCount > 0) {
        $('#btn-submit').removeAttr('disabled').val(I18n.t("portal.submit"));
      }
      else if(this.clickedSubmitButton && failedCount === 0) {
        this.validateTicketForm();
      }
    },

    // Solutions suggest initialisation - Only if feature is available
    initSuggestSolutions: function() {
      if(this.shouldEnableSolutionSuggest()) {
        var subject = this.form.querySelector('[name="helpdesk_ticket[subject]"]');
        subject.addEventListener('change', this.suggestSolution.bind(this), true);
      }
    },

    // Identify / verfies the feature and settings to enable the solution suggestion
    shouldEnableSolutionSuggest: function(){
      if(!PORTAL.logged_in && FEATURES.solutions_enabled && FEATURES.auto_suggest_solutions)
        return true;
      else if(PORTAL.logged_in && FEATURES.auto_suggest_solutions)
        return true;
      else 
        return false;
    },

    // Display the Associate Asset Button and Init event listener
    showAssociatedAsset: function() {
      if(PORTAL.logged_in) {
        var renderAssetList = this.renderAssetList.bind(this);

        document.getElementById('ticket-new-associate-asset').classList.remove('hide');
        $("#helpdesk_ticket_email").off('blur.ticketNewAssociateAsset').on('blur.ticketNewAssociateAsset', function(){
          $('#ticket-new-associate-asset').toggleClass('hide', this.value != USER_INFO.email);
        });
          FEATURES.cmdb_enabled && $LAB.script(ITIL_ASSET_ASSOCIATION_CDN).wait(function() {
            var kwargs = {
              portalVersion: 'v2',
              moduleName: 'ticket',
              querySelectors: {
                triggerBtn: jQuery("#ticket-new-asso-asset-btn"),
                associateList: jQuery("#ticket-new-associate-asset-list"),
                associatedListIds: jQuery("#helpdesk-ticket-cmdb-item-ids"),
              },
              parentContainer: 'body',
              tableOpts: {
                minColWidth: 150,
                colWidth: {
                  name: 200
                },
                fixedCol: {
                  name: 2
                }
              },
              translations: {
                "no_results": I18n.t('portal.search.no_results'),
                "cancel": I18n.t("portal.cancel"),
                "associate_asset": FEATURES.itam_powered_from_device42 ? I18n.t('portal.assets.associate_inventory_and_services') : I18n.t('portal.assets.associate_asset'),
                "associate": I18n.t('portal.assets.associate'),
                "my_assets": I18n.t('portal.assets.my_assets'),
                "search_assets": I18n.t('portal.assets.search_other_assets'),
                "empty_asset": I18n.t('portal.assets.empty_asset'),
                "select_all": I18n.t('portal.aria.select_all'),
                "close_dialog": I18n.t('portal.aria.close_dialog'),
                "previous": I18n.t('portal.pagination.go_previous'),
                "next": I18n.t('portal.pagination.go_next'),
                "current": I18n.t('portal.pagination.current_page', { pageno: ' ' }),
                "page": I18n.t('portal.pagination.go_to', { pageno: ' ' })
              },
              searchEnabled: FEATURES.ticket_search_asset,
              previewMode: false,
              workspaceList: PORTAL.workspace_list,
              showD42View: FEATURES.itam_powered_from_device42,
              requestorId: USER_INFO.user_id,
              requestorName: USER_INFO.full_name,
              d42Url: D42_URL || ''
            };
            new AssetAssociate(kwargs);
          });
      }
    },

    // Renders the Associate Asset
    renderAssetList: function (assetList) {
      var updateAssetId = this.updateAssetId.bind(this);
      if (Array.isArray(assetList)) {
        if (assetList.length > 0) {
          var assetListHtm = PARTIALS.new_ticket_asset({
            asset: assetList
          });
          var $ul = document.getElementById('ticket-new-associate-asset-list');
          jQuery($ul).html(assetListHtm);
          var assetLi, assetNextLi;
          $ul.querySelectorAll('li button').forEach(function(btn) {
            btn.addEventListener('click', function() {
              assetLi = this.parentElement;
              assetNextLi = assetLi.nextElementSibling;
              if(assetNextLi){
                assetNextLi.querySelector("button").focus();
              }
              else{
                document.getElementById("ticket-new-asso-asset-btn").focus();
              }
              assetLi.parentElement.removeChild(assetLi);
              updateAssetId();
            }, true);
          });
          updateAssetId();
        }
      }
    },

    // Update Asset Id in the input
    updateAssetId: function() {
      var arrAssetIds = [];
      this.container.querySelectorAll('.new-ticket-rmv-asset').forEach(function(item) {
        if(item.getAttribute('data-asset-id')) 
          arrAssetIds.push(item.getAttribute('data-asset-id'));
      });
      document.getElementById('helpdesk-ticket-cmdb-item-ids').value = arrAssetIds.join(',');
      jQuery("#helpdesk-ticket-cmdb-item-ids").valid();
    },

    // Populate the subject field based on the queryparams
    // url param: @subject
    populateSubject: function() {
      var params = getParams(this.ctx.path);
      if(params.subject) {
        var subject = params.subject.split('+').join(' ');
        this.form.querySelector('[name="helpdesk_ticket[subject]"]').value = unescape(subject);
      }
    },

    // Renders the solution list that is based on the given subject
    suggestSolution: function(ev) {
      var term = ev.currentTarget.value;

      if(!term.trim().length) {
        document.getElementById('suggested-aricles-list').innerHTML = '';
        document.getElementById('soln-article-sr-update').innerHTML = '';
        this.sidebar.className = 'suggested-articles empty-list';
        return;
      };

      var solnSuggestData = { web: true, max_matches: 5, term: term };
      if (this.showWorkspaceField) {
        var workspace_id = document.querySelector('[name="helpdesk_ticket[workspace_id]"]').value;
        if (workspace_id) {
          solnSuggestData['workspace_id'] = workspace_id;
        }
      }
      var solnSuggest = performServerCall({
        url: API_URLS.solution.search,
        method: 'GET',
        data: solnSuggestData
      });

      solnSuggest.then(this.renderSolnList.bind(this));

      solnSuggest.catch(function(err) {
        console.log(err);
      });
    },

    renderSolnList: function(data) {
      var ul = document.getElementById('suggested-aricles-list');
      var subjectSol = document.getElementsByClassName('subject-solution-info')[0];
      var srMessage = document.getElementById('soln-article-sr-update');
      var li, a, i;

      ul.innerHTML = '';
      srMessage.innerHTML = '';
      subjectSol.innerHTML = I18n.t('portal.tickets.solution_message', {length: data.solutions.length});
      var arrSolutions = data.solutions;

      arrSolutions.map(function(article) {
        li = document.createElement('li');
        li.setAttribute('role', 'presentation');

        a = document.createElement('a');
        i = document.createElement('i');
        a.href = article.external_url || getCanonicalArticleLink(article.id, article.title);
        a.className = 'link' + ((article.external_url) ? ' external' : '');
        i.className = 'ficon-related-files';
        a.innerHTML = article.title;
        a.setAttribute('target', '_blank');

        if (article.external_url) 
          a.setAttribute('rel', 'noreferrer noopener');

        li.appendChild(i);
        li.appendChild(a);
        ul.appendChild(li);
      });

      if(arrSolutions.length) {
        srMessage.innerHTML = I18n.t('portal.aria.solution_suggest_message', {count: arrSolutions.length});
      }

      this.sidebar.className = 'suggested-articles soln-count-' + arrSolutions.length;
    },

    // Renders the captcha for non-loggedIn users
    renderCapcha: function() {
      if(!PORTAL.logged_in && (typeof RECAPTCHA_CONST.siteKey !== 'undefined')) {
        jQuery(this.fieldsContainer).append(PARTIALS.recaptcha({
          siteKey: RECAPTCHA_CONST.siteKey,
          serverUrl: RECAPTCHA_CONST.serverUrl,
          invisibleRecaptcha: RECAPTCHA_CONST.invisibleRecaptcha,
          callback: 'validateTicketCaptcha'
        }));
        if (RECAPTCHA_CONST.invisibleRecaptcha) {
          window.validateTicketCaptcha = function() {
            document.getElementById('btn-submit').removeAttribute('disabled');
          }
        }
      }
    },

    handleTicketSubmission: function(formData, parseError) {
      var ticketPost = performServerCall({
        url: API_URLS.ticket.show, // Same URL with POST method
        type: 'POST',
        method: 'POST',
        data: formData,
      });
    
      ticketPost
        .then(function (data) {
          new FSToastr(
            {
              message: I18n.t('portal.message.ticket_created'),
              type: 'success',
            },
            true,
            true
          );
    
          // Redirect based on login state
          const redirectUrl = PORTAL.logged_in
            ? PAGE_URLS.ticket_show + data.id
            : PAGE_URLS.home;
          page.show(redirectUrl);
        })
        .catch(parseError);
    },
    handleCaptchaAndSubmit: function(formData, parseError) {
      var captchaExecution = grecaptcha.enterprise
        ? grecaptcha.enterprise.execute()
        : grecaptcha.execute();
    
      captchaExecution
        .then(function(token) {
          if (token) {
            formData.push({
              name: 'g-recaptcha-response',
              value: token,
            });
    
            // Explicitly bind `this` to the current context
            this.handleTicketSubmission(formData, parseError);
          } else {
            // Handle invalid/empty token value
            new FSToastr(
              {
                message: I18n.t('portal.common.invalid_captcha'),
                type: 'error',
              },
              false,
              true
            );
    
            // Reset the form and re-enable the submit button
            document.getElementById('new-ticket-form').reset();
            $('#btn-submit').removeAttr('disabled').val(I18n.t('portal.submit'));
          }
        }.bind(this)) // Bind `this` here to maintain context
        .catch(function(error) {
          // Handle execution error
          console.error('Captcha execution failed', error);
          parseError(error);
        });
    },    

    // Form Submit in Ajax
    submit: function() {
      if (this.anyUploadInProgress()) {
        return;
      }
      $('#btn-submit').val(I18n.t('portal.submitting'));
      var formData = $('#new-ticket-form').find(':not(select[multiple])').serializeArray();
      $('#new-ticket-form select[multiple]').each(function(){
        formData.push({
                    'name': jQuery(this).attr('name'),
                    'value': jQuery(this).powerselect('value')
                  });
      });
      var params = getParams(this.ctx.path);
      if (params.trace_id) {
        formData.push({
          name: 'helpdesk_ticket[freddy_trace_id]',
          value: params.trace_id
        });
      }
      if (params.is_helpful) {
        formData.push({
          name: 'helpdesk_ticket[is_helpful]',
          value: params.is_helpful
        });
      }
      var conversationId = params.conversation_id;
      if (conversationId) {
        formData.push({
          name: 'helpdesk_ticket[conversation_id]',
          value: conversationId
        });
      }
      var workspace = formData.find(function(f){
        return f.name === 'helpdesk_ticket[workspace_id]'
      });
      if (!workspace || !workspace.value) {
        var workspaceValue = FEATURES.msp ? this.workspaceId : PORTAL.first_mapped_ws_id;
        if (!FEATURES.msp && workspaceId) {
          workspaceValue = parseInt(workspaceId);
        }
        formData.push({
          name: 'helpdesk_ticket[workspace_id]',
          value: workspaceValue
        });
      }
      if(this.workspaceId) {
        var workspaceField = formData.find(function(f){
          return f.name === 'helpdesk_ticket[workspace_id]'
        });
        workspaceField.value = this.workspaceId;
      }
      document.getElementById('btn-submit').setAttribute('disabled', true);
      if(this.isTicketSubmitting){
        return;
      }
      this.isTicketSubmitting = true;
      var parseError = this.parseError.bind(this);
      if (!PORTAL.logged_in && !RECAPTCHA_CONST.invisibleRecaptcha) {
        this.handleCaptchaAndSubmit(formData, parseError);
      } else {
        // Directly handle ticket submission for logged-in users
       this.handleTicketSubmission(formData, parseError);
      }      

    },

    // For handling server side validation errors
    parseError: function(error) {
      var btnSubmit = document.getElementById('btn-submit');
      btnSubmit.removeAttribute('disabled');
      this.isTicketSubmitting = false;
      btnSubmit.value = I18n.t('portal.submit');
      // Currently the backend error contributes only for requester field and custom object lookup field.
      // When validation is done for other fields in the BE, written generically but need to cross-verify the mapping here

      if(error.status === 422) {
        if(error.responseJSON && error.responseJSON.error) {
          var errResponse = error.responseJSON.error, focusElem = true, fieldMap, elem, describedby, errMsg = '';

          function _setServerErrorAriaAttributes(field, fieldId, elementToFocus) {
            describedby = elem.getAttribute('aria-describedby');
            elem.setAria('describedby', describedby ? describedby  : fieldId + '-server-error');
            elem.setAria('invalid', true);
            if(focusElem) {
              //for lookup field, focus method will not work to input field, works for parent with class name power-select-trigger
              elementToFocus.focus();
              focusElem = false;
            }
            var fieldError = errResponse[field.name];
            errMsg +='<div id="' + fieldId  + '-server-error">' + ((FEATURES.msp && fieldError.length && fieldError.some(function(errorName) { return errorName === 'support_portal_invalid_contact' })) ? I18n.t('portal.message.support_portal_invalid_contact') : I18n.t('portal.message.content_invalid', { content: field.label }))+ '</div>';
          }

          if(errResponse) {
            this.ticket_fields.each(function(field) {
              if(field.name in errResponse) {
                var custLookupField = field.field_type === 'custom_lookup';
                fieldMap = document.querySelector('#new-ticket-form [data-field-name='+ field.name +']' + (custLookupField ?  ' .power-select-trigger' : '' ));
                //Else condition will go for lookup fields and requester field
                elem = (fieldMap.tagName === 'INPUT' || fieldMap.tagName === 'TEXTAREA') ? fieldMap : fieldMap.querySelector('input');
                //fieldMap.id will have value only to lookup fields, for other fields, elem.id  will have value
                var fieldId = fieldMap.id || elem.id;
                var elemToFocus = custLookupField ? fieldMap : elem;
                _setServerErrorAriaAttributes(field, fieldId, elemToFocus);
              }
            })

            if (errMsg.length == 0 && errResponse.hasOwnProperty('business_rules')) {
              new FSToastr({
                message: errResponse['business_rules'][0], 
                type: 'error'
              }, false, true);
            } else {
              var errorMessageText = errResponse.mandatory && errResponse.mandatory[0] || errMsg
              new FSToastr({
                message: errorMessageText,
                type: 'error'
              }, false, true);
            }
          }
        } else {
          // For Captcha and other 'base' errors
          for( var err in error.responseJSON)
            new FSToastr({
              message: error.responseJSON[err][0], 
              type: 'error'
            }, false, true);
        }
      } 
      else  {
        new FSToastr({
          message: I18n.t("portal.common.something_went_wrong"), 
          type: 'error'
        }, true, true);
      }
    },

    anyUploadInProgress: function() {
      if (this.ticketAttachments && (this.ticketAttachments.currCount > 0 || this.froalaImageUploadInprogress)) {
        $('#btn-submit').attr('disabled', true).val(I18n.t('portal.uploading_attachments'));
        this.clickedSubmitButton = true;
        return true;
      }
      return false;
    },

    validateTicketForm: function () {
      if(jQuery(this.form).valid()) {
        this.submit();
      }
      else{
        $('#btn-submit').removeAttr('disabled').val(I18n.t("portal.submit"));
      }
    }
  });
});

function closeAssociateAsset(ctx, next) {
  if ( FEATURES.cmdb_enabled ) {
    // NOTE: Checking for AssetAssociate available since the page redirect happens from PAGE_DATA, 
    // AssetAssociate may not have initialized as they are loaded seperately.
    !page.current.startsWith(PAGE_URLS.ticket_new) && (typeof AssetAssociate !== 'undefined') && AssetAssociate.closeModal('#asset-associate-modal');
  }
  CURR_ROUTE_FUNC_CONTEXT && CURR_ROUTE_FUNC_CONTEXT.unbindEvents && CURR_ROUTE_FUNC_CONTEXT.unbindEvents();
  CURR_ROUTE_FUNC_CONTEXT = null;
  next();
}
