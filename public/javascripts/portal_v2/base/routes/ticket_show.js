function ticketShow(ctx) {
  setPageName(ctx, true);
  var data, eobTickets, eofTickets, isEobOrEofTicket, currInitiatePeopleInstance;
  var froala_images = [];
  var api_base_url = API_URLS.ticket.show + "/" + ctx.params.ticketId;
  var ticketAttachments;
  var ticket_reply_editor;
  var sendButtonClicked = false;
  var froalaImageUploadInprogress = false;
  var previousCcValueList = [];
  var externalEmailMap = {};
  var canCcAnyEmail = false;
  var surveyServEventHandlerInstance;
  detachEventListeners();
  CURR_ROUTE_FUNC_CONTEXT = ticketShow;
  var activeServiceRequestItemId;
  init();
  
  function init() {
    $(PAGE_MAIN).html(PARTIALS.ticket_show_loader());
    //Load Ticket Details
    performServerCall({
      url: api_base_url,
      type : "GET",
      getPageData: true
    }).then(function(response){

      data = response;
      //Redirect to login if ticket not present
      if(data.redirect) {
        window.location.href = data.location;
        return false;
      }
      else if(!data.ticket){
        page.redirect('/support/login');
        return false;
      }

      isEobOrEofTicket = data.ticket.onboarding || data.ticket.offboarding;

      if(!(data.ticket && isEobOrEofTicket)) {
        USER_INFO['sharers'] = (response.ticket && response.ticket_sharers) || [];
        data.ticket.share_people_title = I18n.t('portal.tickets.share_ticket');
      } else if(data.ticket){
        data.ticket.share_people_title = I18n.t('portal.tickets.add_people');
      }

      //check for NEO
      if(isEobOrEofTicket) {
        var isOnboarding = data.ticket.onboarding;
        var url;
        if(isOnboarding) {
          url = api_base_url + (data.ticket.parent ? '/children' : '/parent');
        } else {
          url = api_base_url + (data.ticket.is_parent ? '/children' : '/parent');
        }
        performServerCall({
          url: url,
          type : "GET"
        }).then(function(data) {
          if(isOnboarding) {
            eobTickets = data;
          } else {
            eofTickets = data;
          }
          render();
        });
      }
      else {
        render();
      }

      // adding the froala image releted events
      addFroalaListeners();
    });
  }

  // This event(imageBeforeUpload, imageUploaderror, imageInserted) checks if an image upload is in progress for froala editor.
  // If a user clicks "submit" while an upload is ongoing,
  // form submission is delayed until the upload completes.
  function imageBeforeUpload(event) {
    froalaImageUploadInprogress = true;
    // enabling send button so use can choose to click even if upload is in progress or user can wait
    $("#send-reply").attr('disabled',false);
  }

  function imageInserted(event) {
    if (event.detail.froalaPendingUploads !== 0){
      return; 
    }
    froalaImageUploadInprogress = false;
    if(sendButtonClicked){
      sendReply();
    }
  }

  // function to remove all froala event listener releted to image
  function addFroalaListeners() {
    document.addEventListener('imageBeforeUpload', imageBeforeUpload);
    document.addEventListener('imageInserted', imageInserted);
    document.addEventListener('imageUploaderror', imageInserted);
    CURR_ROUTE_FUNC_CONTEXT && (CURR_ROUTE_FUNC_CONTEXT.unbindEvents = unbindEvents)
  }

  function unbindEvents() {
    document.removeEventListener('imageBeforeUpload', imageBeforeUpload);
    document.removeEventListener('imageInserted', imageInserted);
    document.removeEventListener('imageUploaderror', imageInserted);
    if(surveyServEventHandlerInstance) {
      surveyServEventHandlerInstance.unBindEvents();
    }
  }

  function render() {
    var ccEmailList = getEmails(data.ticket.cc_emails);
    var ticketDetails = $.extend({}, data.ticket, {cc_emails: ccEmailList});
    var cmdbAssetLabelKey = 'portal.tickets.' + (FEATURES.itam_powered_from_device42 ? 'cmdb' : 'assets');
    var ticketShowObj = {
      breadcrumbs: {
        list: [{
          url: PAGE_URLS.ticket_show,
          content: I18n.t('portal.tickets.label')
        },
        {
          url: ctx.pathname,
          content: '#'+data.ticket.human_display_id,
          lastLink: true
        }]
      },
      ticket: ticketDetails,
      cmdb_enabled: FEATURES.cmdb_enabled,
      cmdb_asset_label_key: cmdbAssetLabelKey,
      survey: {
        config : data.survey,
        response: data.survey_rating,
        meta: data.survey_meta,
        matching_survey: data.matching_survey,
        showWidget: (data.survey && !ticketDetails.archived) || data.survey_rating,
        restrictUpdate: ticketDetails.archived
      }
    };

    if (data.ss_survey) {
      ticketShowObj.survey.showSSWidget = !ticketDetails.archived && !ticketDetails.offboarding && !ticketDetails.onboarding;
      ticketShowObj.survey.showWidget = ticketShowObj.survey.showSSWidget;
      ticketShowObj.survey.ss_survey = {
        button_placeholder_content: data.ss_survey.button_placeholder_content,
        portal_content: data.ss_survey.portal_content,
        survey_collector_id: data.ss_survey.survey_collector_id,
        survey_id: data.ss_survey.survey_id,
        cdn_domain: data.ss_survey.cdn_domain,
        survey_iframe_orgin_url: data.ss_survey.survey_iframe_orgin_url,
        transaction_id: data.ss_survey.transaction_id,
        ss_old_survey_result: data.ss_survey.ss_old_survey_result
      };
    }

    if(data.ticket.onboarding) {
      ticketShowObj['eobTickets'] = eobTickets;
      ticketShowObj['isParent'] = data.ticket.parent;
    }

    if(data.ticket.offboarding && Object.keys(data.ticket.offboarding).length > 0) {
      // We remove the common fields from the software data and add it to the offboarding info to display it in separate section
      var offboardingInfo = data.ticket.offboarding;
      offboardingInfo['software_common_data'] = offboardingInfo.software_data.common_fields;
      delete offboardingInfo.software_data.common_fields;

      ticketShowObj['eofTickets'] = eofTickets;
      ticketShowObj['isParent'] = data.ticket.is_parent;
    }

    if(data.ticket.requested_catalog_items && !data.ticket.onboarding && !data.ticket.offboarding) {
      data.ticket.approver_details = processApprovalDetails(data.ticket.approver_details);
      ticketShowObj['APPROVALS_STATUSES'] = APPROVALS_STATUSES;
      ticketShowObj['APPROVAL_TYPES'] = APPROVAL_TYPES;
      ticketShowObj["editReqItems"] = true;
      if(data.ticket.requested_catalog_items.length > 1 && !isCreateChildSr(data.ticket.requested_catalog_items)) {
        ticketShowObj['isCreateChildSr'] = false;
        ticketShowObj['firstRequestedItemName'] = data.ticket.requested_catalog_items[0]['name'];
      }
      if(data.ticket.requested_catalog_items.length) {
        ticketShowObj.ticket.subject = unescapeHtml(ticketShowObj.ticket.subject);
        unescapeSpecificValues(data.ticket.requested_catalog_items, ['name', 'short_description']);
      }
    }

    // Remove catalog tem field names when Business Rules Hide action is applied
    if(portalUtils.isRequestType(data.ticket.ticket_type) && data.ticket.business_rules && data.ticket.business_rules.hidden_req_item_fields){
      var hidden_item_fields = data.ticket.business_rules.hidden_req_item_fields;
      for(var i = 0; i < data.ticket.requested_catalog_items.length; i++){
        var req_item = data.ticket.requested_catalog_items[i],
            br_hidden_fields = hidden_item_fields[req_item.id];
        
        if(br_hidden_fields && br_hidden_fields.length){
          for(var k = 0; k < req_item.fields.length; ){
            var req_item_field = req_item.fields[k];
            
            if(br_hidden_fields.includes(req_item_field.name)){
              req_item.fields.splice(k, 1);
            }else{
              k++;
            }
          }
        }
      }
    }

    if(FEATURES.itam_powered_from_device42 && ticketDetails.d42_inventory_list.length > 0) {
      renderSupportTicketShowTemplateWithD42(ticketDetails, ticketShowObj);
    } else {
      //Render ticket show template
      renderSupportTicketShowTemplate(ticketShowObj);
    }

  }

  function renderSupportTicketShowTemplateWithD42(ticketDetails, ticketShowObj) {
    var entityMap = {
      1: {
        key: 'assets',
        values: []
      },
      2: {
        key: 'businessapps',
        values: []
      },
      3: {
        key: 'devices',
        values: []
      },
      4: {
        key: 'resources',
        values: []
      }
    };

    ticketDetails.d42_inventory_list.forEach(item => entityMap[item.item_type].values.push(item.id));

    var url = '/api/channel/itam/config-items?';
    Object.values(entityMap).forEach((entityVal) => {
      if(entityVal.values.length) {
        url += '&' + entityVal.key + '=' + entityVal.values.join(',');
      }
    });

    ticketShowObj.ticket.associated_assets = [];

    performServerCall({
      type: "GET",
      url: url,
    }).then((response) => {
      Object.entries(response).map(([key, records]) => {
        if(key !== 'errors') {
          records.forEach(record => {
            ticketShowObj.ticket.associated_assets.push({
              name: record.name
            })
          });
        }
      });
    }).catch((err) => {
      new FSToastr({
        message: I18n.t("portal.common.something_went_wrong"),
        type: 'error'
      }, true);
    }).finally(() => {
      //Render ticket show template
      renderSupportTicketShowTemplate(ticketShowObj);
    });
  }

  function renderSupportTicketShowTemplate(ticketShowObj) {
    $('main').html(PAGES_TEMPLATES.ticket_show(ticketShowObj));
    postRenderActions();
  }

  function isCreateChildSr(requestedSrItems) {
    var flag = false;
    var firstRequestSrId = requestedSrItems[0]['service_request_id'];
    requestedSrItems.forEach(function(srItem, index) {
      if(index > 0 && srItem['service_request_id'] !== firstRequestSrId) {
        flag = true;
      } 
    });
    return flag;
  }

  function hideAttachmentsViaBR() {
    // Hide attachments when there are item level business rules to hide it.
    if(portalUtils.isRequestType(data.ticket.ticket_type) && data.ticket.business_rules){
      var hidden_item_fields = data.ticket.business_rules.hidden_req_item_fields || [];
      var non_editable_item_fields = data.ticket.business_rules.non_editable_item_fields || []
      for(var i = 0; i < data.ticket.requested_catalog_items.length; i++){
        var req_item = data.ticket.requested_catalog_items[i],
        br_hidden_fields = hidden_item_fields[req_item.id];

        if(br_hidden_fields && br_hidden_fields.length && br_hidden_fields.includes('attachment_ids')){
          $('#requested-item-attachment-' + req_item.id).hide();
        }
        if(non_editable_item_fields[req_item.id] && non_editable_item_fields[req_item.id].length) {
          $('#requested-item-attachment-' + req_item.id).toggleClass('non-editable', non_editable_item_fields[req_item.id].includes('attachment_ids'))
        }
      }
    }
  }

  function postRenderActions(){
    //Set Page Title
    document.title = '[#' + ctx.params.ticketId + '] ' + data.ticket.subject + ' : ' + PORTAL.name;

    //Define Auto-refresh counter
      executeTimeAgo();

    //Initialize Attachments Plugin - attachment addition not possible for archived ticket
    if(data.ticket.archived) {
      markAsArchived();
    } else {
      ticketAttachments = new FSAttachments('ticket-attachments');
    }
  
    hideAttachmentsViaBR();

    //Initialize Froala Editor
      var custom_options = {events: {
        'contentChanged': function () {
          $("#send-reply").attr("disabled", checkSendStatus())
        },
        'image.uploaded': function(response) {
          froala_images.push(JSON.parse(response).fileid);
        }
      }};
      ticket_reply_editor = new FroalaEditor('#editor',  $.extend({}, FROALA_OPTIONS, { 
        events: $.extend({}, FROALA_OPTIONS.events, custom_options.events),
        placeholderText: I18n.t('portal.froala.reply')
      }));

    //Initialize Sticky Header
      new Sticky(".ticket-show-header");

    //Initialize nav menu for ticket operations only for mobile
      new AppMenuActions('#ticket-ops-mobile');

    //NEO Initializations
    if(isEobOrEofTicket) {
      var portalTabs = new PortalTabs();
      portalTabs.init();
    }
    
    //Readmore for SR
      jQuery(".requested-item-desc > .long").readmore({
        collapsedHeight: 0,
        moreLink : '<a href="#" aria-hidden="true">'+I18n.t("portal.read_more")+'</a>',
        lessLink : '<a href="#" aria-hidden="true">'+I18n.t("portal.read_less")+'</a>'
      });

    applyReadMoreToRichText(jQuery(".requested-item.active"));
      
    //Notes Pagination
      notesPagination();

    //Attach Ticket Detail Events
      attachEvents();

    //Set Focus
      var activeEle = window.activeEle || ".ticket-subject";
      $(activeEle)[0].focus();
      window.activeEle = null;
      new ticketUpdate(ctx, data);

    //Show service request approval details and edit
      if(data.ticket.requested_catalog_items && data.ticket.requested_catalog_items.length && !data.ticket.onboarding && !data.ticket.offboarding) {
        activeServiceRequestItemId = data.ticket.requested_catalog_items[0]["service_request_id"];
        initReadMoreApprovalRemark();
        jQuery(".more-approver-details").addClass('hide');
        new serviceRequestUpdate(ctx, data);
      }
    
    //Hide addcc button for requesters with no dept access
      handleAddCcButtonVisibility();

  }

  function applyReadMoreToRichText($container) {
    $container.find(".field.custom_rich_text .item-field-value").each(function() {
      portalUtils.initReadMore(this, { collapsedHeight: 150 });
    });
  }

  /* 
    This function performs the below two actions
    1) Add archived tag in the ticket title
    2) Add a class to restrict ticket actions through css for portal customised accounts
    3) Display existing survey results but don't allow new survey
  */
  function markAsArchived() {
    let archivalBadge = '<span class="archived-badge" role="note">' + I18n.t("portal.tickets.archived") + '</span>'

    jQuery('.ticket-show-container').addClass('ticket-archived');
    jQuery('#survey-details').toggleClass('hide', !data.survey_rating);
    jQuery('.ticket-subject').append(archivalBadge);
  }

  function initReadMoreApprovalRemark() {
    //Readmore for approval section
    jQuery(".remark > .long").readmore({
      collapsedHeight: 0,
      moreLink : '<a href="#" aria-hidden="true" class="read-more">'+I18n.t("portal.read_more")+'</a>',
      lessLink : '<a href="#" aria-hidden="true" class="read-more">'+I18n.t("portal.read_less")+'</a>',
      beforeToggle: function(trigger, element, expanded) {
        element.parent().find('.dot').toggleClass('hide');
        element.toggleClass('hide');
      }
    });
  }

  function showSRItemApprovalDetails(approvaDetails) {
    $('#sr-item-approval-details').html(PARTIALS.requested_item_approval_details({item: approvaDetails, APPROVALS_STATUSES: APPROVALS_STATUSES, APPROVAL_TYPES: APPROVAL_TYPES}));
    initReadMoreApprovalRemark();
    $('.more-approver-details').addClass('hide');
  }

  //Check for the deletion option given for each attachments.
  function checkAttachmentDelete(notes) {
    if(notes.length) {
      return notes.map(function(note) {
        note['attachments'] = note['attachments'].concat(note['cloud_files']);
        note['attachmentDelete'] = USER_INFO.user_id == note.user.id;
        return note;
      });
    }
    else {
      if(Object.keys(notes).length) {
        notes['attachments'] = notes['attachments'].concat(notes['cloud_files']);
        notes['attachmentDelete'] = USER_INFO.user_id == notes.user.id;
        return notes;
      }
    }
  }

  //Disable send button if froala editor is empy and no attachments are added.
  function checkSendStatus() {
    return ticket_reply_editor.html.get().length < 1 && Object.keys(ticketAttachments.getAttachFiles()).length === 0;
  }

  function toggleCC(ccContainer, optContainer, state){
    ccContainer.toggleClass("expanded");
    optContainer.toggleClass("open", state);
  } 

  function sendReply() {
    sendButtonClicked = false;
    $("#send-reply").attr('disabled', true).text(I18n.t('portal.tickets.sending'));
    var attributes = {
      helpdesk_note: { 
        note_body_attributes : { body_html: ticket_reply_editor.html.get() }
      }
    };
    $.extend(attributes, ticketAttachments.getAttachFiles(), {"redactor_image_field": froala_images});
    var ticketReply = performServerCall({
      url: api_base_url + "/notes",
      type: "POST",
      data: attributes
    });

    ticketReply.then(function(response){
      window.activeEle = "#send-reply";
      ticketShow(ctx);
      new FSToastr({
        message: I18n.t("portal.tickets.reply_sent"),
        type: "success"
      }, true)});

      ticketReply.catch(function (data) {
        $("#send-reply").attr('disabled', checkSendStatus()).text(I18n.t('portal.send'));
        new FSToastr({
          message: I18n.t("portal.common.something_went_wrong"), 
          type: 'error'
        }, true, true);
      })
  }

  function onSurveyServInit() {
    // survey widget
    if (data.ss_survey) {
      $('#survey-serv-details').populateSurveyServWidget(data.ss_survey, data.ss_survey.transaction_id, USER_INFO.user_id.toString());
      
      $(window).off('survey_widget:survey-submit-success').on('survey_widget:survey-submit-success', function (resp) {
        if (window.SurveyWidget && window.SurveyWidget.isInitialised) {
          window.SurveyWidget.unmount();
        }

        if (resp.detail && resp.detail.survey_id && resp.detail.id) {
          var payload = {
            survey_id: resp.detail.survey_id,
          }

          performServerCall({
            type: "POST",
            url: API_URLS.surveys.response
              .replace('[ticket_id]', ctx.params.ticketId)
              .replace('[result_id]', resp.detail.id),
            data: payload
          }).then(function () {
            ticketShow(ctx);
          }).catch(function () {
            new FSToastr({
              message: I18n.t('portal.common.something_went_wrong'),
              type: 'error'
            }, true);
          })
        } else { //TODO: Remove the else block once SS deploys the response changes to production
          ticketShow(ctx);
        }
        
      });
    }

    // survey view feedback case
    if(data.ss_survey && data.ss_survey.survey_result_id) {
      surveyServEventHandlerInstance = new SurveyServEventHandler({
        data: {
          ticketId: ctx.params.ticketId,
          surveyResultId: data.ss_survey.survey_result_id,
          surveyOrgin: data.ss_survey.survey_iframe_orgin_url
        }
      });
  
      $('#survey-serv-details').on("click", "#survey-serv-enhanced-feedback", function () {
        var options = {
          data: {
            ss_iframe_url: `${data.ss_survey.survey_iframe_orgin_url}/survey/admin?type=response`
          },
          template: PARTIALS.survey_serv_feedback,
          customClassName: 'survey-serv-view-feedback'
        };

        new SideModalActions(options);
      });
    }
  }

  function attachEvents(){
    //Close Ticket Event
    $("#close_ticket, #close_ticket_mobile").on("click", function(){
      var url = api_base_url + "/close";
      $("#close_ticket, #close_ticket_mobile").attr("disabled", true);
      performServerCall({type:"POST", url:url}).then(function(response){
        new FSToastr({
          message: I18n.t("portal.tickets.close_ticket"), 
          type: "success"
        }, true);
        ticketShow(ctx);
      });
    });

    // Listening to attachment loading event to enable send button
    $('#ticket-attachments').on('AttachmentLoad', function() {
      $("#send-reply").attr("disabled",false);
    });

    // If any attachment succeeds, enable the "send" button.
    // If all uploads succeed and "submit" was clicked, trigger "send-reply."
    $('#ticket-attachments').on('AttachmentDone', function() {
      if(sendButtonClicked && Object.keys(ticketAttachments.failedMap).length === 0 ) {
        sendReply();
        return; 
      }
      $("#send-reply").attr('disabled', checkSendStatus()).text(I18n.t('portal.send'));
    });

    //Go to Reply Ticket Event
    $("#reply_ticket, #reply_ticket_mobile").on("click", function(){
      window.scrollTo({
        top: ($("section.ticket-detail-card").offset().top + document.querySelector(".ticket-show-operations").offsetHeight),
        behavior: 'smooth'
      });
      setTimeout(function(){$("#editor .fr-element").focus()},500);
    });

    //Send Reply
    $("#send-reply").on("click", function(){
      if(ticketAttachments && (ticketAttachments.currCount > 0 || froalaImageUploadInprogress)){
        sendButtonClicked = true; // setting it true so we can call it back when atachment and image upload done
        $("#send-reply").attr('disabled', true).text(I18n.t('portal.uploading_attachments'));
      }
      else {
        sendReply();
      }
    });

    //CC Emails Event
    $('.ticket-show-container').on('click', '.cc_emails', showOptions);
    $('.ticket-show-container').on('click', '.sharer-emails', showOptions);

    function showOptions(moreClickEvent) {
      if($(moreClickEvent.target).closest('.cc_options').length==0){
        var expanded = $(this).hasClass("expanded");
        toggleCC($(this), $(this).find(".cc_options"), !expanded);
        if(!expanded) $(this).find(".cc_options").focus();
      }
    }

    //Hide CC Emails menu on click event
    $(".ticket-show-container").on("click", function(e){
      var $openModals = $(".cc_options.open");
      if($openModals.length>0 && ($(e.target).closest(".cc_emails").length==0 && $(e.target).closest('.sharer-emails').length==0)){
        toggleCC($openModals.closest(".cc_emails"), $openModals, false);
      }
    });
    //Hide CC Emails menu on keyboard event
    $(".ticket-show-container").on("keyup", function(e){
      var $openModals = $(".cc_options.open");
      if($openModals.length>0 &&  e.which == 27){
        toggleCC($openModals.closest(".cc_emails"), $openModals, false);
      }
    });

    //Mobile aside events
    $(".ticket-aside-close, #view_ticket_details").on("click", function() {
      $(".ticket-show-right-pane").toggleClass('show');
      $(".ticket-show-left-pane").toggleClass('hide');
    });

    //Add People Event
    $('#add_people, #add_people_mobile').on('click', function(){
      currInitiatePeopleInstance = new InitiateAddPeople({data, canCcAnyEmail, getEmails, attachAddPeopleSelectEvents, initiateTooltip})
    });

    // new share-modal, only manage sharer of the ticket, does not have cc controls
    $('#ticket-share-modal-trigger, #ticket-share-modal-trigger-mobile').on('click', function() {
      new shareTicketModal({ ticket: data.ticket });
    });

    // new add_cc pops, to manage ticket's cc emails
    $('#add_cc_popup_trigger').on('click', function() {
      new addCCPopover({ targetId: 'add-cc-popover-target', triggerId: 'add_cc_popup_trigger', ticket: data.ticket, ticket_fields: data.ticket_fields })
    });

    //Requested Item Accordion
    $("#requested-items").on("click", ".req-item-button", function(){
      if($(this).closest(".requested-item").hasClass("active")){
        return false;
      }
      var $activeEle = $(".requested-item.active").removeClass("active");
      $activeEle.find(".req-item-button").removeAttr("aria-disabled").attr("aria-expanded", false);
      $activeEle.find(".accordion-icon").removeClass("ficon-chevron-down").addClass("ficon-chevron-right");
      var $this = $(this).attr("aria-disabled", true).attr("aria-expanded", true);
      $this.closest(".requested-item").addClass("active");
      $this.find(".accordion-icon").removeClass("ficon-chevron-right").addClass("ficon-chevron-down");
      $(".requested-item-desc > .long").readmore({
        collapsedHeight: 0,
        moreLink : '<a href="#">'+I18n.t("portal.read_more")+'</a>',
        lessLink : '<a href="#">'+I18n.t("portal.read_less")+'</a>'
      });
      $("[data-readmore-toggle]").attr("aria-hidden", true);
      applyReadMoreToRichText($this.closest(".requested-item"));
    });
    
    //CSAT Events
    $("#survey-details").on("click", ".survey_option", function(){
      $(".survey_option").removeClass("selected").attr("aria-pressed", false);
      $(this).addClass("selected").attr("aria-pressed", true);
      $("#submit-survey").attr("disabled", false).attr("aria-disabled", false);
      var finalQn = $(this).data("question");
      var isQuestionnaireDiv = ($(this).closest('div').attr('id') !== "result-div");
      var needSideModel = (finalQn || (data.survey.questionnaire && data.survey.questionnaire.length > 0) || !isQuestionnaireDiv);
      // Temp Flag for CSAT - To Be Removed by Oct 31st 2020 max.
      if(needSideModel) {
        if (isQuestionnaireDiv) {
          showQuestionnaire($(this).data("id"), finalQn);
        } else {
          if(data.survey_meta && data.survey_meta.csat_v4) {
            $("#survey-result .csat-response-wrapper").questionnaireResponse(data.survey, true, data.survey_rating.response_data);
          } else {
            showSurveyResult();
            $(".survey_questionnaire").addClass("survey_submittable");
          }
        }
        $("#survey_questionnaire_input").val("");
      }
      else{
        if(finalQn){
          $(".suvey_question_label").html(finalQn);
          $(".survey_questionnaire").removeClass("survey_submittable");
        }else{
          $(".survey_questionnaire").addClass("survey_submittable");
        }
        $("#survey_questionnaire_input").val("");
        $(".survey-submit-container").removeClass("survey_submittable");
      }
    });

    $("#survey-details").on("click", "#submit-survey", function(){
      $(this).attr("disabled", true).attr("aria-disabled", true);
      var payload = {
        ticket_id: ctx.params.ticketId,
        rating: $(".survey_option.selected").data("id"),
        feedback: $("#survey_questionnaire_input").val()
      }
      performServerCall({
        type: "PUT",
        url: api_base_url + "/rating",
        data: payload
      }).then(function(response){
        ticketShow(ctx);
      })
    });
    $("#survey-details").on("click","#re_request_survey", function(){
        var surveyData = {config: data.survey, matching_survey: data.matching_survey};
        if(data.survey_meta && data.survey_meta.csat_v4)
          surveyData.meta = data.survey_meta;
        var template = PARTIALS.customer_survey({survey: surveyData});
        $("#survey-details").html(template);
        $(".survey_option:first").focus();
        if(data.matching_survey) {
          var match = data.matching_survey;
          if(match.csat_link_question != null || match.widget_type == "empty") {
            $('.survey-question-widget').populateQuestionWidget(data.matching_survey);
          }
        }
    });

    /*----------  CSAT Survey Serv events  ----------*/
     onSurveyServInit();

    // toggles the toggle-translation-btn to show the Original message and Translated message sent from Agents
    $('.ticket-show-body').on("click", ".detail-card-info .requester-info .toggle-translation-btn", function () {
      var toggleButton = $(this);
      var parent = toggleButton.closest('.requester-info');
      var descriptionElems = parent.siblings('div.description');
      var descriptionTranslateElems = parent.siblings('div.description-translated')
      var isTranslated = toggleButton.attr('aria-pressed') === 'true';

      descriptionElems.toggleClass('hide');
      descriptionTranslateElems.toggleClass('hide');
      if (isTranslated) {
        toggleButton.attr('aria-pressed', 'false').text(I18n.t('portal.tickets.translate_body'));
      } else {
        toggleButton.attr('aria-pressed', 'true').text(I18n.t('portal.tickets.show_original'));
      }
    });

    /*----------  csat v4 events  ----------*/
    if(data.survey_meta && data.survey_meta.csat_v4) {
      $LAB.script(CSAT_RESPONSE_CDN).wait($.proxy(function(){
        if(data.matching_survey) {
          var match = data.matching_survey;
          if(match.csat_link_question != null || match.widget_type == "empty") {
            $('.survey-question-widget').populateQuestionWidget(data.matching_survey);
          }
        }
        // open modal & init questionnaireResponse 
        var survey_v4_modal, csat_response_form;
        $("#survey-details").on("click", ".survey-btn", function() {
            var survey = data.matching_survey;
            survey_v4_modal =  FSModal({
              title: survey.name,
              template: "survey_enhanced",
              modal_class: "survey-enhanced-modal",
              hide_submit_button: true,
              hide_cancel_button: true
            });
            csat_response_form = $(".survey-enhanced-modal .csat-response-wrapper");
            // todo: has to get rules from matching_survey
            survey['rules'] = data.rules;
            var clickedElement = jQuery(this);
            var question_id = clickedElement.data("question_id");
            var choice_id = clickedElement.data("choice_id");
            var response = csat_response_form.questionnaireResponse(survey);
            if(question_id !== undefined && choice_id !== undefined) {
              response.prePopulateSelection(question_id.toString(), choice_id.toString());
            }

            // questionnaireResponse submit
            csat_response_form.on("click", "#submit-survey-btn", function(event){
              event.preventDefault();
              $(this).attr("disabled", true).attr("aria-disabled", true);

              var payload = jQuery(".survey-enhanced-modal #survey-question-form").serializeArray();
              payload.push({name: "ticket_id", value: ctx.params.ticketId});

              performServerCall({
                type: "PUT",
                url: api_base_url + "/rating",
                data: payload
              }).then(function(response){
                survey_v4_modal.hide();
                ticketShow(ctx);
              });
            });

            // hide modal on outer-click
            $(".survey-enhanced-modal").off("click.surveyEnhancedModal").on("click.surveyEnhancedModal", function(event) {
              var element = jQuery(event.target);
              if (!(element.hasClass("csat-response-wrapper") || element.closest(".csat-response-wrapper").length)) {
                survey_v4_modal.hide();
              }
            });
        });

        // view survey feedback
        $("#survey-details").on("click", "#survey-enhanced-feedback", function() {
          var options = {
            data: data.survey_rating,
            template: PARTIALS.survey_result,
            afterClose: function() {
              $("#survey-result .csat-response-wrapper").html('');
            }
          };
          options.data['survey_enhanced'] = data.survey_meta.csat_v4;
          new SideModalActions(options);
          $("#survey-result .csat-response-wrapper").questionnaireResponse(data.survey, true, data.survey_rating.response_data);
        });
      }));
    }

      // APPROVERS section event
      $('#sr-item-approval-details').on("click", '.show-all-approver-link', function(event) {
          event.preventDefault();
          $(this).find('span').text(
            jQuery(".more-approver-details").hasClass('hide')
              ? I18n.t("portal.common.show_less")
              : I18n.t("portal.common.show_all")
          )
          $(this).find('i').toggleClass('chevron-up');
          jQuery(".more-approver-details").toggleClass('hide');
      })

      //update service request approval details
      $('#requested-items').on("click", '.requested-item-header', function(event) {
        var $this = $(this), srId = $this.data('service-request-id');
        $('#requested-items').find('.edit-sr-item-btn').addClass('hide');
        if(activeServiceRequestItemId != srId) {
          activeServiceRequestItemId = srId;
          performServerCall({
            type: "GET",
            url: '/support/v2/tickets/'+ctx.params.ticketId+'/get_approver_details/'+srId,
          }).then(function(approvaDetails) {
            approvaDetails = processApprovalDetails(approvaDetails);
            showSRItemApprovalDetails(approvaDetails);
            var approvalStatus = APPROVALS_STATUSES[approvaDetails.status_id];
            if(approvalStatus) {
              var nodeSection = $this.find('.edit-sr-item-btn');
              /**
               * The visibility of edit_sr_button can be determined by business rules or approval status (rejected).
               * If business rules are applied, it should take precendence regardless of Approval status. So to ensure
               * the business rules weren't applied to the items, we are checking 'has-business-rules'.
               */
              if((approvalStatus === 'rejected') && !nodeSection.hasClass('has-business-rules')) {
                var nodeHeader = $('#requested-items').find('.requested-item-header[data-service-request-id="' + srId + '"]');
                nodeHeader.find('.edit-sr-item-btn').addClass('editable-sr-items');
                nodeSection.removeClass('hide');
              }
            }
            }).catch(function() {
              showSRItemApprovalDetails({});
            }).finally(function() {
              var nodeSection = $('#requested-items').find('.requested-item.active .edit-sr-item-btn');
              // If no approvals are triggered, edit service button should be visible based on 'editable-sr-items'
              if(nodeSection.hasClass('editable-sr-items')) {
                nodeSection.removeClass('hide')
              }
              triggerFSEvent({
                event: FSEVENTS.PAGEUPDATE,
                element: $('#sr-item-approval-details'),
                detail: {
                  ctx: ctx,
                  page: PAGE_NAME[ctx.routePath]
                }
              });
            });
        } else {
            /**
             * Items that belong to the same SR Ids are handled in this section, such that if any of the items with same srId has edit button enabled,
             * it should be applied to other items having same srId.
             *  */ 
            var nodeSection = $('#requested-items').find('.requested-item.active .edit-sr-item-btn');
            if(nodeSection.hasClass('editable-sr-items')) {
              nodeSection.removeClass('hide');
            }
          }
      })
  }

  function showSurveyResult(){
    if(!data.survey_rating.question_data && !data.survey_rating.feedback){
      return;
    }
    var options = {
      initialFocus: 'survey-result-title',
      data: data.survey_rating,
      template: PARTIALS.survey_result // template name goes here
    };
    new SideModalActions(options);
  }

  function showQuestionnaire(selectedId, finalQn){
    data.survey.selectedId = selectedId;
    data.survey.finalQn = finalQn;
    var options = {
      initialFocus: 'survey-questionnaire-title',
      data: data.survey,
      template: PARTIALS.survey_questions // template name goes here
    };
    new SideModalActions(options);
    $(".survey_option_sidemodel[data-id='" + selectedId + "'").addClass('selected').attr("aria-pressed", true);

    $("#survey-questionnaire").on("click", "#submit-survey-btn", function(){
      $(this).attr("disabled", true).attr("aria-disabled", true);
      var payload = {
        ticket_id: ctx.params.ticketId,
        rating: $(".survey_option_sidemodel.selected").data("id"),
        feedback: $("#survey_feedback_textarea").val(),
        questionnaire_data: qnFormData
      }

      var qnFormData = {};
      jQuery('#survey-question-form').serializeArray().each(function(obj){
        qnFormData[obj.name] = obj.value;
      });
      payload["questionnaire_data"] = qnFormData;
      performServerCall({
        type: "PUT",
        url: api_base_url + "/rating",
        data: payload
      }).then(function(response){
        if(SideModal){
          SideModal.close();
        }
        ticketShow(ctx);
      })
    });

    $('#survey-question-form input[type="radio"]').keypress(function (e) {
      var code = e.keyCode || e.which;
      if (code == 13) {
        e.preventDefault();
        return false;
      }
    });

    //CSAT Events
    $("#survey-details-sidemodel").on("click", ".survey_option", function(){
      $(".survey_option_sidemodel, .survey_option").removeClass("selected").attr("aria-pressed", false);
      $(this).addClass("selected").attr("aria-pressed", true);
      $("#submit-survey").attr("disabled", false).attr("aria-disabled", false);

      var feedback_qstn = $(this).attr('data-question');
      if(feedback_qstn){
        $('.survey-final-qn').show().find('label').text(feedback_qstn);
      }
      else
        $('.survey-final-qn').hide();
    });
  }

  function getEmails(emailDataList) {
    if (!emailDataList) return [];

    return emailDataList.map(function(emailData) {
      return emailData.email;
    });
  }

  function onCcSelectInit() {
    if (!data.ticket.cc_emails) return;

    data.ticket.cc_emails.forEach(function(user, index) {
      previousCcValueList.push(user.email);
      externalEmailMap[user.email] = user.external === true;
    });

    CcFieldUtils.highlightExternalEmails(this, externalEmailMap, true, '#add-people-selected-values');
  }
  
  //Notes Pagination
  function notesPagination(){
    if(data.ticket.notes_count > data.ticket.notes.length){
      var count = data.ticket.notes_count-data.ticket.notes.length;
      $(".load-more .more-notes").text(I18n.t("portal.tickets.more_notes", {count: count}))
      $(".load-more").attr("aria-label",I18n.t("portal.aria.more_notes", {count: count})).on("click", function(){
        var url = api_base_url + "/notes?offset="+$(".note-detail-card").length+"&limit=10";
        var template = "";
        $(".load-more .notes-loading-icon").show();
        $(".load-more .more-notes").hide();
        performServerCall({type:"GET", url:url}).then(function(response){
          response.forEach(function(item){
            template += PARTIALS.conversation_card({note:checkAttachmentDelete(item), readOnly:data.ticket.archived, reqId:data.ticket.requester_id, agntId:data.ticket.responder_id});
          });
          $(".note-detail-card").first().before(template);
          var remaining_notes = data.ticket.notes_count-$(".note-detail-card").length;
          if(remaining_notes > 0){
            $(".load-more .more-notes").text(I18n.t("portal.tickets.more_notes", {count: remaining_notes})).show();
            $(".load-more").attr("aria-label",I18n.t("portal.aria.more_notes", {count: remaining_notes}));
            $(".load-more .notes-loading-icon").hide();
          }else{
            $(".note-detail-card").prev(".show-more").remove();
          }
          
        });
      })
    }
  }

  function attachAddPeopleSelectEvents() {
    var addPeopleDropdown = $('#add-people-dropdown');
    addPeopleDropdown.on('SelectRemoteDataRendered', CcFieldUtils.focusFirstOption.bind(null, addPeopleDropdown.get(0)));
    
    if (canCcAnyEmail) {
      addPeopleDropdown.on('SelectInitiated', onCcSelectInit);
      addPeopleDropdown.on('update', onCcUpdate);  
    }
  } 

  function onCcUpdate(ev) {
    var ccField = this;
    CcFieldUtils.updateHighLightExternalEmails(ccField, previousCcValueList, externalEmailMap, false, '#add-people-selected-values', true);

    previousCcValueList = [].concat($(ccField).powerselect('valueList'));
  }

  function initiateTooltip() {
    var tooltipProps = {
      targetParent: document.getElementById('add-people-selected-values'),
      targetSelector: '.external-email',
      tooltipText: I18n.t('portal.tickets.external_email_note')
    };

    FsTooltip(tooltipProps);
  }

  function handleAddCcButtonVisibility() {
    var requesterFieldConfig = data.ticket_fields.find(function(field) {
      return field.field_type === 'default_requester'
    });
    //If the requester is not part of any dept, and the cc option is restricted to department users, hide the add cc button
    var addCCDisabled = requesterFieldConfig.field_options.portalcc && (requesterFieldConfig.field_options.portalcc_to === 'company' && requester_has_no_department);
    addCCDisabled && $('#add_cc_popup_trigger:not(.show-more)').hide();
  }
}

function handleSurveyWidgetUnmount() {
  if (window.SurveyWidget && window.SurveyWidget.isInitialised) {
    window.SurveyWidget.unmount();
  }
}

function detachEventListeners(ctx, next) {
  CURR_ROUTE_FUNC_CONTEXT && CURR_ROUTE_FUNC_CONTEXT.unbindEvents && CURR_ROUTE_FUNC_CONTEXT.unbindEvents();
  CURR_ROUTE_FUNC_CONTEXT = null;
  handleSurveyWidgetUnmount();
  window.editServiceRequestBRFormValidator = null;
  next && next();
}
