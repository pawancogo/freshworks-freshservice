function ServiceRequestCatalog(ctx) {
  this.PER_PAGE = 30;
  this.pageLoad = 1;
  this.QUANTITY_INCREASE = 1;
  this.QUANTITY_DECREASE = 0;
  this.QTY_MAX = 2147483647;
  this.serviceRequestUrl = (API_URLS.catalog.show + '/' + ctx.params.catalogId);
  this.LOANER_INTERVAL = (30 * 60 * 1000);
  this.serviceData = {};
  this.totalItems = [];
  this.additionalItemsMap = {}
  this.autoFillHelper = null;
  this.autoFillQueue = [];
  this.iframe_query = ctx.querystring;
  this.isIframe = portal.page_type && portal.page_type === 'freshdesk';
  this.CONCURRENCY_LIMIT = 3;
  this.reqLimitter = new Concurrently(this.CONCURRENCY_LIMIT);
  this.MAX_ITEMS_WITHOUT_REQ_LIMIT = 15;
  this.placeRequestState = {
    disableForLoaner: false,
    disableForAttachment: false
  }
  this.allowAttachmentInBundleItems = TEMP_FLAGS.allow_attachment_in_bundle_items;
  //This code checks if the portal is customized
  this.isPortalCustomized = $('head #tmpl_category_list').length;
  //Portal customization should take precedence over category_hierarchy_allowed flag
  this.isCategoryHierarchyAllowed = TEMP_FLAGS.is_category_hierarchy_allowed && !this.isPortalCustomized;
  // used for prevent duplication tickets
  this.isRequestSubmitting = false;
  this.isSharedCatalog = window.WorkspaceStrategiesUtils && window.WorkspaceStrategiesUtils.isSharedCatalog({ strategy: PORTAL.mode });

  this.custom_opts = {
    "main_element_type": "div",
    "container": "#item-fields",
    "replace_container": false,
    "level": 1,
    "dropdown_blank": true,
    "catalog_id": ctx.params.catalogId,
    "parent_container": "#item-fields",
    "child_container": ".bundle-items-container",
    "autofill_trigger": "#item-fields .custom-field",
    'applyCharacterLimitForUrl': true,
    onAttachmentChange: function (contextId) {
      var v = window.serviceRequestBRFormValidator;
      if (v && contextId) v.executeBusinessRules(String(contextId));
    }
  };

  if (this.isIframe){
    this.serviceRequestUrl += '?' + ctx.querystring;
    $(PAGE_MAIN).addClass('iframe-version');
  }

  this.fieldValidationDependencyMap = {};

  this.validateOptions = {
    ignore: ".bundle-items-container .bundle-section:not(.expanded) .custom-field .required, .input-container.hide .required, .ps-multiple input, .custom_multi_lookup .multiselect input, .attachment-input",
    errorPlacement: function (error, element) {
      if (element.prop("type") == "checkbox") {
        error.insertAfter(element.parent().next());
      }
      else if (element.parents('.req-text-container').length) {
        error.insertAfter(element.parents('.req-text-container'));
      }
      else if (element.parents('.request-for-search').length) {
        error.insertAfter(element.parents('.request-for-search'));
      }
      else if (element.hasClass("hasDatePicker") || element.hasClass("timepicker")) {
        error.insertAfter(element.closest('.date-time-box'));
      }
      else if (element.hasClass("power-select")) {
        error.insertAfter(element.parent());
      }
      else if (element.hasClass("autocomplete_field")) {
        error.insertAfter(element.parent().parent());
      }
      else if(element.prop("type") == "file") {
        error.insertAfter(element.parent());
        $('.attach-btn').attr('aria-describedby', error.attr('id'));
      }
      else {
        error.insertAfter(element);
      }
    },
    invalidHandler: function (event, validator) {
      var firstElement = validator.errorList[0] && validator.errorList[0].element;
      if (firstElement) {
        if ($(firstElement).hasClass('autocomplete-mask-element')) {
          $(firstElement).parent().find('.search-select').focus();
        }
        else if ($(firstElement).hasClass('power-select') || $(firstElement).hasClass('timepicker')) {
          $(firstElement).siblings('.power-select').find('.power-select-trigger').focus();
        }
        else if($(firstElement).prop('type') === "file") {
          $(firstElement).parent().find(".attach-btn").focus();
        }
        else {
          $(firstElement).focus();
        }
      }
    },
    highlight: function (element, errorClass) {
      if ($(element).hasClass('hasDatePicker')) {
        $(element).parent().addClass(errorClass + "-date");
      }
      else if ($(element).hasClass('timepicker')) {
        $(element).parent().find('.timepicker-select > .power-select-trigger').addClass(errorClass + "-time");
      }
      else {
        $(element).parents('.custom-field, .request-for, .req-text-container, .input-container').addClass(errorClass + "-group");
      }
    },
    unhighlight: function (element, errorClass) {
      if ($(element).hasClass('hasDatePicker')) {
        $(element).parent().removeClass(errorClass + "-date");
      }
      else if ($(element).hasClass('timepicker')) {
        $(element).parent().find('.timepicker-select > .power-select-trigger').removeClass(errorClass + "-time");
      }
      else {
        $(element).parents('.custom-field, .request-for, .req-text-container, .input-container').removeClass(errorClass + "-group");
      }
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
    }
  };
  this.iFrameRequest = new iFrameRequest();
  this.ctx = ctx;
  setPageName(this.ctx, true);
  if (this.isIframe){
    $(DOC_BODY).addClass('iframe-version');
  }
  this.init();
}

