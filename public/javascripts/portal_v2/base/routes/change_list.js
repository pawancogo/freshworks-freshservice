var CHANGE_SORT = [
  {
    text: I18n.t('portal.date_created'),
    id: 'created_at',
    selected: true,
    customClass: 'order'
  }, {
    text: I18n.t('portal.last_modified'),
    id: 'updated_at',
    customClass: 'order'
  }
];

var changeList = function(ctx) {

  var CHANGE_FILTER = [
    {
      id: 'all_changes'
    }, {
      id: 'my_unclosed'
    }, {
      id: 'my_closed'
    }
  ];
  
  var CHANGE_SORT_BY =[
    {
      id: 'asc',
      customClass: 'order_by'
    }, {
      id: 'desc',
      selected: true,
      customClass: 'order_by'
    }
  ];

  var params = getParams(ctx.path);
  var currFilter = params.wf_change_filter || 'all_changes';
  var currOrder = params.wf_change_order || 'created_at';
  var currOrderBy = params.wf_change_order_type || 'desc';
  var currChangeDept = params.wf_change_dept_filter || '0',
      changeDepartmentFilter = [];

  this.init = function() {
    setPageName(ctx);
    document.title = I18n.t('portal.changes.' + currFilter) + " : " + PORTAL.name;
    document.getElementsByTagName('html')[0].scrollTop = 0;

    this.changeParams = {
      wf_change_filter: currFilter,
      wf_change_order:  currOrder,
      wf_change_order_type: currOrderBy,
    };
    
    CHANGE_FILTER.forEach(function(item) {
      item.selected = false;
      item.text = I18n.t('portal.changes.' + item.id);
      if(item.id === currFilter)
        item.selected = true
    });
  
    CHANGE_SORT.forEach(function(item) {
      item.selected = false;
      if(item.id === currOrder)
        item.selected = true
    });
  
    CHANGE_SORT_BY.forEach(function(item) {
      item.selected = false;
      item.text = I18n.t('portal.' + item.id + 'ending');
      if(item.id === currOrderBy)
        item.selected = true
    });

    if(USER_INFO.view_changes_in_portal && USER_INFO.departments.length) {
      changeDepartmentFilter = [
        {
          id: '0',
          name: "me"
        }, {
          id: '-1',
          name: "all",
          customClass: 'seperator-above all'
        }
      ].concat(USER_INFO.departments);

      if( params.wf_change_dept_filter && changeDepartmentFilter.find(function(item){ return item.id == params.wf_change_dept_filter }) ) {
        currChangeDept = params.wf_change_dept_filter;
      }
      else {
        currChangeDept = '0';
      }
      this.changeParams.wf_change_dept_filter = currChangeDept;

      changeDepartmentFilter.forEach(function(item) {
        item.selected = (item.id == currChangeDept)
        item.text = (item.id < 1) ? I18n.t("portal.search.filters.departments." + item.name) : item.name;
      })
    }
  
    PAGINATE_CALLBACKS["change.list"] = this.renderFilters.bind(this);
    this.render();
  };

  this.render = function() {
    var render_data = {
      filterOptions : CHANGE_FILTER,
      sortOptions: CHANGE_SORT.concat(CHANGE_SORT_BY),
      deptOptions: changeDepartmentFilter,
      change_params: this.changeParams
    };

    PAGE_MAIN.innerHTML = PAGES_TEMPLATES.change_list(render_data);

    this.afterRender();
  };

  this.renderFilters = function(data) {
    if(!this.changeSortRendered) {
      CHANGE_SORT = data.sort_list;
      CHANGE_SORT.forEach(function(item) {
        item.selected = false;
        item.text = item.name;
        item.customClass = 'order';
        if(item.id === currOrder)
          item.selected = true
      });

      document.querySelector("#sec-change-list .page-header").innerHTML = PARTIALS.change_filter({
        filterOptions: CHANGE_FILTER,
        sortOptions: CHANGE_SORT.concat(CHANGE_SORT_BY),
        deptOptions: changeDepartmentFilter
      });

      new AppMenuActions('#change-filter', this.onFilter.bind(this));
      new AppMenuActions('#change-sort', this.onSort.bind(this));
      new AppMenuActions('#department-filter', this.onDeptFilter.bind(this));

      this.changeSortRendered = true;
    }
  };

  this.afterRender = function() {
    new AppMenuActions('#change-filter', this.onFilter.bind(this));
    new AppMenuActions('#change-sort', this.onSort.bind(this));
    new AppMenuActions('#department-filter', this.onDeptFilter.bind(this));
    document.querySelector(window.retainFocusOn || '#change-filter').focus();
    window.retainFocusOn = null;
  };

  this.onFilter = function(ev) {
    var params = Object.assign({}, this.changeParams);
    params.page = 1;
    params.wf_change_filter = ev.target.id;

    page.show( API_URLS.changes.list +'?' + getQueryString(params));
  };

  this.onSort = function(ev) {
    var params = Object.assign({}, this.changeParams);
    params.page = 1;
    
    (ev.target.classList.contains('order')) ?
      params.wf_change_order = ev.target.id :
      params.wf_change_order_type = ev.target.id;
    
    window.retainFocusOn = '#change-sort';
    page.show( API_URLS.changes.list + '?' + getQueryString(params));
  };

  this.onDeptFilter = function(ev) {
    var params = Object.assign({}, this.changeParams);
    if(!ev.target.id) {
      ev.preventDefault();
    }
    else {
      params.page = 1;
      params.wf_change_dept_filter = ev.target.id;
    }
    page.show( API_URLS.changes.list + '?' + getQueryString(params));
  }

  this.init();
}


function clearChangeList(ctx, next){
  PAGINATE_CALLBACKS["change.list"] = null;
  next();
}