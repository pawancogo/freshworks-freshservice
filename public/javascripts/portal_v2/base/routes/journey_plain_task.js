function JourneyPlainTask(ctx) {
  this.RENDER_TYPES = {
    TASK: 1,
    ACTIVITY: 2,
    GUEST: 3
  };
  this.getActivityDetailsApiUrl = API_URLS.journey_requests.getActivityDetails;
  this.getJourneyDataApiUrl = API_URLS.journey_requests.getTaskJourneyData;
  this.getTaskDetailsApiUrl = API_URLS.journey_requests.taskFormData;
  this.journeyDataTitle = I18n.t('portal.journey.journey_data');
  this.params = getParams(ctx.path);
  this.taskData = {};
  this.TASK_COMPLETED_STATUS = 3;
  this.renderType = this.RENDER_TYPES.TASK;

  var queryParams = new URLSearchParams(window.location.search);
  this.isNavigatedFromCompleteActionItems = (queryParams.get('source') === 'action_items');

  if (PORTAL.is_guest_user) {
    this.getActivityDetailsApiUrl = API_URLS.journey_requests.getGuestActivityDetails;
    this.getTaskDetailsApiUrl = API_URLS.journey_requests.guestTaskFormData;
    this.getJourneyDataApiUrl = API_URLS.journey_requests.getGuestTaskJourneyData;
  }

  if (ctx.pathname.includes('activities')) {
    this.renderType = this.RENDER_TYPES.ACTIVITY;
  } else if (ctx.pathname.includes('guests')) {
    this.renderType = this.RENDER_TYPES.GUEST;
  }

  this.ctx = ctx;
  if (hasAccess(ctx)) {
    this.init();
  } else {
    page.redirect(PAGE_URLS.home);
  }
}

