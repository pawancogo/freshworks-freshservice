var journeysList = function(ctx) {
  this.JOURNEY_TYPES = {
    ALL: -1
  };
  this.api_base_url = API_URLS.journey_configs.list;
  var params = getParams(ctx.path);
  
  this.init = function() {
    setPageName(ctx);
    document.getElementsByTagName('html')[0].scrollTop = 0;

    if (!window.journeyConfigsListRendered) {
      window.journeyConfigsListRendered = true;
      $(PAGE_MAIN).html(PARTIALS.journey_list_loader());
    }

    // Initialize bulk upload component with modal-only progress
    if (PORTAL.has_initiate_journey_access) {
      this.bulkUploadComponent = new BulkUploadJourneyRequests();
    }

    this.render();
  };
  
  this.render = function() {
    var queryParams = new URLSearchParams(ctx.querystring);
    var selectedJourneyType = queryParams.get('journey_type_id');

    if(selectedJourneyType && parseInt(selectedJourneyType)) {
      this.journeyConfigsListUrl = this.api_base_url + "?journey_type_id="+selectedJourneyType;
      this.journey_type_id = parseInt(selectedJourneyType);
    }
    else{
      this.journeyConfigsListUrl = this.api_base_url;
      this.journey_type_id = this.JOURNEY_TYPES.ALL;
    }

    var apiConfig = {
      url: this.journeyConfigsListUrl,
      type : "GET",
      getPageData: true,
      headers: {
        'Accept-Language': I18n.locale
      }
    };
    $("#journey-configs-list-items").addClass("loading");
    performServerCall(apiConfig).then(this.postRender.bind(this));
  };

  this.postRender = function(response) {
    this.data = response;

    this.data.response_data.journey_types.unshift({id: this.JOURNEY_TYPES.ALL, journeyTypeId: this.JOURNEY_TYPES.ALL, journeyTypeName: I18n.t('portal.catalog.all_journeys')});
    var pageConfig = {
      breadcrumbs: {
        list: [{
          url: PAGE_URLS.home,
          content: I18n.t('portal.home')
        },
        {
          url: ctx.pathname,
          content: I18n.t('portal.journey_configs'),
          lastLink: true
        }]
      },
      hasJourneyInitiateAccess: PORTAL.has_initiate_journey_access,
      responseData: this.data.response_data,
      selectedJourneyType: this.journey_type_id || this.JOURNEY_TYPES.ALL
    };
    $(PAGE_MAIN).html(PAGES_TEMPLATES.journeys_list(pageConfig));
    $("#journey-configs-list-items").removeClass("loading");

    if (this.data.response_data.journey_configs.length === 0) {
      $("#journey-configs-list-items").addClass("no-result");
    } else {
      $("#journey-configs-list-items").removeClass("no-result");
    }

    var journeyTypeSelect = $('#journey-types-list-select');
    journeyTypeSelect.val(this.journey_type_id || this.JOURNEY_TYPES.ALL);
    var _journeyTypeList = this;
    journeyTypeSelect.on('change', function () {
      _journeyTypeList.processJourneyTypeChange($(this).val());
    });
    $("#config-title").focus();
    $("#list-type").text($("#journey-types-list li.active a").text());

    new Sticky("#journey-types", {bottomStickyScroll: true});

    if (this.data.response_data.journey_configs.length) {
      this.initiatePageless();
    }

    jQuery(window).scroll(function() {
      if (jQuery(this).scrollTop() > jQuery('#message-banner').height()){  
        jQuery('#header-main').addClass("sticky");
      }
      else{
        jQuery('#header-main').removeClass("sticky");
      }
    });

    setTimeout(function() {
      var activeItem = document.querySelector("#journey-types-list li.active");
      if (activeItem) {
        activeItem.scrollIntoView({ behavior: "smooth", block: "nearest" });
      }
    }, 100);

    // Initialize bulk upload action after rendering
    this.initBulkUploadAction();
  };

  this.initBulkUploadAction = function() {
    // Initialize the bulk upload component
    if (this.bulkUploadComponent) {
      this.bulkUploadComponent.init();
    }
  };

  this.initiatePageless = function(){
    var pagelessConfig = {
      container: document.getElementById("list-items"),
      scrollContainer: document,
      ajaxURL: this.journeyConfigsListUrl,
      ajaxHeaders: {
        'Accept-Language': I18n.locale
      },
      templateName: "journey_configs",
      resultKey: "response_data",
      meta: this.data.response_data.meta,
      templateParams: {
        selectedJourneyType: this.journey_type_id || this.JOURNEY_TYPES.ALL
      }
    };
    this.pageLessObj = new FsPageless(pagelessConfig);
  };

  this.processJourneyTypeChange = function(value) {
    $("#journey-configs-list-items").addClass("loading");
    
    var url = PAGE_URLS.journey_config_show + ((value == this.JOURNEY_TYPES.ALL) ? '' : ('?journey_type_id=' + value));
    page.redirect(url);
  };
  
  if(hasAccess(ctx)) {
    if (!PORTAL.has_initiate_journey_access) {
      page.redirect(PAGE_URLS.home);
      return false;
    }
    this.init();
  }
}
  
function clearJourneysList(ctx, next){
  if (ctx.page.prevContext.pathname !== ctx.routePath) {
    window.journeyConfigsListRendered = null;
  }
  next();
}
