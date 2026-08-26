var approvalList = function(ctx) {
  var params = getParams(ctx.path);

  var APPROVAL_FILTER = [
    {
      id: 'pending',
      text: I18n.t("portal.my_pending_approvals")
    }, {
      id: 'historic',
      text: I18n.t("portal.my_historic_approvals")
    }
  ];

  var currFilter = params.approval_filter || 'pending';

  this.init = function() {
    setPageName(ctx);
    document.getElementsByTagName('html')[0].scrollTop = 0;

    PAGINATE_CALLBACKS["approval.list"] = this.renderFilters.bind(this);
    
    this.approvalParams = {
      approval_filter: currFilter,
    };

    APPROVAL_FILTER.forEach(function(item) {
      item.selected = item.id === currFilter;
    });

    this.render();
  };

  

  this.render = function() {
    $(PAGE_MAIN).html(PAGES_TEMPLATES.approval_list({ breadcrumbs: {
        list: [{
          url: PAGE_URLS.home,
          content: I18n.t("portal.home")
          },
          {
          url: ctx.pathname,
          content: I18n.t("portal.my_" + currFilter + "_approvals"),
            lastLink: true
          }
        ]
      },
      approval_params: this.approvalParams
    }));
  };

  this.renderFilters = function(data){
    var approval_dropdown = document.querySelector("#sec-approval-list .approvalpage-filter");
    
    if (approval_dropdown){
      approval_dropdown.outerHTML = PARTIALS.approval_filter({
        filterOptions: APPROVAL_FILTER
      });

    new AppMenuActions('#approval-filter', this.onFilter.bind(this));
  }
  };

  this.onFilter = function(ev) {
    var params = Object.assign({}, this.approvalParams);
    params.page = 1;
    params.approval_filter = ev.target.id;

    page.show(PAGE_URLS.approvals + '?' + getQueryString(params));
  };

  if(hasAccess(ctx)) 
     this.init();
}
