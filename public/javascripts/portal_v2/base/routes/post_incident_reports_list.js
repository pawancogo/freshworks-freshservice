function postIncidentReportsList(ctx) {

  if (!(this instanceof postIncidentReportsList)) {
    return new postIncidentReportsList(ctx);
  }

  setPageName(ctx);

  this.ctx = ctx;
  this.PIR_FILTER = null;
  this.PIR_SORT = null;
  this.PIR_SORT_BY = null;
  this.pirParams = null;
  this.pirSortRendered = false;
  this.pirWorkspaces = null;

  if (hasAccess(ctx)) {
    this.init();
  }
}

postIncidentReportsList.prototype = {
  constructor: postIncidentReportsList,

  init: function() {
    this.initializeFilterOptions();
    this.initializeSortOptions();
    this.parseUrlParams();
    this.initializeCurrentState();
    this.setPageTitle();
    this.scrollToTop();
    this.setupPaginationCallback();
    this.render();
  },

  initializeFilterOptions: function() {
    var defaultFilter = USER_INFO && !USER_INFO.is_agent ? 'pirs_shared_with_me' : 'all';
    
    this.PIR_FILTER = [
      {
        id: 'pirs_shared_with_me'
      }
    ];
    
    if (USER_INFO && USER_INFO.is_agent) {
      this.PIR_FILTER.unshift({
        id: 'all'
      });
    }

    this.defaultFilter = defaultFilter;
  },

  initializeSortOptions: function() {
    this.PIR_SORT = {
      group: I18n.t('portal.tickets.time_period'),
      content: [
        {
          text: I18n.t('portal.date_created'),
          id: 'created_at',
          selected: true,
          customClass: 'order'
        },
        {
          text: I18n.t('portal.last_modified'),
          id: 'updated_at',
          customClass: 'order'
        },
        {
          text: I18n.t('portal.subject'),
          id: 'subject',
          customClass: 'order'
        }
      ]
    };

    this.PIR_SORT_BY = {
      group: I18n.t('portal.tickets.order'),
      content: [
        {
          id: 'asc',
          customClass: 'seperator-above'
        },
        {
          id: 'desc',
          selected: true
        }
      ]
    };
  },

  parseUrlParams: function() {
    var params = getParams(this.ctx.path);
    this.currFilter = params.filter || this.defaultFilter;
    this.currOrder = params.order_by || 'created_at';
    this.currOrderBy = params.order_type || 'desc';
  },

  initializeCurrentState: function() {
    this.pirParams = {
      filter: this.currFilter,
      order_by: this.currOrder,
      order_type: this.currOrderBy
    };
    
    this.updateFilterSelection();
    this.updateSortSelection();
    this.updateSortOrderSelection();
  },

  updateFilterSelection: function() {
    this.PIR_FILTER.forEach(function(item) {
      item.selected = item.id === this.currFilter;
      item.text = I18n.t('portal.post_incident_reports.' + item.id);
    }.bind(this));
  },

  updateSortSelection: function() {
    this.PIR_SORT.content.forEach(function(item) {
      item.selected = item.id === this.currOrder;
    }.bind(this));
  },

  updateSortOrderSelection: function() {
    this.PIR_SORT_BY.content.forEach(function(item) {
      item.selected = item.id === this.currOrderBy;
      item.text = I18n.t('portal.' + item.id + 'ending', { defaultValue: item.id });
    }.bind(this));
  },

  setPageTitle: function() {
    document.title = I18n.t('portal.post_incident_reports.' + this.currFilter) + " : " + PORTAL.name;
  },

  scrollToTop: function() {
    document.getElementsByTagName('html')[0].scrollTop = 0;
  },

  setupPaginationCallback: function() {
    PAGINATE_CALLBACKS["post_incident_report.list"] = this.renderFilters.bind(this);
  },

  render: function() {
    var renderData = {
      filterOptions: this.PIR_FILTER,
      sortOptions: [this.PIR_SORT, this.PIR_SORT_BY],
      pir_params: this.pirParams
    };

    $(PAGE_MAIN).html(PAGES_TEMPLATES.post_incident_reports_list(renderData));
    this.afterRender();
  },

  renderFilters: function(data) {
    if (!this.pirSortRendered) {
      this.updateFiltersFromBackend(data);
      this.updateSortFromBackend(data);
      this.updateFilterHeader();
      this.attachFilterEvents();
      this.pirSortRendered = true;
    }
    this.pirWorkspaces = data.workspaces;
  },

  updateFiltersFromBackend: function(data) {
    if (data.filter_list) {
      var isAgent = USER_INFO && USER_INFO.is_agent;
      
      this.PIR_FILTER = data.filter_list.map(function(filter) {
        return {
          id: filter.id,
          text: filter.name,
          selected: filter.id === this.currFilter
        };
      }.bind(this));

      if (!isAgent) {
        this.PIR_FILTER.sort(function(a, b) {
          if (a.id === 'pirs_shared_with_me') return -1;
          if (b.id === 'pirs_shared_with_me') return 1;
          return 0;
        });
      }
    }
  },

  updateSortFromBackend: function(data) {
    this.PIR_SORT = {
      content: data.sort_list,
      group: I18n.t('portal.tickets.time_period', { defaultValue: 'Time Period' })
    };
    
    this.PIR_SORT.content.forEach(function(item) {
      item.selected = item.id === this.currOrder;
      item.text = item.name;
      item.customClass = 'order';
    }.bind(this));
  },

  updateFilterHeader: function() {
    var headerElement = document.querySelector("#sec-post-incident-reports-list .page-header");
    if (headerElement) {
      headerElement.innerHTML = PARTIALS.post_incident_report_filter({
        filterOptions: this.PIR_FILTER,
        sortOptions: [this.PIR_SORT, this.PIR_SORT_BY]
      });
    }
  },

  attachFilterEvents: function() {
    new AppMenuActions('#pir-filter', this.onFilter.bind(this));
    new AppMenuActions('#pir-sort', this.onSort.bind(this));
  },

  afterRender: function() {
    this.attachFilterEvents();
    this.focusFilterElement();
  },

  focusFilterElement: function() {
    var focusElement = document.querySelector(window.retainFocusOn || '#pir-filter');
    if (focusElement) {
      focusElement.focus();
    }
    window.retainFocusOn = null;
  },

  onFilter: function(ev) {
    var params = Object.assign({}, this.pirParams);
    params.page = 1;
    params.filter = ev.target.id;
    this.navigateToList(params);
  },

  onSort: function(ev) {
    var params = Object.assign({}, this.pirParams);
    params.page = 1;
    
    if (ev.target.classList.contains('order')) {
      params.order_by = ev.target.id;
    } else {
      params.order_type = ev.target.id;
    }
    
    window.retainFocusOn = '#pir-sort';
    this.navigateToList(params);
  },

  navigateToList: function(params) {
    page.show('/support/post-incident-reports?' + getQueryString(params));
  }
};

function clearPostIncidentReportsList(ctx, next){
  PAGINATE_CALLBACKS["post_incident_report.list"] = null;
  next();
}

