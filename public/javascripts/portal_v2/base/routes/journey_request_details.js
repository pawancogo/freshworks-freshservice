var journeyRequestDetails = function(ctx) {
  var api_base_url = API_URLS.journey_requests.list;
  var params = getParams(ctx.path);
  var journeyRequestData = {};
  var journeyRequestMeta = {};

  var activeTab = 'activities';

  var TO_BE_INITIATED = "0";
  var IN_PROGRESS = "1";
  var COMPLETED = "2";
  var SKIP_IN_PROGRESS = "3";
  var SKIPPED = "4";
  var CANCELLATION_IN_PROGRESS = "5";
  var CANCELLED = "6";
  var FAILED = "7";

  var JOURNEY_ACTIVITIES_LIST_QUERY = {
    pending: [
      {
        value: [TO_BE_INITIATED, IN_PROGRESS],
        condition: "status",
        operator: "is_in",
        type: "default"
      }
    ],
    past: [
      {
        value: [
          COMPLETED,
          FAILED
        ],
        condition: "status",
        operator: "is_in",
        type: "default"
      }
    ]
  };

  var JOURNEY_ACTIVITIES_FILTER = [
    {
      id: 'pending'
    }, {
      id: 'past'
    }
  ];

  // Cache for journey configuration
  var cachedInitiatorFormConfig = null;
  var journeyForm = null;

  this.init = function() {
    setPageName(ctx);
    document.getElementsByTagName('html')[0].scrollTop = 0;
    this.setFilterState();
    this.render();
  };

  this.render = function() {
    $(PAGE_MAIN).html(PARTIALS.journey_details_loader());
    var apiConfig = {
      url: api_base_url + '/' + ctx.params.id,
      method: 'GET',
      getPageData: true
    };
    performServerCall(apiConfig)
      .then(this.postRender.bind(this))
      .catch(function(error) {
        if (error.responseJSON && error.responseJSON.errors && error.responseJSON.errors.length) {
          new FSToastr(error.responseJSON.errors.map(function (error) {
            return {
              type: 'error',
              message: error.message
            }
          }), true);
          page.redirect(PAGE_URLS.home);
        } else {
          page.redirect(PAGE_URLS.home);
        }
      });
  };

  this.postRender = function(response) {
    journeyRequestData = response.journey_request;
    journeyRequestMeta = response.meta;

    var pageConfig = {
      breadcrumbs: {
        list: [{
          url: PAGE_URLS.home,
          content: I18n.t('portal.home')
        }, {
          url: PAGE_URLS.journey_requests,
          content: I18n.t('portal.common.journey_requests')
        }, {
          url: ctx.pathname,
          content: journeyRequestData.title,
          lastLink: true
        }]
      },
      journeyRequest: {
        title: journeyRequestData.title,
        createdAt: journeyRequestData.created_at,
        id: journeyRequestData.id
      }
    };
    $(PAGE_MAIN).html(PAGES_TEMPLATES.journey_details(pageConfig));
    this.renderActivities();
    this.afterRender();
    this.initJourneyDetailsCancelActions();
  };

  this.afterRender = function() {
    var assignActivitiesTab = $("#journey-details-assign-activities");
    var journeyDetailsTab = $("#journey-details-form");
    var tabPanel = $("#journey-details-content");
    var self = this;
    var tabs = [assignActivitiesTab, journeyDetailsTab];

    // Function to update ARIA attributes and visual state for activation
    var updateTabState = function(activeTabElement, inactiveTabElement) {
      // Update ARIA attributes and classes
      inactiveTabElement
        .removeClass('active')
        .attr({
          'aria-selected': 'false',
          'tabindex': '-1'
        });

      activeTabElement
        .addClass('active')
        .attr({
          'aria-selected': 'true',
          'tabindex': '0'
        });

      // Update tabpanel's aria-labelledby to point to active tab
      tabPanel.attr('aria-labelledby', activeTabElement.attr('id'));
    };

    // Function to handle tab activation
    var activateTab = function(tabElement, tabType) {
      if (activeTab === tabType) {
        return;
      }
      var otherTab = tabElement.is(assignActivitiesTab) ? journeyDetailsTab : assignActivitiesTab;
      activeTab = tabType;
      updateTabState(tabElement, otherTab);
      if (tabType === 'activities') {
        self.renderActivities();
        self.setFilterState();
      } else {
        self.renderForm();
      }
    };

    // Click event handlers
    assignActivitiesTab.click(function() {
      activateTab($(this), 'activities');
      $(this).focus();
    });
    journeyDetailsTab.click(function() {
      activateTab($(this), 'form');
      $(this).focus();
    });

    // Keyboard navigation for tabs (ARIA pattern)
    assignActivitiesTab.add(journeyDetailsTab).keydown(function(e) {
      var currentTab = $(this);
      var currentIndex = tabs.findIndex(function(tab) { return tab.is(currentTab); });
      var nextIndex;
      switch(e.which) {
        case KEYBOARD_KEYS.LEFT: // Left arrow
        case KEYBOARD_KEYS.UP: // Up arrow
          e.preventDefault();
          nextIndex = (currentIndex === 0) ? tabs.length - 1 : currentIndex - 1;
          tabs[nextIndex].focus();
          break;
        case KEYBOARD_KEYS.RIGHT: // Right arrow
        case KEYBOARD_KEYS.DOWN: // Down arrow
          e.preventDefault();
          nextIndex = (currentIndex === tabs.length - 1) ? 0 : currentIndex + 1;
          tabs[nextIndex].focus();
          break;
        case KEYBOARD_KEYS.ENTER: // Enter
        case KEYBOARD_KEYS.SPACE: // Space
          e.preventDefault();
          if (currentTab.is(assignActivitiesTab)) {
            activateTab(currentTab, 'activities');
          } else {
            activateTab(currentTab, 'form');
          }
          break;
        case KEYBOARD_KEYS.HOME: // Home
          e.preventDefault();
          assignActivitiesTab.focus();
          break;
        case KEYBOARD_KEYS.END: // End
          e.preventDefault();
          journeyDetailsTab.focus();
          break;
      }
    });

    // Ensure proper focus management when tabbing into the tab list
    var tabList = $('.journey-details-tabs');
    tabList.on('focus', function(e) {
      var activeTabElement = activeTab === 'activities' ? assignActivitiesTab : journeyDetailsTab;
      activeTabElement.focus();
    });

    // Set initial state
    activateTab(assignActivitiesTab, 'activities');
  };

  this.renderActivities = function(filterType = 'pending') {
    $("#journey-details-content").html(PARTIALS.journey_activities_loader());
    this.currentFilterType = filterType;
    this.journeyActivitiesParams = {
      query_hash: encodeURIComponent(JSON.stringify(JOURNEY_ACTIVITIES_LIST_QUERY[filterType]))
    };

    var apiConfig = {
      url: api_base_url + '/' + ctx.params.id + '/activities',
      data: this.journeyActivitiesParams,
      method: 'GET',
      getPageData: true
    };

    performServerCall(apiConfig).then(this.postActivitiesRender.bind(this));
  };

  this.postActivitiesRender = function(response) {
    if (activeTab != 'activities') {
      return;
    }
    this.activitiesResponseData = response;
    var activitiesData = {
      filterOptions: JOURNEY_ACTIVITIES_FILTER,
      activitiesData: response,
      currentFilterType: this.currentFilterType
    };

    $("#journey-details-content").html(PARTIALS.journey_details_activities(activitiesData));

    if (response.journey_request_activities.length === 0) {
      $(".journey-activities-no-result").addClass("no-result");
      $('.journey-activities-info').addClass('hide');
    } else {
      $(".journey-activities-no-result").removeClass("no-result");
      $('.journey-activities-info').removeClass('hide');
      this.initiatePageless();
    }

    new AppMenuActions('#journey-activities-filter', this.onFilter.bind(this));

    triggerFSEvent({
      event: FSEVENTS.PAGEUPDATE,
      detail: {
        ctx: ctx,
        page: PAGE_NAME[ctx.routePath]
      }
    });
  };

  this.onFilter = function(ev) {
    this.setFilterState(ev.target.id);
    this.renderActivities(ev.target.id);
  };

  this.fetchInitiatorConfig = function() {
    if (cachedInitiatorFormConfig) {
      return Promise.resolve(cachedInitiatorFormConfig);
    }
    
    return performServerCall({
      url: API_URLS.journey_requests.getInitiatorFormConfig.replace('[request_id]', journeyRequestData.display_id),
      type: "GET",
      getPageData: true
    }).then(response => {
      cachedInitiatorFormConfig = response;
      return response;
    }).catch(handleError);
  };

  this.renderForm = function() {
    if(!journeyForm) {
       journeyForm = JourneyRequestForm({
        journeyRequestData: journeyRequestData,
        journeyRequestMeta: journeyRequestMeta,
        api_base_url: api_base_url
      });
    }
    
    // Just create the journey config promise and pass it to the form
    const initiatorFormConfigPromise = this.fetchInitiatorConfig();
    
    // Let the form handle loading, service locations fetching, and rendering
    journeyForm.renderForm(initiatorFormConfigPromise);
  };

  this.setFilterState = function(filterType = 'pending') {
    JOURNEY_ACTIVITIES_FILTER.forEach(function(item) {
      item.selected = false;
      item.text = I18n.t('portal.journey.activities.' + item.id);
      if (item.id === filterType) {
        item.selected = true;
      }
    });
  };

  this.initiatePageless = function() {
    var pagelessConfig = {
      container: document.getElementById("journey-activities-list"),
      scrollContainer: document,
      ajaxURL: api_base_url + '/' + ctx.params.id + '/activities',
      ajaxParams: this.journeyActivitiesParams,
      templateName: "journey_activities",
      meta: this.activitiesResponseData.meta,
      templateParams: {
        currentFilterType: this.currentFilterType
      }
    };
    this.pageLessObj = new FsPageless(pagelessConfig);
  };

  /** Begin: Journey request cancellation logic */
  this.initJourneyDetailsCancelActions = function() {
    const self = this;
    self.$cancelJourneyBtn = $('.cancel-journey-btn');

    if(["CANCELLATION_IN_PROGRESS", "CANCELLED"].includes(journeyRequestData.status)) {
      this.showStatusBadge(journeyRequestData.status);
    }

    if(journeyRequestData.status !== "IN_PROGRESS") {
       this.hideCancelJourneyBtn();
       return;
    }

    const cancellationAllowed = journeyRequestMeta.privileges && journeyRequestMeta.privileges.includes('CANCEL_JOURNEY_REQUESTS');
    this.showCancelJourneyBtn();
    if(!cancellationAllowed) {
      this.disableCancelJourneyBtn();
    }
    else{
      this.attachCancelJourneyBtnEvents();
    }
  };

  this.showStatusBadge = function(status) {
    jQuery('#journey-status-pill').html(PARTIALS.journey_request_status_pill({status: status}));
  };

  this.hideCancelJourneyBtn = function() {
    this.$cancelJourneyBtn.addClass('hide');
    this.$cancelJourneyBtn.off('.cancel-journey');
  };

  this.disableCancelJourneyBtn = function() {
    this.$cancelJourneyBtn.attr('disabled', true);
    const cancelJourneyInfo = {
      targetParent: document.getElementById('journey-details-page'),
      targetSelector: '.cancel-journey-btn',
      tooltipText: I18n.t('portal.journey.cancel_journey_permission_info'),
      offsetLeft:-140,
      tooltipTop: 40
    };
    FsTooltip(cancelJourneyInfo);
  };

  this.showCancelJourneyBtn = function() {
    this.$cancelJourneyBtn.removeClass('hide');
  };

  this.performCancelJourney = function(modal) {
    const self = this;
    const POLL_INTERVAL = 500; // 0.5 seconds
    const MAX_POLLS = 10;
    
    // Handle UI updates based on cancellation status
    const handleCancellationStatus = function(status) {
      modal.hide();
      
      if (status === "CANCELLED") {
        new FSToastr({
          message: I18n.t('portal.journey.journey_request_cancel_success_msg'),
          type: "success"
        }, true);
      } else if (status === "CANCELLATION_IN_PROGRESS") {
        new FSToastr({
          message: I18n.t('portal.journey.journey_request_cancel_in_progress_msg'),
          type: "warning"
        }, true);
      } else {
        new FSToastr({
          message: I18n.t('portal.journey.journey_request_cancel_failure_msg', {
            support_email: PORTAL.support_email
          }),
          type: "error"
        }, true);
      }
      
      self.hideCancelJourneyBtn();
      self.showStatusBadge(status);

      //update the latest status to the cached object
      journeyRequestData.status = status;

      /* Upon successful cancellation, the form update section should be changed to read-only mode.
         Also, do not rerender the form if the status still in cancelation in progress,
          as this may remove the unsaved values, and update is still allowed. */
      if(activeTab === 'form') {
        journeyForm.renderForm(this.fetchInitiatorConfig());
      }
    };
    
    // Handle error in API calls
    const handleError = function(er) {
      console.log(er);
      modal.hide();
      new FSToastr({
        message: I18n.t('portal.journey.journey_request_cancel_failure_msg', {
          support_email: PORTAL.support_email
        }),
        type: "error"
      }, true);
    };
    
    // Poll for status updates
    const pollStatus = function(pollCount) {
      performServerCall({
        url: api_base_url + '/' + journeyRequestData.display_id,
        type: 'GET',
        cache: false
      })
      .then(function(response) {
        const updatedStatus = response.journey_request.status;
        
        if (updatedStatus === "CANCELLED") {
          handleCancellationStatus(updatedStatus);
        } else if (pollCount < MAX_POLLS) {
          // Schedule next poll after interval
          setTimeout(function() {
            pollStatus(pollCount + 1);
          }, POLL_INTERVAL);
        } else {
          // Max polls reached, still in progress
          handleCancellationStatus("CANCELLATION_IN_PROGRESS");
        }
      })
      .catch(handleError);
    };
    
    // Start the cancellation process
    performServerCall({
      url: api_base_url + '/' + journeyRequestData.display_id + '/cancel',
      type: 'POST',
      dataType: 'text',
      cache: false
    })
    .then(function() {
      pollStatus(0);
    })
    .catch(handleError);
  };

  this.attachCancelJourneyBtnEvents = function() {
    this.$cancelJourneyBtn.off('.cancel-journey');
    this.$cancelJourneyBtn.on('click.cancel-journey', function() {
      var confirmModal = FSModal({
        title: I18n.t('portal.journey.cancel_journey_title'),
        template_str: I18n.t('portal.journey.cancel_journey_message'),
        submit_label: I18n.t('portal.journey.cancel_journey_btn'),
        cancel_label: I18n.t('portal.journey.dont_cancel_journey_btn'),
        modal_class: 'cancel-journey-modal',
        submit_callback: function() {
          $("#fs-modal").find(".submit-button").attr('disabled', true)
          .text(I18n.t('portal.journey.cancelling_journey_btn'));
          self.performCancelJourney(confirmModal);
        }
      });
      
      confirmModal.show();
    });
  };

  /** End: Journey request cancellation logic */

  if (hasAccess(ctx)) {
    this.init();
  } else {
    page.redirect(PAGE_URLS.home);
  }
};