ServiceRequestCatalog.prototype = {
  init: function () {
    $(PAGE_MAIN).html(PARTIALS.service_request_loader());
    performServerCall({
      url: this.serviceRequestUrl,
      type: "GET",
      getPageData: true
    })
      .then(function (response) {
        if (this.iFrameRequest.postErrMessage(response)){
          return false;
        }
        this.serviceData = response;
        this.serviceData['quantity'] = 1;
        if (this.serviceData && this.serviceData.package) {
          performServerCall({
            url: this.constructAdditionalItemUrl(),
            type: "GET"
          })
            .then(function (data) {
              if (this.iFrameRequest.postErrMessage(data)){
                return false;
              }
              data.additional_items.forEach(function (item) {
                item['quantity'] = 1;
                this.totalItems.push(item);
              }.bind(this));
              this.setRequestPage(data);
            }.bind(this));
        }
        else {
          this.setRequestPage();
        }
      }.bind(this));
  },

  getSRFormElementSelector: function (name, formId) {
    return '[data-field-name$="' + formId + '~' + String(name) + '"]';
  },

  isFieldHiddenForRequester: function (field) {
    var fieldOptions = (field && field.field_options) || {};
    var isFormulaField = fieldOptions.formula === 'true';
    return isFormulaField
      ? fieldOptions.displayed_to_requester === 'false'
      : fieldOptions.requester_can_edit === 'false';
  },

  togglePlaceRequest: function (shouldDisable, toggleFor) {
    this.placeRequestState["disableFor" + toggleFor] = shouldDisable;
    $('.place-request-btn').prop('disabled',
      this.placeRequestState['disableForLoaner'] ||
      this.placeRequestState['disableForAttachment']
      );
  },

  toggleAvailableTimes: function (timeInfo, displayTable) {
    $('.available-info-container').html(PARTIALS.available_time_slot({
      displayTable: displayTable,
      name: this.serviceData.name,
      timeSlot: timeInfo.values
    }));
    if (displayTable && timeInfo.values) {
      new AppMenuActions('#available-time');
    }
  },

  loanerFuntion: function (path) {
    var fromDate = $('#from-date'), 
        toDate = $('#to-date'), 
        fromTime = fromDate.parent().siblings('.timepicker'),
        toTime = toDate.parent().siblings('.timepicker'),
        locationId = $("#loc-id");
    this.togglePlaceRequest(true, 'Loaner');
    if (fromDate.val() !== "" && fromTime.val() !== "" && toDate.val() !== "" && toTime.val() !== "") {
      if (this.isIframe){
        path = API_URLS.fd_integration.find_availability.replace('{id}', this.ctx.params.catalogId)+'?'+this.ctx.querystring;
      }else{
        path += '/find_availability';
      }

      let checkToHitAvailability = this.serviceData.ci_type_id;
      if(FEATURES.itam_powered_from_device42) {
        checkToHitAvailability = this.serviceData.physicalsubtype_id || this.serviceData.hardware_model_id || this.serviceData.device_type_id;
      }
      if (checkToHitAvailability) {
        performServerCall({
          type: 'POST',
          url: path,
          data: {
            check_slot: {
              from_date_date: fromDate.val(),
              from_date_time: fromTime.val(),
              to_date_date: toDate.val(),
              to_date_time: toTime.val(),
              location_id: locationId.val()
            }
          }
        })
          .then(function (timeInfo) {
            var loanerSection = $('.loaner-section');
            if (timeInfo.availability) {
              if (timeInfo.values && timeInfo.values.length) {
                loanerSection.find('.available-info-container').show();
                this.togglePlaceRequest(true, 'Loaner');
                this.toggleAvailableTimes(timeInfo, true);
              }
              else {
                $('.avail-asset').val(timeInfo.temp_id);
                this.togglePlaceRequest(false, 'Loaner');
                loanerSection.find('.available-info-container').hide();
              }
            }
            else {
              loanerSection.find('.available-info-container').show();
              this.togglePlaceRequest(true, 'Loaner');
              this.toggleAvailableTimes(timeInfo);
            }
          }.bind(this));
      }
      else {
        this.togglePlaceRequest(false, 'Loaner');
      }
    }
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

  setLoanerTime: function (startDate, startTime, endDate, endTime) {
    var fromDate = $('#from-date'), toDate = $('#to-date');
    fromDate.val(startDate);
    toDate.val(endDate);
    fromDate.parent().siblings('.timepicker').val(DateUtils.timeConvertor(startTime));
    document.querySelector('#from-time').dispatchEvent(this.getEvent());
    toDate.parent().siblings('.timepicker').val(DateUtils.timeConvertor(endTime));
    document.querySelector('#to-time').dispatchEvent(this.getEvent());
  },

  getLocationDetails: function () {
    var canLoadLocations = !this.isSharedCatalog;
    if (canLoadLocations) {
      return getServiceItemLocations(this).then(function (locationOptions) {
        return locationOptions;
      });
    }
    return Promise.resolve([]);
  },
  postRender: function () {
    var totalBundles = [];
    var self = this;
    var imgsLoadedInItem = 0;
    var element = $('.service-description > .long');
    var canLimitReq = self.canLimitReq(self.totalItems);
    $('.service-details > .service-item-name').focus();
    $('.service-description > .long img').on('load', function() {
      imgsLoadedInItem++;
      // Since mobile content is in the DOM, we need to get half of the img length.
      if(($('.service-description > .long img').length / 2) === imgsLoadedInItem) {
         self.triggerReadMore(element);
      }
    });
    self.triggerReadMore(element);
    self.attachEvents();

    $('#service-item-request').validate(self.validateOptions);

    if (FEATURES.service_request_description) {
      let descriptionField = {
        custom: false,
        editable: true,
        field_options: {
        visible_in_portal: "true",
        visible_in_public: "false"
        },
        fields: [],
        label: I18n.t('portal.tickets.description'),
        name: "description_html",
        srTicketField: true,
        placeholder: "",
        required: false,
        type: "default_description"
      }
      PortalFormBuilder.init_cf(descriptionField, self.custom_opts, ""); 
    }
	
    if (self.serviceData && self.serviceData.fields.length) {
      if (USER_INFO && !USER_INFO.is_assumed_user) {
        self.custom_opts.is_value_mapping = true;
        self.custom_opts.is_prepopulate_field = true;
      }

      var fetchServiceItemLocations = function(){
        return self.getLocationDetails().then(function (locationOptions) {
        self.custom_opts['location_lf_options'] = locationOptions;
        self.custom_opts['iframe_query'] = self.iframe_query;
        self.custom_opts['isIframe'] = self.isIframe;
        self.custom_opts['is_shared_catalog'] = self.isSharedCatalog;
        self.custom_opts['formulaFieldContext'] = portalUtils.buildFormulaFieldContext(self.ctx.params.catalogId, self.serviceData, { module: 'SR', getSelector: self.getSRFormElementSelector });
        self.fieldValidationDependencyMap[self.ctx.params.catalogId] = expressionValidationUtil.getFieldsDependencyMapping(self.serviceData.fields, function(field) {
          return self.getSRFormElementSelector(field.name, self.ctx.params.catalogId);
        });
        jQuery.each(self.serviceData.fields, function (index, field) {
          if (self.isFieldHiddenForRequester(field)) return;
          PortalFormBuilder.init_cf(field, self.custom_opts, "");
        });
        if (!self.totalItems.length && !self.serviceData['loaned?']) {
          self.togglePlaceRequest(false, 'Loaner');
        }
        self.applyBusinessRules();

        /**
         * Prefill form data from params if available
         * */
        prefillFormData({selectorPrefix: '[name="requested_item_values[' + self.ctx.params.catalogId + '][requested_item_value_attributes]'});

        triggerFSEvent({
          event: FSEVENTS.PAGEUPDATE,
          detail: {
            ctx: self.ctx,
            page: PAGE_NAME[self.ctx.routePath],
            data: self.serviceData
          }
        });
        return true;
      })};
      
      if(canLimitReq){
        totalBundles.push(fetchServiceItemLocations);
      }
      else{
        totalBundles.push(fetchServiceItemLocations());
      }
    }
    else {
      triggerFSEvent({
        event: FSEVENTS.PAGEUPDATE,
        detail: {
          ctx: self.ctx,
          page: PAGE_NAME[self.ctx.routePath],
          data: self.serviceData
        }
      });
    }
    if (self.serviceData['loaned?']) {
      var sectionLoaner = $('.loaner-section');

      new DateInterval({
        interval: this.LOANER_INTERVAL,
        callback: function () {
          self.loanerFuntion(self.ctx.canonicalPath);
        },
        step: 30,
        fromDate: '#from-date',
        toDate: '#to-date',
        fromTime: '#from-time',
        toTime: '#to-time',
        fromDateContainer: '.from-date',
        toDateContainer: '.to-date'
      });

      if (self.serviceData.locations && self.serviceData.locations.length) {
        $('.location-select').powerselect();
      }

      sectionLoaner.off('.available-time');

      sectionLoaner.on('click.available-time', '.time-info', function (event) {
        var availableContainer = $(this);
        self.setLoanerTime(availableContainer.data('start-date'), availableContainer.data('start-time'), availableContainer.data('end-date'), availableContainer.data('end-time'));
        event.preventDefault();
      });

      sectionLoaner.on('click.available-time', '.btn-clear', function () {
        self.togglePlaceRequest(true, 'Loaner');
      });
    }
    if (self.totalItems.length) {
      new FSAccordian('.bundle-items-container');
      self.totalItems.forEach(function (item) {
        if (item.mandatory) {
          var mandatoryElement = $('.bundle-items-container').find('[data-id="' + item.display_id + '"]');
          mandatoryElement.siblings('input.bundle-item-check').prop("checked", true).attr('disabled', true);
          var toggleChildItem = function(){
            return self.toggleAdditionalItem(item.display_id, mandatoryElement.find('.bundle-expand'), mandatoryElement.parent().parent())
          }

          if(canLimitReq){
            totalBundles.push(toggleChildItem);
          }
          else{
            totalBundles.push(toggleChildItem())
          }
        }
      });
      var promisesArr = totalBundles;
      if(canLimitReq){
        promisesArr = self.reqLimitter.pushMultipleTasks(totalBundles);
      }

      Promise.all(promisesArr)
        .then(function () {
          self.initAutoFillHelper();

          if (!self.serviceData['loaned?']) {
            self.togglePlaceRequest(false, 'Loaner');
          }
          triggerFSEvent({
              event: FSEVENTS.PAGEUPDATE,
              element: $('.bundle-items-container'),
              detail: {
                ctx: self.ctx,
                page: PAGE_NAME[self.ctx.routePath],
                type: 'mandatoryAdditionalItemFields'
              }
            });
        });
    }
    if (!self.totalItems.length && !self.serviceData['loaned?'] && !self.serviceData.fields.length) {
      self.togglePlaceRequest(false, 'Loaner');
    }

    if (self.serviceData.attachment_visibility) {
      var opts = { mandatory_attachment: self.serviceData.attachment_mandatory, attachmentInputName: self.serviceData.display_id + '~attachment_ids', attachmentItemId: self.serviceData.display_id };
      new FSAttachments('place-request-attachments', ATTACHMENT_LIMIT, opts);
    }

    /** 
      If we search an item from the Service Catalog page and directly select the item from the suggestions then
      we will be redirected to catalog item details page and from there if we try to return back to previous page 
      by clicking on the breadcrumb link, It doesn't work.
     */
    window.catalogListActivePage = null;
  },

  triggerReadMore: function(element) {
    element.readmore({
      collapsedHeight: 0,
      moreLink: '<input type="button" class="read-more" value="' + I18n.t("portal.read_more") + '"/>',
      lessLink: '<input type="button" class="read-more" value="' + I18n.t("portal.read_less") + '"/>'
    });
  },

  enableChildItemReadmore(parent) {
    var readMoreEle = parent.find('.bundle-item-description > .long');
    var imgsLoadedInItem = 0;
    parent.find('.bundle-item-description > .long img').on('load', function() {
      imgsLoadedInItem++;
      if(parent.find('.bundle-item-description > .long img').length === imgsLoadedInItem) {
        this.triggerReadMore(readMoreEle);
      }
    }.bind(this));
    this.triggerReadMore(readMoreEle);
  },

  enableRequestForSearch: function () {
    var autocomplete_container = document.querySelector('.request-for-search');

    var emailAutoComplete = new PowerSelect({
      el: autocomplete_container,
      autocomplete: true,
      ajax: {
        url: API_URLS.ticket.requesterSearch,
        data: function (t) { return { q: t } },
        method: 'GET'
      },
      templateData: function (data) {
        return data.results.map(function (requester) {
          return {
            text: '<b>' + requester.details + '</b><div>' + requester.email + '</div>',
            val: requester.email
          }
        });
      },
      inputName: 'requested_for',
      inputId: 'request-someone-input',
      inputClass: 'required email',
      placeholder: I18n.t('portal.tickets.email'),
      escapeMarkup: true,
      value: ''
    });

    var reqField = document.getElementById('request-someone-input');
    autocomplete_container.addEventListener('update', function () {
      reqField.value = emailAutoComplete.selectedOption.val;
    });
  },

  setRequestPage: function (additionalItems) {
    this.serviceData.name = unescapeHtml(this.serviceData.name);
    this.serviceData.short_description = unescapeHtml(this.serviceData.short_description);
    if(additionalItems && additionalItems.additional_items) {
      unescapeSpecificValues(additionalItems.additional_items, ['name'])
    }
    $(PAGE_MAIN).html(PAGES_TEMPLATES.service_request({
		breadcrumbs: this.generateBreadCrumbs(),
		service: this.serviceData,
		isBundle: this.serviceData.package,
		attachmentVisibility: this.serviceData.attachment_visibility,
		bundle: additionalItems && additionalItems.additional_items,
		loadMore: additionalItems && additionalItems.meta.total_pages > 1,
		isIframe: this.isIframe,
		freddyTraceId: getParams().trace_id,
		feedbackType: getParams().feedback_type,
		conversationId: getParams().conversation_id || null,
		allowAttachmentInBundleItems: this.allowAttachmentInBundleItems
	  }));

    document.title = I18n.t("portal.page_title.catalog_item", {
      portal_name: PORTAL.name,
      catalog_title: this.serviceData.name
    });

    this.togglePlaceRequest(this.serviceData['loaned?'], 'Loaner');
    this.postRender();
    if (this.serviceData && this.serviceData.fields.length == 0)
    {
      this.applyBusinessRules();
    }
  },

  generateBreadCrumbs: function(){
    var breadcrumbs = '';
    if (portal.page_type && portal.page_type === 'freshdesk'){
      breadcrumbs =  {
        list: [{
          url: PAGE_URLS.catalog_item_show+'?'+this.ctx.querystring,
          content: I18n.t('portal.request_service')
        },
        {
          url: this.ctx.pathname,
          content: this.serviceData.name,
          lastLink: true
        }]
      }
    } else{
      breadcrumbs = {
        list: [{
          url: PAGE_URLS.home,
          content: I18n.t('portal.home')
        },
        {
          url: PAGE_URLS.catalog_item_show,
          content: I18n.t('portal.request_service')
        },
        {
          url: PAGE_URLS.catalog_item_show + '?category_id=' + this.serviceData.category.id,
          content: unescapeHtml(this.serviceData.category.name)
        },
        {
          url: this.ctx.pathname,
          content: this.serviceData.name,
          lastLink: true
        }]
      }
    }
    if(this.isCategoryHierarchyAllowed) {
      breadcrumbs.list = breadcrumbs.list.filter(function(breadcrumb){
        return breadcrumb.url === PAGE_URLS.home || breadcrumb.url === PAGE_URLS.catalog_item_show || breadcrumb.lastLink === true
      })
    }
    return breadcrumbs;

  },

  constructAdditionalItemUrl: function () {
    var additionalItemUrl = API_URLS.catalog.show + '/' + this.ctx.params.catalogId + '/additional_items?per_page=' + this.PER_PAGE + '&page=' + this.pageLoad;
    if (this.isIframe){
      return additionalItemUrl+'&'+this.iframe_query;
    } else {
      return additionalItemUrl;
    }
  },

  toggleBundleItem: function (parent, element) {
    element.toggleClass('expand');
    parent.find('.expanded-state').toggleClass('hide');
    parent.find('.bundle-info').toggleClass('expanded');
    parent.toggleClass('expanded');
    parent.find('.bundle-item').attr('aria-expanded', parent.find('.bundle-info.expanded').length ? true : false);
    return Promise.resolve(1);
  },

  toggleAdditionalItem: function (id, element, parent) {
    var self = this;
    var bundleItemApi = API_URLS.catalog.show + '/' + id;
    if (this.isIframe){
      bundleItemApi += '?' + this.iframe_query;
    }
    if (this.additionalItemsMap[id]) {
      return this.toggleBundleItem(parent, element);
    }
    else {
      element.hide();
      parent.find('.bundle-item-loading').toggleClass('hide');
      return performServerCall({
        type: 'GET',
        url: bundleItemApi
      }, true)
        .then(function (response) {
          this.additionalItemsMap[id] = response;
          parent.find('.bundle-item-loading').toggleClass('hide');
          if(this.allowAttachmentInBundleItems && response.attachment_visibility) {
            var bundleItemId = 'bundle-item-attachment-' + response.id;
            var opts = { mandatory_attachment: response.attachment_mandatory, attachmentInputName: response.display_id + '~attachment_ids', attachmentItemId: response.display_id  };
            new FSAttachments(bundleItemId, ATTACHMENT_LIMIT, opts);
          }
          element.show();
          return this.getLocationDetails().then(function (locationOptions) {
            this.custom_opts['location_lf_options'] = locationOptions;
            this.custom_opts['catalog_id'] = response.display_id;
            this.custom_opts['container'] = '#' + parent.find('.fields').attr('id');
            this.custom_opts['is_shared_catalog'] = this.isSharedCatalog;
            this.custom_opts['buttons_visible'] = 7;
            this.custom_opts['formulaFieldContext'] = portalUtils.buildFormulaFieldContext(response.display_id, response, { module: 'SR', getSelector: this.getSRFormElementSelector });
            jQuery.each(response.fields, function (index, field) {
              if (this.isFieldHiddenForRequester(field)) return;
              PortalFormBuilder.init_cf(field, this.custom_opts, "");
            }.bind(this));

            this.fieldValidationDependencyMap[response.display_id] = expressionValidationUtil.getFieldsDependencyMapping(response.fields, function(field) {
              return self.getSRFormElementSelector(field.name, response.display_id);
            });
            return this.toggleBundleItem(parent, element)
              .then(function () {
                this.enableChildItemReadmore(parent);   
                // Apply business rules on individual bundle items
                if(window.serviceRequestBRFormValidator){
                  serviceRequestBRFormValidator.fields[id] = response.fields;
                  serviceRequestBRFormValidator.areAttachmentsMandatory[id] = response.attachment_mandatory;
                  serviceRequestBRFormValidator.createModuleObjects();
                  serviceRequestBRFormValidator.startValidatorWithContainer('#bundle-details-'+id);
                  serviceRequestBRFormValidator.executeBusinessRules(response.display_id+"");
                }
                
                return Promise.resolve(2);
              }.bind(this));
          }.bind(this));          
        }.bind(this));
    }
  },

  calculateTotalCost: function () {
    var totalCost = 0;
    $('.quantity-cost-container').find('.place-price').each(function (index, element) {
      totalCost += parseFloat(element.getAttribute('data-total'));
    });
    return totalCost.toFixed(2);
  },

  updateItemCost: function (inputNode, servicePrice, type) {
    if (type === this.QUANTITY_INCREASE || type === this.QUANTITY_DECREASE) {
      inputNode.value = inputNode && (type === this.QUANTITY_INCREASE ? (parseInt(inputNode.value) + 1) : (parseInt(inputNode.value) - 1));
    }
    if (inputNode && servicePrice) {
      var newCost = parseFloat(inputNode.value * parseFloat(servicePrice.attr('data-cost'))).toFixed(2);
      servicePrice.attr('data-total', newCost);

      // update quantity
      var id = $(inputNode).closest('.quantity-section').attr('data-id');
      if (this.serviceData.display_id == id) {
        this.serviceData.quantity = inputNode.value;
      } else {
        this.totalItems.forEach(function (item) {
          if (item.id == id) {
            item.quantity = inputNode.value;
          }
        });
      }

      this.updateTotalCost();
    }
  },

  attachEvents: function () {
    var self = this;
    var body = $('body');

    body.off('.service-request');
    body.on('click.service-request', '.place-request-btn', function () {
      var process = [];
      $('.bundle-item-check').each(function (index, element) {
        var actionElement = $(element).siblings('.bundle-item');
        var actionParent = actionElement.parent().parent();
        var bundleSection = actionElement.parent() && actionParent;
        var isChecked = $(element).is(':checked');
        var isExpanded = bundleSection.hasClass('expanded');

        if ((isChecked && !isExpanded) || (!isChecked && isExpanded)) {
          process.push(
            self.toggleAdditionalItem(actionElement.data('id'), actionElement.find('.bundle-expand'), actionParent)
              .then(function (mode) {
                if (mode === 2) {
                  return new Promise(function(resolve, reject){
                    var copyFromParent = function(){
                      /**
                       * Using setTimeout here, as copyValueFromAllParents finds all the autofillable
                         fields and updates them with the value from parent which might trigger BR.
                       * Wrapped the setTimeout with a new Promise as the promise should 
                         resolve after the setTimeout executes.
                      */
                      setTimeout(function(){
                        self.autoFillHelper.copyValueFromAllParents({ childEl: actionParent });
                        triggerFSEvent({
                          event: FSEVENTS.PAGEUPDATE,
                          element: bundleSection[0],
                          detail: {
                            ctx: self.ctx,
                            page: PAGE_NAME[self.ctx.routePath],
                            type: 'additionalItemFields',
                            data: self.additionalItemsMap[actionElement.data('id')]
                          }
                        });
                        resolve();
                      }, 0)
                    };
                
                    if(self.autoFillHelper){
                      copyFromParent()
                    }
                    else{
                      self.autoFillQueue.push(copyFromParent);
                    }
                  })
                }
              })
          );
        }
      });
      Promise.all(process).then(function () {
        var areFormAttachmentFieldsValid = true;
        //areAttachmentFieldsValid fn is defined in attachment-field.js used to validate the attachment fields
        if (typeof areAttachmentFieldsValid === 'function') { 
          areFormAttachmentFieldsValid = areAttachmentFieldsValid($('#service-item-request'), I18n.t("portal.validator.required"));
        }

        if ($('#service-item-request').valid() && areFormAttachmentFieldsValid) {
          self.processPlaceRequest();
          
          if(window.serviceRequestBRFormValidator){
            var el = $('#requester_email');
            self.fetchBRUserDetails(el.val(), el);
          }
      }
      }).then(function () {
        // place request if isIframe
        if (self.isIframe) {
          self.setRequestedItems($('.requested-items-detail'));
          $('#place-request-form').submit();
        }
      });
    });

    $('#place-request-attachments, [id^="bundle-item-attachment-"]').on('AttachmentLoad', function(event) {
      !CLOUD_INTEGRATIONS[event.detail.type] && self.togglePlaceRequest(true, 'Attachment');
    });

    $('#place-request-attachments, [id^="bundle-item-attachment-"]').on('AttachmentDone', function() {
      self.togglePlaceRequest(false, 'Attachment');
    });

    body.on('click.service-request', '.slider-increment', function (event) {
      var inputNode = $(this).siblings('input.quantity-value')[0];
      var servicePrice = $(this).parents('.quantity-section').find('.place-price');
      self.updateItemCost(inputNode, servicePrice, self.QUANTITY_INCREASE);
      if (parseInt(inputNode.value) > 1) {
        var siblingNode = $(this).siblings('.slider-decrement');
        siblingNode && siblingNode.removeAttr('disabled');
      }
    });

    body.on('click.service-request', '.slider-decrement', function (event) {
      var inputNode = $(this).siblings('input.quantity-value')[0];
      var servicePrice = $(this).parents('.quantity-section').find('.place-price');
      if (parseInt(inputNode.value) > 1) {
        self.updateItemCost(inputNode, servicePrice, self.QUANTITY_DECREASE);
        if (parseInt(inputNode.value) === 1) {
          $(this).attr('disabled', true);
        }
      }
    });

    body.on('click.service-request', '.load-more', function (event) {
      self.pageLoad += 1;
      performServerCall({
        url: self.constructAdditionalItemUrl(),
        type: "GET"
      })
        .then(function (data) {
          if (self.iFrameRequest.postErrMessage(data)){
            return false;
          }
          var firstIncludedElement, lastElement = $('.bundle-items-container .bundle-section').last();
          data.additional_items.forEach(function (item) {
            item['quantity'] = 1;
            self.totalItems.push(item);
            item.name = unescapeHtml(item.name);
            item.short_description = unescapeHtml(item.short_description);
          });
          lastElement.after(PARTIALS.bundle_items({
            bundle: data && data.additional_items,
            service: { display_id: self.ctx.params.catalogId },
            allowAttachmentInBundleItems: self.allowAttachmentInBundleItems
          }));
          var newAdditionalItems=[];
          
          var canLimitReq = self.canLimitReq(data.additional_items);
          data.additional_items.forEach(function (item) {
            if (!firstIncludedElement) {
              firstIncludedElement = $('.bundle-items-container').find('[data-id="' + item.display_id + '"]');
            }
            if (item.mandatory) {
              var mandatoryElement = $('.bundle-items-container').find('[data-id="' + item.display_id + '"]');
              var mandatroyParent = mandatoryElement.parent().parent();
              mandatoryElement.siblings('input.bundle-item-check').prop("checked", true).attr('disabled', true);
              var toggleChildItem = function(){
                return self.toggleAdditionalItem(item.display_id, mandatoryElement.find('.bundle-expand'), mandatroyParent)
                .then(function (mode) {
                  if (mode === 2) {
                    self.autoFillValueFromParent(mandatroyParent, item.display_id);
                  }
                })
              };

              if(canLimitReq){
                newAdditionalItems.push(toggleChildItem)
              }
              else{
                newAdditionalItems.push(toggleChildItem())
              }
            }
          });
          canLimitReq && self.reqLimitter.pushMultipleTasks(newAdditionalItems);
          firstIncludedElement && firstIncludedElement.focus();
          $('.mandatory-error').html('').addClass('hide');
          if (data.meta.total_pages === data.meta.current_page) {
            $('.load-more').remove();
          }
          new FSAccordian('.bundle-items-container');

          if(window.serviceRequestBRFormValidator) {
            var brValidator = window.serviceRequestBRFormValidator;
            var parentId = String(self.ctx.params.catalogId);

            if (data.additional_items.length) {
              jQuery.each(data.additional_items, jQuery.proxy(function(i, item) {
                var bundleItemName = "bundleitem_" + item.id;

                brValidator.fieldStates[parentId][bundleItemName] = {
                    "mandatory": item.mandatory,
                    "editable": true,
                    "visible": true
                };

                brValidator.fields[parentId].push({
                  "name": bundleItemName,
                  "required": item.mandatory,
                  "editable": true,
                  "field_options": {
                    'requester_can_edit': 'true'
                  }
                });

                if (item.mandatory) {
                  brValidator.mandatedBundleItems = brValidator.mandatedBundleItems || [];
                  brValidator.mandatedBundleItems.push(item.id);
                }
              }, this));
            }

            brValidator.executeBusinessRules(parentId);
          }
        });
    });

    body.on('change.service-request', '#request-someone', function () {
      $('.input-container').toggleClass('hide');
    });

    body.on('blur.service-request', '.quantity-value', function () {
      var inputNode = $(this);
      var inputValue = inputNode.val();
      var siblingNode = $(this).siblings('.slider-decrement');
      if (!(this.checkValidity() && parseInt(inputValue) > 0 && parseInt(inputValue) <= self.QTY_MAX)) {
        inputNode.val('1');
      }
      self.updateItemCost(inputNode[0], inputNode.parents('.quantity-section').find('.place-price'));
      if (parseInt(inputNode.val()) > 1) {
        siblingNode && siblingNode.removeAttr('disabled');
      }
      if (parseInt(inputNode.val()) === 1) {
        siblingNode && siblingNode.attr('disabled', true);
      }
    });

    body.on('click.service-request', '.remove-item-btn', function (e) {
      if (!$(this).attr('aria-disabled')) {
        var parent = $(this).parent() && $(this).parent().parent();
        var removeId = parent.data('id');
        var bundleNode = $('.bundle-items-container').find('[data-id="' + removeId + '"]');
        parent.remove && parent.remove();
        bundleNode.siblings('input.bundle-item-check').prop("checked", false);
        if(self.isIframe) self.setRequestedItemsCount(false);
        self.toggleAdditionalItem(removeId, bundleNode.find('.bundle-expand'), bundleNode.parent().parent())
          .then(function () {
            self.updateTotalCost();
          });
      }
      e.preventDefault();
    });

    body.on('click.service-request', '.bundle-item', function (event) {
      var parent = $(this).parent().parent();
      var itemId = $(this).data('id');
      self.toggleAdditionalItem(itemId, $(this).find('.bundle-expand'), parent)
        .then(function (mode) {
          if (mode === 2) {
            var copyFromParent = function(){
              /**
               * Using setTimeout here, as copyValueFromAllParents finds all the autofillable
                 fields and updates them with the value from parent which might trigger BR.
              */
              setTimeout(function(){
                self.autoFillHelper.copyValueFromAllParents({ childEl: parent });
                triggerFSEvent({
                  element: parent[0],
                  event: FSEVENTS.PAGEUPDATE,
                  detail: {
                    ctx: self.ctx,
                    page: PAGE_NAME[self.ctx.routePath],
                    type: 'additionalItemFields',
                    data: self.additionalItemsMap[itemId]
                  }
                });
              }, 0)
            };
        
            if(self.autoFillHelper){
              copyFromParent();
            }
            else{
              self.autoFillQueue.push(copyFromParent);
            }
          }
        });
      event.preventDefault();
    });

    body.on('click.service-request', '.bundle-item-check', function (event) {
      var elementId = $(this).siblings('.bundle-item').data('id');
      var container = $(this).parents('.bundle-section');
      container.find('.item-name').attr('name', 'requested_item_values[' + elementId + '][item_id]');
      container.find('.item-selector').attr('name', 'requested_item_values[' + elementId + '][selected]');
      event.stopPropagation();
      self.totalItems.forEach(function (item) {
        if (item.id == elementId) item.quantity = 1;
      });
      if(self.isIframe) {
        self.setRequestedItemsCount(event.target.checked);
        self.setRequestedItems($('.requested-items-detail'));
        $('.total-price').html(PORTAL.currency + ' ' + self.calculateTotalCost());
      }
    });

    body.on('submit.service-request', '#place-request-form', function (event) {
      if ($(this).valid()) {
        // verify and apply business rules with quantity, requester, request-for conditions
        if(window.serviceRequestBRFormValidator){
          serviceRequestBRFormValidator.executeBusinessRules(self.serviceData.display_id+"");
          if (serviceRequestBRFormValidator.verifyRulesOnSubmit(event, serviceRequestBRFormValidator)) {
            event.preventDefault();
            return false;
          }
          var isValidForm = $('#service-item-request').valid();
          if(!isValidForm || $('.bundle-item-loading:visible').length !== 0){
            SideModal.close();
            event.preventDefault();
            return false;
          }
        }
        var serviceForm, placeOrderArray, confirmRequest = $('#confirm-request');
        $('.bundle-section:not(.expanded)').each(function (index, el) {
          $(el).find('.bundle-item-description, .bundle-fields').empty();
          $(el).find('.item-selector, .item-name').removeAttr('name');
          delete self.additionalItemsMap[$(el).find('.bundle-item').data('id')];
        });
        var requestedFor = $('#request-someone-input');
        if (!(requestedFor.val().length) || !$('#request-someone.checkbox').prop('checked')) {
          requestedFor.val($('#requester_email').val());
        }
        serviceForm = $('#service-item-request').find(':not(select[multiple])').serializeArray();
        serviceForm = $.grep(serviceForm, function(obj) {
          return obj.name.indexOf('lookup-field-') !== 0;
        });
        // Filter out formula fields - they are computed values, not user input
        serviceForm = $.grep(serviceForm, function(obj) {
          return !$('[name="' + obj.name + '"]').attr('data-formula');
        });
        placeOrderArray = $(this).serializeArray();
        
        // get checkbox values separately as true/false instead of on/off
        serviceForm.forEach(function(keyValPair) {
          if($('[name="' + keyValPair.name + '"]').attr('type') === 'checkbox') {
            keyValPair.value = $('[name="' + keyValPair.name + '"]').prop('checked');
          }
        })

        // get multiselect values from powerselect separately
        $('#service-item-request select[multiple]').each(function(){
          serviceForm.push({
                      'name': jQuery(this).attr('name'),
                      'value': jQuery(this).powerselect('value')
                    });
        });

        // to skip validation for BR non-mandated Bundle items in backend
        if(window.serviceRequestBRFormValidator){
          var bundleIds = serviceRequestBRFormValidator.mandatedBundleItems,
              BRnonMandatedBundleIds = [];
          for(var i = 0; i < bundleIds.length; i++){
            if(!jQuery('.bundle-section input.item-name[value="'+bundleIds[i]+'"]').closest('.bundle-section').hasClass('validation_mandatory')){
              BRnonMandatedBundleIds.push(bundleIds[i]);
            }
          }
          serviceForm.push({
            'name': 'br_non_mandated_bundle_ids',
            'value': BRnonMandatedBundleIds.join()
          });

          // add br validation excludes token
          var excludesToken = serviceRequestBRFormValidator.getBRValidationExcludesToken();
          if(excludesToken) {
            serviceForm.push({
              'name': 'br_validation_excludes',
              'value': excludesToken
            });
          }
        }

        serviceForm = serviceForm.concat(placeOrderArray);
        var postUrl = API_URLS.catalog.show + '/' + self.serviceData.display_id + '/service_request';
        if (self.isIframe) {
          postUrl += '?' + self.iframe_query;
          serviceForm.push({name: "fd_ticket_id", value: portal.fd_ticket_id});
        }
        confirmRequest.attr('disabled', true);
        if(self.isRequestSubmitting) {
          return;
        }
        self.isRequestSubmitting = true;
        performServerCall({
          url: postUrl,
          type: 'POST',
          data: serviceForm,
          cache: false
        })
          .then(function (data) {
            self.isRequestSubmitting = false;
            if (data.id && !self.isIframe) {
              $('#side-modal-close').trigger('click');
              $('#wormhole').html('');
              page(PAGE_URLS.ticket_show + data.id);
            }else if (self.isIframe){
              var response = jQuery.extend({'action': 'create'}, data);
              if (self.iFrameRequest.postSuccessMessage(response)){
                return false;
              }
            }
            confirmRequest.removeAttr('disabled');
          })
          .catch(function (error) {
            self.isRequestSubmitting = false;
            var errorObj = error.responseJSON && error.responseJSON.error;

            var hasInlineErrors = expressionValidationUtil.handleSiInlineErrors({
              catalogId: self.ctx.params.catalogId,
              formElement: $('#service-item-request'),
              errors: errorObj && errorObj.validation,
              closeSideModal: true,
              formElementSelector: self.getSRFormElementSelector
            });

            if(hasInlineErrors) {
              expressionValidationUtil.registerFormChangeEvent($('#service-item-request'), expressionValidationUtil.getSIDependentFields.bind(self));
              // incase of inline errors don't show the toastr
              return;
            }
            if (self.isIframe){
              if (errorObj == undefined && error.responseJSON && error.responseJSON.fd_ticket_id){
                errorObj = {duplicate_entity: true}
              }
              var errResp = jQuery.extend({'action': 'create'}, errorObj);
              if (self.iFrameRequest.postErrMessage(errResp)){
                return false;
              }
            }else{
              if (error.status === 422 && errorObj) {
              if (errorObj.business_rules && errorObj.business_rules.length) {
                $('#side-modal-close').trigger('click');
                new FSToastr({
                  message: errorObj.business_rules[0],
                  type: "error"
                }, true);
              } else if(errorObj.req_items && errorObj.req_items.length) {
                $('#side-modal-close').trigger('click');
                new FSToastr({
                  message: errorObj.req_items,
                  type: "error"
                }, true);
              } else if(errorObj.requested_for && errorObj.requested_for.length) {
                $('#side-modal-close').trigger('click');
                new FSToastr({
                  message: I18n.t('portal.message.support_portal_invalid_contact'),
                  type: "error"
                }, true);
              } else {
                if (errorObj.base && errorObj.base.length) {
                  $('.mandatory-error').html(errorObj.base[0]).removeClass('hide');
                  // Have settimeout here as sidebar takes some time to close. So will inform screen reader
                  // about mandatory errors if any.
                  setTimeout(function () {
                    $('.load-more').focus();
                  }, 300);
                }
                $('#side-modal-close').trigger('click');
                var error_message_obj = errorObj.requester || errorObj.mandatory || errorObj.validation
                if (error_message_obj && error_message_obj.length) {
                  new FSToastr({
                    message: error_message_obj[0],
                    type: "error"
                  }, true);
                }
              }
            }
            if(errorObj.requester) {
              $('#side-modal-close').trigger('click');
              new FSToastr({
                message: errorObj.requester,
                type: "error"
              }, true);
            }
            }
            confirmRequest.removeAttr('disabled');
          });
      }
      event.preventDefault();
    });

    body.on('click.service-request', '.view-detail', function (event) {
      event.preventDefault();
      var showDetail = !($(this).attr('aria-expanded') === 'true'),
          detailContainer = $('.requested-items-detail');
      $(this).attr('aria-expanded', showDetail);
      if (showDetail) self.setRequestedItems(detailContainer);
      detailContainer.toggleClass('open');
    });
  },

  processPlaceRequest: function () {
    var items = !this.isIframe ? this.setBundleData() : [];

    unescapeSpecificValues(items, ['name']);

    var isTotalShown = items.some(function(item) {
      return item.cost;
    });
    var newData = {
      data: {
        items: items,
        email: USER_INFO.email,
        displayId: this.serviceData.display_id,
        isSearchEnabled: FEATURES.requester_search,
        isTotalShown: isTotalShown
      },
      template: PARTIALS.place_request,
      skipCloseCheck: true
    };
    if (!SideModal) {
      if (document.activeElement !== document.body) {
        newData.trigger = document.activeElement;
      }
      new SideModalActions(newData);
    }
    else {
      SideModal.updateSideModal(newData);
    }
    this.isIframe && $('#wormhole').hide();
    $('#place-request-form').validate(this.validateOptions);
    new requesterFieldBuilder({
      container: $('.requester-field-section'),
      feed_json: {
        field_options: {
          portalcc: this.serviceData['cc_enabled?'],
          portalcc_to: this.serviceData['cc_only_company?'] ? 'company' : 'all'
        },
        label: I18n.t('portal.catalog_item.requester')
      },
      reqInputId: 'requester_email',
      reqInputClass: 'required email',
      reqInputName: 'requester_email',
      reqNameInputName: 'cc_emails'
    });
    if (FEATURES.requester_search) {
      var requestedLookup = new ExtRequestedForLookup();
      requestedLookup.enableRequestForLookupSearch(this);
      if ((this.serviceData.requested_for.conditions !== undefined && JSON.parse(this.serviceData.requested_for.conditions).length !== 0) || (this.serviceData.requested_for && this.serviceData.requested_for.api_config && Object.keys(this.serviceData.requested_for.api_config).length !== 0)){
        jQuery(document).on('blur', '.request-for-search', function(e){
          var requested_for_val = jQuery(this).attr('data-field-value'),
              requestedForInput = jQuery(this).find(':input#request-someone-input');
          if (requested_for_val == '' || requested_for_val == undefined || requested_for_val !== requestedForInput.val() ){
            requestedForInput.val('');
          }
        });
      }
      $('.req-search, .request-for-search')
        .off('change update')
        .on('change update', function () {
          $(this).find('input[type="text"]').valid();
      });
    }
    $('#request-someone-input').attr('aria-describedby', 'request-someone-input-error');
    // Here setTimeout is used for preventing screen reader reading entire content
    // when side pane is opened.
    !this.isIframe && setTimeout(function () {
      $('#place-request-header').focus();
    }, 300);
  },

  setBundleData: function() {
    var bundleData = [];
    $('.bundle-item-check:checked').each(function (index, element) {
      bundleData.push(this.totalItems.filter(function (item) {
        return $(element).siblings('.bundle-item').data('id') === item.display_id;
      })[0]);
    }.bind(this));
    this.serviceData.mandatory = true;
    bundleData.unshift(this.serviceData);
    return bundleData;
  },

  setRequestedItemsCount: function(increment) {
      var countEl = $('.total-count');
      countEl.text(parseInt(countEl.text()) + (increment ? 1 : -1));
  },

  setRequestedItems: function(el, updateCount) {
    el.html(PARTIALS.requested_items({
      items: this.setBundleData()
    }));
  },

  updateTotalCost: function() {
    var totalPrice = PORTAL.currency + ' ' + this.calculateTotalCost();
    $('#items-total-value').html(totalPrice);
    this.isIframe && $('.total-price').html(totalPrice);
  },

  closeRequestForSearch: function(ui){
    ui.setInactive();
    if(ui.config.closeOnSelect) {
      ui.closeOptionContainer();
      ui.searchTextbox.blur();
    }
  },

  applyBusinessRules: function(){
    if(FEATURES.business_rules){
      $LAB.script(BUSINESS_RULES_CDN).wait($.proxy(function(){
        var path = API_URLS.business_rules.service_request+this.serviceData.id+'&form_type=new_form';
        if (this.isIframe){
          path = path+'&'+this.iframe_query;
        }
        performServerCall({
          url: path,
          type: 'GET',
          dataType: 'json',
        }, true).then(function(data){
          if(data.business_rules.length){
            var config = {
                          formSelector: '#service-item-request', 
                          submitSelector: '.place-request-btn',
                          placeRequestFormSelector: '#place-request-form',
                          itemCosts: data.items_data.costs,
                          deliveryTimes: data.items_data.delivery_times,
                          displayIds: data.items_data.display_ids,
                          formItemId: this.serviceData.display_id,
                          form_type: 'new_form',
                          areAttachmentsMandatory: { [this.serviceData.display_id]: this.serviceData.attachment_mandatory}
                        },
                srFields = {},
                mandatedBundleItems = [],
                bundleID,
                bundleDisplayID,
                serviceRequestBRFormValidator,
                locationLFOptions = [];
            
            srFields[this.ctx.params.catalogId] = this.serviceData.fields;

            if(this.totalItems.length){
              jQuery.each(this.totalItems, jQuery.proxy(function(i, obj){
                srFields[this.ctx.params.catalogId].push({
                  'name': 'bundleitem_'+obj.id,
                  'required': obj.mandatory,
                  'editable': true,
                  'field_options': {
                    'requester_can_edit': 'true'
                  }
                });

                obj.mandatory && mandatedBundleItems.push(obj.id);
              }, this));
            }

            if (this.custom_opts['location_lf_options'] || [].length) {
              locationLFOptions = frameLocationLFOptions(this.custom_opts['location_lf_options'], []);
            }

            config['isSrEditFeature'] = true;

            // update lookup-Locations choices
            function updateLocationLFOptions(fields) {
              fields.forEach(function(field) {
                if (field.field_options) {
                  if (field.field_options.data_source === "1" && !field.choices.length) {
                    // location field
                    field.choices = locationLFOptions;
                  } else if (field.field_options.isSection === "true") {
                    // nested section
                    updateLocationLFOptions(field.fields);
                  }
                }
              });
            }

            updateLocationLFOptions(srFields[this.ctx.params.catalogId]);

            serviceRequestBRFormValidator = new ServiceRequestBusinessRules(data.business_rules, srFields, data.user, config);
            serviceRequestBRFormValidator.init();
            serviceRequestBRFormValidator.mandatedBundleItems = mandatedBundleItems;

            // Apply business rules on mandated bundle items on load
            for(var i = 0; i < mandatedBundleItems.length; i++){
                bundleID = mandatedBundleItems[i];
                bundleDisplayID = data.items_data.display_ids[bundleID];
                if(this.additionalItemsMap[bundleDisplayID]){
                  serviceRequestBRFormValidator.fields[bundleDisplayID] = this.additionalItemsMap[bundleDisplayID].fields;
                  serviceRequestBRFormValidator.areAttachmentsMandatory[bundleDisplayID] = this.additionalItemsMap[bundleDisplayID].attachment_mandatory;
                  serviceRequestBRFormValidator.createModuleObjects();
                  serviceRequestBRFormValidator.startValidatorWithContainer('#bundle-details-'+bundleDisplayID);
                  serviceRequestBRFormValidator.executeBusinessRules(bundleDisplayID+"");
                }
            }

            window.serviceRequestBRFormValidator = serviceRequestBRFormValidator;
            this.handleReqFieldForBR();
          }

        }.bind(this));

      },this));
    }
  },

  // requester, request-for fields for BR
  handleReqFieldForBR: function(){
    $(document)
      .off("blur.SR_BUSINESS_RULES_USER")
      .on("blur.SR_BUSINESS_RULES_USER", "#request-someone-input, #requester_email", $.proxy(function(event){
        var element = $(event.target);
        var userEmail = element.val();

        // matching email in formatted email strings like "User Name <user.email@email.com>" 
        var parsedEmail = userEmail.match(/<(.*)>/);
        if (parsedEmail) userEmail = parsedEmail[1];

        this.fetchBRUserDetails(userEmail, element);
    }, this));
  },

  initializeSensitiveBrConditions: function(brFormValidator, evaluateOnMap) {
    if (typeof this.sensitiveBrConditions === 'undefined') {
      this.sensitiveBrConditions = { requester: {}, requested_for: {} };
      brFormValidator.businessRules.forEach(function(rule) {
        var conditions = rule.condition_data.all || rule.condition_data.any || [];
        Object.values(evaluateOnMap).forEach(function(evaluateOn) {
          if (conditions.some(function(condition) { return condition.evaluate_on === evaluateOn; })) {
            this.sensitiveBrConditions[evaluateOn][rule.id] = true;
          }
        }, this);
      }, this);
    }
  },

  resetBrConditionsState: function(brFieldState, brFormValidator) {
    if (brFieldState) {
      brFieldState['current'] = null;
      brFormValidator.executeBusinessRules();
    }
  },

  evaluateUserBrData: function(userEmail, fieldName, brFieldState, brFormValidator) {
    var data = {
      user_email: userEmail,
      br_ids: Object.keys(this.sensitiveBrConditions[fieldName]).join(','),
      evaluate_on: fieldName
    };

    performServerCall({
      type: 'POST',
      url: API_URLS.business_rules.users,
      data: data
    }).then(function(brUserData) {
      if (brUserData) {
        brFieldState[userEmail] = brUserData;
      }
    }).catch(function(err) {
      console.error('Error fetching data:', err);
    }).finally(function() {
      brFieldState['current'] = userEmail;
      brFormValidator.executeBusinessRules();
    });
  },

  fetchBRUserDetails: function(userEmail, element) {
    var evaluateOnMap = { requester_email: 'requester', requested_for: 'requested_for' };
    var fieldName = evaluateOnMap[element.attr("name")];
    var brFormValidator = window.serviceRequestBRFormValidator;
    var brFieldState = brFormValidator.sensitiveBrConditionsState[fieldName];

    if (!userEmail || !element.valid()) {
      brFieldState['current'] = null;
      brFormValidator.executeBusinessRules();
      return;
    }

    this.initializeSensitiveBrConditions(brFormValidator, evaluateOnMap);

    if (!Object.keys(this.sensitiveBrConditions[fieldName]).length) return;

    if (!brFieldState[userEmail]) {
      this.evaluateUserBrData(userEmail, fieldName, brFieldState, brFormValidator);
    } else {
      brFieldState['current'] = userEmail;
      brFormValidator.executeBusinessRules();
    }
  },
  initAutoFillHelper: function(){
    this.autoFillHelper = new ParentChildAutoFillHelper({
      parentContainerEl: $("#item-fields"),
      childContainerEl: $(".bundle-items-container"),
      autoFillTriggerParent: $("#item-fields .custom-field"),
      module: 'service-catalog'
    });

    while(this.autoFillQueue.length){
      var autoFillItem = this.autoFillQueue[0];
      this.autoFillQueue = this.autoFillQueue.slice(1);
      autoFillItem();
    }
  },
  autoFillValueFromParent: function(mandatroyParent, itemDisplayId){
    var self = this;
    var copyFromParent = function(){
     self.autoFillHelper.copyValueFromAllParents({ childEl: mandatroyParent });
     triggerFSEvent({
       event: FSEVENTS.PAGEUPDATE,
       element: mandatroyParent[0],
       detail: {
         ctx: self.ctx,
         page: PAGE_NAME[self.ctx.routePath],
         type: 'additionalItemFields',
         data: self.additionalItemsMap[itemDisplayId]
       }
     });
    };

    if(self.autoFillHelper){
      copyFromParent();
    }
    else{
      self.autoFillQueue.push(copyFromParent);
    }
  },
  canLimitReq: function(additionalItems){
    var canLimit = false;
    var isLimitBundleReqEnabled = TEMP_FLAGS.limit_bundle_requests_enabled;
    if(isLimitBundleReqEnabled && additionalItems && additionalItems.length){
      var mandatedItemsCount = additionalItems.reduce(function(acc, item){
        item.mandatory && acc++;
        return acc;
      }, 0)

      canLimit = mandatedItemsCount > this.MAX_ITEMS_WITHOUT_REQ_LIMIT;
    }
    return canLimit;
  }
};

function serviceRequest(ctx) {

  // Sanitize catalogId here: page.js calls match() before each route callback,
  // so middleware-sanitized params get overwritten. Doing it here ensures the
  // value is correct before ServiceRequestCatalog uses ctx.
  if (ctx.params && ctx.params.catalogId) {
    var sanitizedId = parseInt(ctx.params.catalogId, 10);
    if (!isNaN(sanitizedId)) {
      ctx.params.catalogId = sanitizedId.toString();
    }
  }

  if (!PORTAL.logged_in || !FEATURES.service_catalog) {
    page.redirect(PAGE_URLS.login);
    return false
  }
  else {
    new ServiceRequestCatalog(ctx);
  }
}

function clearBusinessRules(ctx, next){
  window.serviceRequestBRFormValidator = null;
  next();
}
