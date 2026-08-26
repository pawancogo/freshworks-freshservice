var journeyRequestsList = function(ctx) {

  var JOURNEY_REQUESTS_FILTER = [
    {
      id: 'in_progress'
    }, {
      id: 'past'
    }
  ];

  var JOURNEY_LIST_QUERY = {
    in_progress: [{
      value: ["0", "1"],
      condition: "status",
      operator: "is_in",
      type: "default"
    }],
    past: [{
      value: ["2", "3", "4", "5", "6", "7", "8"],
      condition: "status",
      operator: "is_in",
      type: "default"
    }]
  };

  var params = getParams(ctx.path);
  var currFilter = params.wf_filter || 'in_progress';
  
  this.init = function() {
    setPageName(ctx);
    document.title = I18n.t('portal.journey.' + currFilter) + " : " + PORTAL.name;
    document.getElementsByTagName('html')[0].scrollTop = 0;
  
    this.journeyRequestsParams = {
      wf_filter: currFilter,
      query_hash: encodeURIComponent(JSON.stringify(JOURNEY_LIST_QUERY[currFilter])),
    };
    
    JOURNEY_REQUESTS_FILTER.forEach(function(item) {
      item.selected = false;
      item.text = I18n.t('portal.journey.' + item.id);
      if(item.id === currFilter)
        item.selected = true
    });
  
    PAGINATE_CALLBACKS["journey_requests.list"] = this.renderFilters.bind(this);
    this.render();

    // show bulk upload progress / cta only when user has initiate journey access
    if (PORTAL.has_initiate_journey_access) {
      // Initialize the bulk upload component with list view progress enabled
      this.bulkUploadComponent = new BulkUploadJourneyRequests({
        showListViewProgress: true
      });
    }
  };

  this.render = function() {
    var render_data = {
      breadcrumbs: {
        list: [{
          url: PAGE_URLS.home,
          content: I18n.t('portal.home')
        },
        {
          url: ctx.pathname,
          content: I18n.t('portal.common.journey_requests'),
          lastLink: true
        }]
      },
      filterOptions : JOURNEY_REQUESTS_FILTER,
      journey_requests_params: this.journeyRequestsParams,
      currentFilter: currFilter,
      hasJourneyInitiateAccess: PORTAL.has_initiate_journey_access
    };
  
    $(PAGE_MAIN).html(PAGES_TEMPLATES.journey_requests_list(render_data));

    triggerFSEvent({
      event: FSEVENTS.PAGEUPDATE,
      detail: {
        ctx: ctx,
        page: PAGE_NAME[ctx.routePath]
      }
    });
  
    this.afterRender();
  };
  
  this.renderFilters = function(data) {
    if(!this.journeySortRendered) {
      document.querySelector("#sec-journey-requests-list .page-header .page-header-filters").innerHTML = PARTIALS.journey_requests_filter({
        filterOptions: JOURNEY_REQUESTS_FILTER,
        hasJourneyInitiateAccess: PORTAL.has_initiate_journey_access
      });
      new AppMenuActions('#journey-requests-filter', this.onFilter.bind(this));
      this.initBulkUploadAction();
      this.journeySortRendered = true;
    }
  };
  
  this.afterRender = function() {
    new AppMenuActions('#journey-requests-filter', this.onFilter.bind(this));
    $(window.retainFocusOn || '#journey-requests-filter').focus();
    window.retainFocusOn = null;
    this.initBulkUploadAction();
  };

  this.initBulkUploadAction = function() {
    // Initialize the bulk upload component
    if (this.bulkUploadComponent) {
      this.bulkUploadComponent.init();
    }
  };

  this.onFilter = function(ev) {
    var params = Object.assign({}, this.journeyRequestsParams);
    params.page = 1;
    params.wf_filter = ev.target.id;
    delete params.query_hash
  
    page.show(PAGE_URLS.journey_requests + '?' + getQueryString(params));
  };
  
  if (hasAccess(ctx) && (PORTAL.has_initiate_journey_access || PORTAL.has_journey_requests)) {
    this.init();
  } else {
    page.redirect(PAGE_URLS.home);
  }
}
  
function clearjourneyRequestsList(ctx, next){
  PAGINATE_CALLBACKS["journey_requests.list"] = null;
  next();
}