function clearJourneyRequestDetails(ctx, next) {
  next();
}

/** JOURNEY REQUEST FORM - BEGINS */
const JourneyRequestForm = function(options) {
  var journeyRequestData = options.journeyRequestData;
  const journeyRequestMeta = options.journeyRequestMeta;
  var canUpdateForm = null; // this will be set upon renderForm called
  const api_base_url = options.api_base_url;

  const validateOptions = DynamicFormBuilder.validateOptions;
  
  // Cache for service locations
  let cachedServiceLocations = null;
  let initiatorFormConfigCache;
  
  let $initiatorForm = null;
  let $initiatorFormWrapper = null;
  let $journeyDetailsContent = null;

  const createFormOptions = function() {
    return {
      "main_element_type": "div",
      "container": "#initiator-form-fields",
      "replace_container": false,
      "dropdown_blank": true,
      "parent_container": "#initiator-form-fields",
      'applyCharacterLimitForUrl': true,
      "isTwoColumnLayout": true,
      "config_id": journeyRequestData.journey_config_id,
      "module": "journey",
      "control_elem_name_attr_prefix": 'journey_request',
      "maxAttachmentLimit": FORM_OPTIONS.max_attachment_size_limit,
      "is_value_mapping": true
    };
  };

  const validateForm = function() {
    var form = $initiatorForm;
    var isFormValid = form.valid();
    var areFormAttachmentFieldsValid = true;
    
    if (typeof areAttachmentFieldsValid !== 'undefined') {
      areFormAttachmentFieldsValid = areAttachmentFieldsValid(form, I18n.t("portal.validator.required"));
    }
    
    return isFormValid && areFormAttachmentFieldsValid;
  };

  const handleUpdateSuccess = function(response) {
    new FSToastr({
      message: I18n.t('portal.journey.journey_request_update_success_msg'),
      type: "success"
    }, true);

   Object.assign(journeyRequestData, response.journey_request);
   //rerender form
    $('#initiator-form-fields').html('');
    renderFormContent(initiatorFormConfigCache, cachedServiceLocations);
  };

  const handleUpdateError = function(error) {
    if (error.status === 400) {
      if (error.responseJSON && error.responseJSON.errors && error.responseJSON.errors.length) {
        new FSToastr(error.responseJSON.errors.map(function (error) {
          return {
            type: 'error',
            message: error.message
          }
        }), true);
        return;
      }
    }

    new FSToastr({
      message: I18n.t('portal.journey.journey_request_update_failure_msg', {
        support_email: PORTAL.support_email
      }),
      type: "error"
    }, true); 
  };

  const performUpdate = function(onFinish) {
    var form = $initiatorForm;
    var submitRequestBtn = $initiatorForm.find('.submit-initiator-form');
    var initiatorData = DynamicFormBuilder.prepareFormDataDTO(form);

    var payloadData = {
      initiator_data: initiatorData
    };

    submitRequestBtn.attr('disabled', true);
    performServerCall({
      url: api_base_url + '/' + journeyRequestData.display_id,
      type: 'PATCH',
      contentType: "application/json",
      data: JSON.stringify(payloadData),
      cache: false
    })
    .then(handleUpdateSuccess)
    .catch(handleUpdateError)
    .finally(function() {
      onFinish();
      submitRequestBtn.removeAttr('disabled');
    });
  };

  const attachFormEvents = function() {
    $initiatorForm.find('.cancel-btn').off('.initiator-form-cancel');
    $initiatorForm.find('.cancel-btn').on('click.initiator-form-cancel', function (event) {
       $("#journey-details-assign-activities").click();
    });
    if(!canUpdateForm) {
      $journeyDetailsContent.find('.submit-initiator-form')
        .attr('disabled', true);
      return;
    };
    
    $initiatorForm.off('.initiator-form-update');
    $initiatorForm.on('click.initiator-form-update', '.submit-initiator-form', function (event) {
      event.preventDefault();
      
      if (validateForm()) {
        var confirmModal = FSModal({
          title: I18n.t('portal.journey.confirm_update_title'),
          template_str: I18n.t('portal.journey.confirm_update_message'),
          submit_label: I18n.t('portal.proceed'),
          cancel_label: I18n.t('portal.cancel'),
          modal_class: 'update-journey-request-details-modal',
          submit_callback: function() {
            $("#fs-modal").find(".submit-button").attr('disabled', true);
            performUpdate(()=>{
              confirmModal.hide();
            });
          }
        });
        
        confirmModal.show();
      }
    });
  };
  
  const fetchServiceLocations = function() {
    if (cachedServiceLocations) {
      return Promise.resolve(cachedServiceLocations);
    }
    
    return getServiceItemLocations().then(response => {
      cachedServiceLocations = response;
      return response;
    });
  };

  const renderFormContent = function(initiatorFormConfig, serviceLocations) {
    $initiatorForm = $('#initiator-form');
    $initiatorForm.validate(validateOptions);    
    
    const custom_form_opts = createFormOptions();
    custom_form_opts['location_lf_options'] = serviceLocations;
    custom_form_opts['read_only_form'] = !canUpdateForm;
    
    /* made deepclone as the this object is getting mutated inside DynamicFormBuilder, 
       and causing the issue with rerendering */
    var fields = JSON.parse(JSON.stringify(initiatorFormConfig.fields));
    fields = DynamicFormBuilder.formatFieldType(fields);
    const formState = journeyRequestData.initiator_data;
    
    jQuery.each(fields, function (_index, field) {
      DynamicFormBuilder.init_cf(field, custom_form_opts, formState);
    });
    
    attachFormEvents();
    $initiatorFormWrapper.removeClass('loading');
  };

  const renderForm = function(initiatorFormConfigPromise) {
    $journeyDetailsContent = $('#journey-details-content');
    $journeyDetailsContent.html(PARTIALS.journey_details_form());

    // disable form update when the journey status is in dormant status
    canUpdateForm = journeyRequestMeta.can_update_initiator_form 
        && ["INITIATED", "IN_PROGRESS"].includes(journeyRequestData.status);
    

    $initiatorFormWrapper = $('#initiator-form-wrapper');
    $initiatorFormWrapper.addClass('loading');
    
    const serviceLocationsPromise = fetchServiceLocations();
    
    Promise.all([initiatorFormConfigPromise, serviceLocationsPromise])
      .then(([initiatorFormConfig, serviceLocations]) => {
        initiatorFormConfigCache = initiatorFormConfig;
        renderFormContent(initiatorFormConfig, serviceLocations);
      })
      .catch((error) => {
        $initiatorFormWrapper.removeClass('loading');
        handleError(error);
      });
  };

  return {
    renderForm: renderForm
  };
};
/** JOURNEY REQUEST FORM - ENDS */
