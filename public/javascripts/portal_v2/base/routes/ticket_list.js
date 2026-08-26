var TICKET_SORT = {
  group: I18n.t('portal.tickets.time_period'),
  content: [
    {
      text: I18n.t('portal.date_created'),
      id: 'created_at',
      selected: true,
      customClass: 'order'
    }, {
      text: I18n.t('portal.last_modified'),
      id: 'updated_at',
      customClass: 'order'
    },
    {
      text: I18n.t('portal.tickets.status'),
      id: 'status',
      customClass: 'order'
    }
  ]
};

var ticketList = function(ctx) {

  var TICKET_FILTER = [
    {
      id: 'all'
    }, {
      id: 'open_or_pending'
    }, {
      id: 'resolved_or_closed'
    }, { 
      id: 'ticket_shared_with_me' 
    }
  ];

  
  var TICKET_SORT_BY = {
    group: I18n.t('portal.tickets.order'),
    content: [
      {
      id: 'asc',
      customClass: 'seperator-above'
      }, {
        id: 'desc',
        selected: true,
      }
    ]
  };

  var DEPARTMENT_FILTER = [];

  var params = getParams(ctx.path);
  var currFilter = params.wf_filter || 'all';
  var currOrder = params.wf_order || 'created_at';
  var currOrderBy = params.wf_order_type || 'desc';
  var currDept;

  this.init = function() {
    setPageName(ctx);
    document.title = I18n.t('portal.tickets.' + currFilter) + " : " + PORTAL.name;
    document.getElementsByTagName('html')[0].scrollTop = 0;

    this.ticketParams = {
      wf_filter: currFilter,
      wf_order:  currOrder,
      wf_order_type: currOrderBy,
    };
    
    TICKET_FILTER.forEach(function(item) {
      item.selected = false;
      item.text = I18n.t('portal.tickets.' + item.id);
      if(item.id === currFilter)
        item.selected = true
    });
  
    TICKET_SORT.content.forEach(function(item) {
      item.selected = false;
      if(item.id === currOrder)
        item.selected = true
    });
  
    TICKET_SORT_BY.content.forEach(function(item) {
      item.selected = false;
      item.text = I18n.t('portal.' + item.id + 'ending');
      if(item.id === currOrderBy)
        item.selected = true
    });

    if(USER_INFO.is_dept_head && USER_INFO.departments.length && currFilter != 'ticket_shared_with_me') {
      DEPARTMENT_FILTER = [
        {
          id: '0',
          name: "me"
        }, {
          id: '-1',
          name: "all",
          customClass: 'seperator-above all'
        }
      ].concat(USER_INFO.departments);

      if( params.requested_by && DEPARTMENT_FILTER.filter(function(item){ return item.id == params.requested_by }).length )
        currDept = params.requested_by;
      else
        currDept = '0';
      this.ticketParams.requested_by = currDept;

      DEPARTMENT_FILTER.forEach(function(item) {
        item.selected = false;
        item.text = (item.id < 1) ? I18n.t("portal.search.filters.departments." + item.name) : item.name;
        if(item.id == currDept)
          item.selected = true;
      })
    }
  
    PAGINATE_CALLBACKS["ticket.list"] = this.renderFilters.bind(this);
    this.render();
  };

  this.render = function() {
    var render_data = {
      filterOptions : TICKET_FILTER,
      sortOptions: [TICKET_SORT, TICKET_SORT_BY],
      deptOptions: DEPARTMENT_FILTER,
      ticket_params: this.ticketParams
    };

    $(PAGE_MAIN).html(PAGES_TEMPLATES.ticket_list(render_data));

    this.afterRender();
  };

  this.renderFilters = function(data) {
    var exportBtn = document.getElementById('ticket-export-btn');
    if(!this.ticketSortRendered) {
      TICKET_SORT =  {
        content: data.sort_list,
        group: I18n.t('portal.tickets.time_period')
      };
      TICKET_SORT.content.forEach(function(item) {
        item.selected = false;
        item.text = item.name;
        item.customClass = 'order';
        if(item.id === currOrder)
          item.selected = true
      });

      document.querySelector("#sec-ticket-list .page-header").innerHTML = PARTIALS.ticket_filter({
        filterOptions: TICKET_FILTER,
        sortOptions: [TICKET_SORT, TICKET_SORT_BY],
        deptOptions: DEPARTMENT_FILTER
      });

      new AppMenuActions('#ticket-filter', this.onFilter.bind(this));
      new AppMenuActions('#ticket-sort', this.onSort.bind(this));
      new AppMenuActions('#department-filter', this.onDeptFilter.bind(this));
      exportBtn = document.getElementById('ticket-export-btn');
      exportBtn.addEventListener('click', this.onExport.bind(this), true);

      this.ticketSortRendered = true;
    }
    exportBtn.style.display = document.getElementById('ul-ticket-list').children.length ? 'inline-block' : 'none';
    this.ticketsWorkspaces = data.workspaces;
  };

  this.afterRender = function() {
    new AppMenuActions('#ticket-filter', this.onFilter.bind(this));
    new AppMenuActions('#ticket-sort', this.onSort.bind(this));
    new AppMenuActions('#department-filter', this.onDeptFilter.bind(this));
    var exportBtn = document.getElementById('ticket-export-btn');
    exportBtn.addEventListener('click', this.onExport.bind(this), true);
    document.querySelector(window.retainFocusOn || '#ticket-filter').focus();
    window.retainFocusOn = null;
  };

  this.onFilter = function(ev) {
    var params = Object.assign({}, this.ticketParams);
    params.page = 1;
    params.wf_filter = ev.target.id;

    page.show('/support/tickets?' + getQueryString(params));
  };

  this.onSort = function(ev) {
    var params = Object.assign({}, this.ticketParams);
    params.page = 1;
    
    (ev.target.classList.contains('order')) ?
      params.wf_order = ev.target.id :
      params.wf_order_type = ev.target.id;
    
    window.retainFocusOn = '#ticket-sort';
    page.show('/support/tickets?' + getQueryString(params));
  };

  this.onExport = function(event) {
    var triggerElement = event && event.target;
    new ticketExport(this, triggerElement).init();
  };

  this.onDeptFilter = function(ev) {
    var params = Object.assign({}, this.ticketParams);
    if(!ev.target.id) {
      ev.preventDefault();
    }
    else {
      params.page = 1;
      params.requested_by = ev.target.id;
    }
    page.show('/support/tickets?' + getQueryString(params))
  }
  
  if(hasAccess(ctx))
    this.init();
}

function clearTicketList(ctx, next){
  PAGINATE_CALLBACKS["ticket.list"] = null;
  next();
}