JourneyPlainTask.prototype = {
  init: function() {
    setPageName(this.ctx);
    document.getElementsByTagName('html')[0].scrollTop = 0;

    $(PAGE_MAIN).html(PARTIALS.plain_task_loader());
    // For old urls which might be redirected from the customers email, it will try to take to the task details page, 
    // so we need to redirect to the complete action items page. Note: all detail views are activity details pages.
    // Also, if the activity id is not present or is not a number, then we need to redirect to the complete action items page.
    var isActivityIdNotPresent = !this.ctx.params.activityId || (isNaN(parseInt(this.ctx.params.activityId)));
    if(isActivityIdNotPresent){
      page.redirect(`${PAGE_URLS.complete_action_items}?type=journey_tasks&page=1&per_page=10&filter_view=pending`);
      return;
    }
    if (this.renderType === this.RENDER_TYPES.ACTIVITY) {
      this.fetchActivityInfo();
    } else {
      this.fetchTaskInfo();
    }
  },

  fetchActivityInfo: function() {
    var self = this;

    var getActivityDetailsApiUrl = self.getActivityDetailsApiUrl.replace('[request_id]', this.ctx.params.journeyId).replace('[activity_id]', this.ctx.params.activityId);
    performServerCall({
      url: getActivityDetailsApiUrl,
      type: "GET",
      getPageData: true
    }).then(function (response) {
      self.activityDetails = response.journey_request_activity;
      self.journeyRequest = response.journey_request;
      self.activityMeta = response.meta;
      self.fetchTaskInfo();
    }).catch(function (error) {
      if (error.status == 400) {
        notFound();
      }
    });
  },

  fetchTaskInfo: function() {
    var apiConfig = {
      url: this.getTaskDetailsApiUrl.replace('[task_id]', this.ctx.params.taskId),
      method: 'GET',
      getPageData: true
    }
    performServerCall(apiConfig).then(this.postRender.bind(this));
  },

  postRender: function(response) {
    this.taskData.it_task = response.it_task || {};

    var pageConfig = {
      breadcrumbs: {
        list: this.formatBreadcrumbs()
      },
      canShowSubmitCta: this.taskData.it_task.status !== this.TASK_COMPLETED_STATUS,
      plainTask: {
        title: this.taskData.it_task.title,
        due_at: this.taskData.it_task.due_date,
        status: this.taskData.it_task.task_due_status
      }
    };
    if (this.renderType === this.RENDER_TYPES.ACTIVITY) {
      pageConfig.isActivityDetails = true;
      pageConfig.activityDetails = {
        title: this.activityDetails.title,
        due_date: this.activityDetails.due_date,
        status: this.activityDetails.status
      };
    }
    $(PAGE_MAIN).html(PAGES_TEMPLATES.journey_plain_task(pageConfig));
    $("#journey-plain-task-content-description").html(DOMPurify.sanitize(this.taskData.it_task.description));

    $("#journey-data-section").addClass('loading');
    this.afterRender();
    this.fetchJourneyData();

    triggerFSEvent({
      event: FSEVENTS.PAGEUPDATE,
      detail: {
        ctx: this.ctx,
        page: PAGE_NAME[this.ctx.routePath]
      }
    });
  },

  fetchJourneyData: function() {
    var self = this;
    performServerCall({
      url: this.getJourneyDataApiUrl.replace('[request_id]', this.ctx.params.journeyId).replace('[task_id]', this.ctx.params.taskId),
      type: "GET",
      getPageData: true
    }).then(function (response) {
      $("#journey-data-section").removeClass('loading');
      self.journeyData = self.formatJourneyData(response);
      self.renderJourneyData();
    });
  },

  renderJourneyData: function () {
    var isJourneyDataAvailable = this.journeyData.length > 0;
    $("#journey-data-section").toggleClass('no-journey-data', !isJourneyDataAvailable);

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

  formatBreadcrumbs: function() {
    var breadcrumbs = [];
    var currentPageTitle, queryParams;

    if (!PORTAL.is_guest_user) {
      breadcrumbs.push({
        url: PAGE_URLS.home,
        content: I18n.t('portal.home')
      });
    }

    var getQueryParams = function() {
      return new URLSearchParams(window.location.search);
    }

    if (this.isNavigatedFromCompleteActionItems) {
      currentPageTitle = this.activityDetails.title;
      queryParams = `page=1&per_page=10&filter_view=pending`;

      // If the page is navigated from complete action items for guest user, add the token to the query params
      if (PORTAL.is_guest_user && this.renderType !== this.RENDER_TYPES.GUEST) {
        var searchParamsObj = getQueryParams();
        queryParams += `&token=${searchParamsObj.get('token')}`;
      }
    } else {
      currentPageTitle = this.taskData.it_task.title;
    }
  
    if (this.renderType === this.RENDER_TYPES.TASK || this.isNavigatedFromCompleteActionItems) {
      var baseUrl = PORTAL.is_guest_user ? PAGE_URLS.journeys_guest_action_items : PAGE_URLS.complete_action_items;

      breadcrumbs.push({
        url: `${baseUrl}?type=journey_tasks${queryParams ? `&${queryParams}` : ''}`,
        content: I18n.t('portal.card.complete_items.title')
      }, {
        content: currentPageTitle,
        lastLink: true
      })
    } else if (this.renderType === this.RENDER_TYPES.GUEST) {
      var searchParamsObj = getQueryParams();
      breadcrumbs.push({
        url: `${PAGE_URLS.journeys_guest_action_items}?token=${searchParamsObj.get('token')}`,
        content: I18n.t('portal.card.complete_items.title')
      }, {
        content: currentPageTitle,
        lastLink: true
      })
    } else if (this.renderType === this.RENDER_TYPES.ACTIVITY) {
      breadcrumbs.push({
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
      });
    }
    return breadcrumbs;
  },

  handleRedirect: function() {
    if (PORTAL.is_guest_user) {
      var queryParams = new URLSearchParams(window.location.search);
      page.redirect(`${PAGE_URLS.journeys_guest_action_items}?token=${queryParams.get('token')}`);
    } else {
      if (this.renderType === this.RENDER_TYPES.ACTIVITY) {
        page.redirect(`${PAGE_URLS.journey_requests}/${this.ctx.params.journeyId}`);
        return;
      }
      page.redirect(`${PAGE_URLS.complete_action_items}?type=journey_tasks`);
    }
  },

  afterRender: function() {
    var self = this;
    var markAsCompletedButton = $("button#mark-as-completed");

    $("button#cancel-task").click(function() {
      self.handleRedirect();
    });
    markAsCompletedButton.click(function() {
      markAsCompletedButton.attr('disabled', true);
      this.taskData.it_task.status = this.TASK_COMPLETED_STATUS;

      var apiConfig = {
        url: this.getTaskDetailsApiUrl.replace('[task_id]', this.ctx.params.taskId),
        method: 'PUT',
        contentType: "application/json",
        data: JSON.stringify({
          it_task: {
            id: this.taskData.it_task.id,
            status: this.taskData.it_task.status,
            custom_fields: this.taskData.it_task.custom_fields
          }
        }),
        cache: false
      };

      performServerCall(apiConfig)
        .then(this.onTaskCompletedSuccess.bind(this))
        .catch(this.onTaskCompletedFailure.bind(this))
        .finally(function() {
          markAsCompletedButton.removeAttr('disabled');
        });
    }.bind(this));
  },

  onTaskCompletedSuccess: function () {
    new FSToastr({
      message: I18n.t('portal.journey.plain_task_success_msg'),
      type: "success"
    }, true);
    this.handleRedirect();
  },

  onTaskCompletedFailure: function (error) {
    if (error.responseJSON && error.responseJSON.errors && error.responseJSON.errors.length) {
      new FSToastr(error.responseJSON.errors.map(function (error) {
        return {
          type: 'error',
          message: error.message
        }
      }), true);
    } else {
      new FSToastr({
        message: I18n.t('portal.journey.plain_task_failure_msg', {
          support_email: PORTAL.support_email
        }),
        type: "error"
      }, true);
    }
  }
}

function journeyPlainTask(ctx) {
  if (!PORTAL.is_guest_user && !FEATURES.journeys) {
    page.redirect(PAGE_URLS.home);
    return false;
  } else {
    new JourneyPlainTask(ctx);
  }
}

function clearjourneyPlainTask(ctx, next){
  next();
}
