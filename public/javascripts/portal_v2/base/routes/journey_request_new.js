function JourneyRequestNew(ctx) {
  
  this.field_type_map = FORM_OPTIONS.field_type_map;
  this.custom_opts = {
    "main_element_type": "div",
    "container": "#initiator-form-fields",
    "replace_container": false,
    "dropdown_blank": true,
    "parent_container": "#initiator-form-fields",
    'applyCharacterLimitForUrl': true,
    "isTwoColumnLayout": true,
    "config_id": ctx.params.configId,
    "module": "journey",
    "control_elem_name_attr_prefix": 'journey_request',
    "maxAttachmentLimit": FORM_OPTIONS.max_attachment_size_limit
  };

  this.validateOptions = DynamicFormBuilder.validateOptions;

  this.ctx = ctx;
  if (hasAccess(ctx)) {
    this.init();
  } else {
    page.redirect(PAGE_URLS.home);
  }
}

JourneyRequestNew.prototype = {
  init: function() {
    setPageName(this.ctx);
    const self = this;
    $(PAGE_MAIN).html(PARTIALS.service_request_loader());
    
    performServerCall({
      url: API_URLS.journeys.initiatorFormConfig.replace('[journey_id]', this.ctx.params.configId),
      type: "GET",
      getPageData: true
    }).then(function(response) {
      self.journeyConfigResponse = response;
      self.journeyConfig = response.response_data;
      self.render();
    }).catch(function (error) {
      if (error.status == 400) {
        notFound();
      }
    });
  },

  render: function () {
    const self = this;
    const breadcrumbs = this.initBreadcrumbs();

    $(PAGE_MAIN).html(PAGES_TEMPLATES.journey_request_new({
      breadcrumbs: breadcrumbs,
      journeyConfig: self.journeyConfig,
      journeyTypeIcon: `journey-type-${self.journeyConfig.journey_type_id}`,
      cancelUrl: self.getCancelUrl()
    }));

    self.attachEvents();
    $('#initiator-form').validate(self.validateOptions);

    getServiceItemLocations(self).then(function (locationOptions) {
      self.custom_opts['location_lf_options'] = locationOptions;

      var initiatorConfig = self.journeyConfig.initiator_config;
      var fields = initiatorConfig.form.fields;
      fields = self.formatFieldType(fields);
      jQuery.each(fields, function (index, field) {
        DynamicFormBuilder.init_cf(field, self.custom_opts, "");
      });

      triggerFSEvent({
        event: FSEVENTS.PAGEUPDATE,
        detail: {
          ctx: self.ctx,
          page: PAGE_NAME[self.ctx.routePath],
          data: self.journeyConfigResponse
        }
      });
    });

  },

  formatFieldType: function(fields) {
    const self = this;
    return fields.map(field => {
      field.type = self.field_type_map[field.type];
      if (field.fields && field.fields.length) {
        field.fields = this.formatFieldType(field.fields);
      }
      return field;
    })
  },

  initBreadcrumbs: function() {
    return {
      list: [{
        url: PAGE_URLS.home,
        content: I18n.t('portal.home')
      },
      {
        url: PAGE_URLS.journey_config_show,
        content: I18n.t('portal.journey.initiate_journey_request'),
      },
      {
        url: `${PAGE_URLS.journey_config_show}?journey_type_id=${this.journeyConfig.journey_type_id}`,
        content: this.journeyConfig.journey_type_name,
      },
      {
        content: this.journeyConfig.name,
        lastLink: true
      }]
    };
  },

  getCancelUrl: function() {
    var queryParams = new URLSearchParams(this.ctx.querystring);
    var selectedJourneyType = queryParams.get('journey_type_id');

    if (selectedJourneyType) {
      return `${PAGE_URLS.journey_config_show}?journey_type_id=${selectedJourneyType}`;
    }

    return PAGE_URLS.journey_config_show;
  },

  createJourneyRequest: function () {
    var form = $('#initiator-form');
    var submitRequestBtn = $('.submit-journey-request');
    var areFormAttachmentFieldsValid = true;
    if (typeof areAttachmentFieldsValid !== 'undefined') {
      areFormAttachmentFieldsValid = areAttachmentFieldsValid(form, I18n.t("portal.validator.required"));
    }
    
    if (form.valid()) {
      if (!areFormAttachmentFieldsValid) return;
      var initiatorData = DynamicFormBuilder.prepareFormDataDTO(form);

      var payloadData = {
        journey_id: this.ctx.params.configId,
        initiator_data: initiatorData
      }

      submitRequestBtn.attr('disabled', true);
      performServerCall({
        url: API_URLS.journeys.initiateJourneyRequest,
        type: 'POST',
        contentType: "application/json",
        data: JSON.stringify(payloadData),
        cache: false
      })
      .then(this.onCreateJourneyRequestSuccess)
      .catch(this.onCreateJourneyRequestFailure)
      .finally(function() {
        submitRequestBtn.removeAttr('disabled');
      });
    }
  },

  onCreateJourneyRequestSuccess: function (data) {
    new FSToastr({
      message: I18n.t('portal.journey.journey_request_initiate_success_msg'),
      type: "success"
    }, true);

    var privileges = data && data.meta && data.meta.privileges;
    if (USER_INFO.is_agent && privileges && privileges.includes('VIEW_JOURNEY_REQUESTS')) {
      var journeyRequestId = data.journey_request.display_id;
      var redirectUrl = `/a/journeys/requests/${journeyRequestId}`;
      window.location.href = redirectUrl;
    } 
    else {
      page(PAGE_URLS.journey_requests); // TODO: Redirect to journey req details view in support portal once it is developed
    }
  },

  onCreateJourneyRequestFailure: function (error) {
    if (error.status === 400) {
      if (error.responseJSON && error.responseJSON.errors && error.responseJSON.errors.length) {
        new FSToastr(error.responseJSON.errors.map(function (error) {
          return {
            type: 'error',
            message: error.message
          }
        }), true);
      }
    } else {
      new FSToastr({
        message: I18n.t('portal.journey.journey_request_initiate_failure_msg', {
          support_email: PORTAL.support_email
        }),
        type: "error"
      }, true);
    }
  },

  attachEvents: function () {
    var self = this;
    var body = $('body');

    body.off('.journey-request');
    body.on('click.journey-request', '.submit-journey-request', function (event) {
      self.createJourneyRequest();
      event.preventDefault();
    });
  }
}

function journeyRequestNew(ctx) {
  if (!PORTAL.has_initiate_journey_access) {
    page.redirect(PAGE_URLS.home);
    return false;
  }
  else {
    new JourneyRequestNew(ctx);
  }
}

function clearJourneyRequestNew(ctx, next) {
  $('body').off('.journey-request');
  next();
}
