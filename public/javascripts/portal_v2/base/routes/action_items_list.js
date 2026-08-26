var actionItemList = function(ctx) {
  var PAGE_TYPES = {
    APPROVALS: 'approvals',
    JOURNEY_TASKS: 'journey_tasks'
  };
  var EMPTY_STATE_TEXT = {
    pending: I18n.t('portal.action_items.no_pending_action_items'),
    past: I18n.t('portal.action_items.no_past_action_items'),
    historic: I18n.t('portal.action_items.no_past_action_items')
  };
  var DEFAULT_SORT = 'pending';

  var params = getParams(ctx.path);
  var activeTab = PORTAL.is_guest_user ? PAGE_TYPES.JOURNEY_TASKS : (params.type || PAGE_TYPES.APPROVALS);
  var currFilterView = params.filter_view || params.approval_filter || DEFAULT_SORT;
  var pageUrl = PORTAL.is_guest_user ? PAGE_URLS.journeys_guest_action_items : PAGE_URLS.complete_action_items;

  var apiUrlKey = activeTab === PAGE_TYPES.APPROVALS ? 'approval.list' : 'action_items.activity_list';
  var FILTER_KEY = activeTab === PAGE_TYPES.APPROVALS ? 'approval_filter' : 'filter_view';

  var ACTION_ITEMS_SORT = [
    {
      text: I18n.t('portal.action_items.pending_items'),
      id: 'pending',
      selected: true
    }, {
      text: I18n.t('portal.action_items.past_items'),
      id: activeTab === PAGE_TYPES.APPROVALS ? 'historic' : 'past'
    }
  ];

  var IN_PROGRESS = "1";
  var COMPLETED = "2";
  var CANCELLED = "6";

  var JOURNEY_ACTIVITIES_LIST_QUERY = {
    pending: [
      {
        value: [IN_PROGRESS],
        condition: "status",
        operator: "is_in",
        type: "default"
      }
    ],
    past: [
      {
        value: [
          COMPLETED,
          CANCELLED
        ],
        condition: "status",
        operator: "is_in",
        type: "default"
      }
    ]
  };

  this.init = function() {
    setPageName(ctx);
    document.getElementsByTagName('html')[0].scrollTop = 0;

    this.actionItemParams = {
      type: activeTab
    };
    this.actionItemParams[FILTER_KEY] = currFilterView;

    if (activeTab === PAGE_TYPES.JOURNEY_TASKS) {
      this.actionItemParams['query_hash'] = encodeURIComponent(JSON.stringify(JOURNEY_ACTIVITIES_LIST_QUERY[currFilterView]));
    }

    if (PORTAL.is_guest_user) {
      var queryParams = new URLSearchParams(window.location.search);
      var queryParamsObj = Object.fromEntries(queryParams.entries());
      this.actionItemParams.token = queryParamsObj.token;
      apiUrlKey = 'guest_action_items.activity_list';
    }

    ACTION_ITEMS_SORT.forEach(function(item) {
      item.selected = item.id === currFilterView;
    });

    this.render();
  };

  this.render = function() {
    $(PAGE_MAIN).html(PAGES_TEMPLATES.action_items_list({ breadcrumbs: {
        list: [{
          url: PAGE_URLS.home,
          content: I18n.t("portal.home")
          },
          {
          url: ctx.pathname,
          content: I18n.t('portal.card.complete_items.title'),
            lastLink: true
          }
        ]
      },
      isGuestUser: PORTAL.is_guest_user,
      isActiveTab: activeTab,
      sortOptions: ACTION_ITEMS_SORT,
      noItemsText: EMPTY_STATE_TEXT[currFilterView],
    }));
    this.renderFilters();
    PAGINATE_CALLBACKS[apiUrlKey] = this.toggleLoading.bind(this);
    $('#action-items-paginated-results').html(PARTIALS.action_items_paginated_results({
      action_item_params: this.actionItemParams,
      listData: apiUrlKey,
      isGuestUser: PORTAL.is_guest_user,
      isActiveTab: activeTab,
      currFilterView: currFilterView,
      isActivityInfo: true,
    }));
  };

  this.toggleLoading = function() {
    $('#action-items-content').removeClass('loading');
  };

  this.renderFilters = function(data){
    var sortDropdown = $("#action-item-list .action-item-page-filter");
    
    if (sortDropdown){
      sortDropdown.innerHTML = PARTIALS.action_items_filter({
        isGuestUser: PORTAL.is_guest_user,
        sortOptions: ACTION_ITEMS_SORT,
      });
      this.afterRender(sortDropdown);
    }
  };

  this.afterRender = function(sortDropdown) {
    this.initTabEvents();

    document.querySelector(window.retainFocusOn || '#action-item-sort').focus();
    new AppMenuActions('#action-item-sort', this.onSort.bind(this));
    window.retainFocusOn = null;
    sortDropdown && sortDropdown.removeClass('hide');
  };

  this.initTabEvents = function() {
    if (PORTAL.is_guest_user) return;

    var approvalsTab = $("#action-item-approvals");
    var journeyTasksTab = $("#action-item-tasks");
    var tabPanel = $("#action-items-content");
    var self = this;
    var tabs = [
      { element: approvalsTab, pageType: PAGE_TYPES.APPROVALS },
      { element: journeyTasksTab, pageType: PAGE_TYPES.JOURNEY_TASKS }
    ];

    // Function to update ARIA attributes and visual state
    var updateTabState = function(activeTabElement, inactiveTabElement, activeTabId) {
      // Update visual state
      inactiveTabElement.removeClass('active');
      activeTabElement.addClass('active');

      // Update ARIA attributes for accessibility
      activeTabElement.attr('aria-selected', 'true').attr('tabindex', '0');
      inactiveTabElement.attr('aria-selected', 'false').attr('tabindex', '-1');
      tabPanel.attr('aria-labelledby', activeTabId);
    };

    // Function to handle tab activation
    var activateTab = function(tabElement, pageType) {
      if (activeTab === pageType) {
        return;
      }

      var otherTab = $('.action-item-tabs .action-item-tabs-item.active');
      var tabId = tabElement.attr('id');

      activeTab = pageType;
      updateTabState(tabElement, otherTab, tabId);

      if (pageType === PAGE_TYPES.APPROVALS) {
        delete self.actionItemParams.filter_view;
        self.actionItemParams.approval_filter = 'pending';
      } else {
        delete self.actionItemParams.approval_filter;
        self.actionItemParams.filter_view = 'pending';
      }

      self.handleTabClick(pageType);
    };

    // Click event handlers
    tabs.forEach(function(tabInfo) {
      tabInfo.element.on('click', function() {
        activateTab($(this), tabInfo.pageType);
      });
    });

    // Comprehensive keyboard navigation for accessibility
    approvalsTab.add(journeyTasksTab).keydown(function(e) {
      var currentTab = $(this);
      var currentIndex = tabs.findIndex(function(tab) { return tab.element.is(currentTab); });
      var nextIndex;

      switch(e.which) {
        case KEYBOARD_KEYS.LEFT: // Left arrow
        case KEYBOARD_KEYS.UP: // Up arrow
          e.preventDefault();
          nextIndex = (currentIndex === 0) ? tabs.length - 1 : currentIndex - 1;
          tabs[nextIndex].element.focus();
          break;
        case KEYBOARD_KEYS.RIGHT: // Right arrow
        case KEYBOARD_KEYS.DOWN: // Down arrow
          e.preventDefault();
          nextIndex = (currentIndex === tabs.length - 1) ? 0 : currentIndex + 1;
          tabs[nextIndex].element.focus();
          break;
        case KEYBOARD_KEYS.ENTER: // Enter
        case KEYBOARD_KEYS.SPACE: // Space
          e.preventDefault();
          activateTab(currentTab, tabs[currentIndex].pageType);
          break;
        case KEYBOARD_KEYS.HOME: // Home
          e.preventDefault();
          tabs[0].element.focus();
          activateTab(tabs[0].element, tabs[0].pageType);
          break;
        case KEYBOARD_KEYS.END: // End
          e.preventDefault();
          tabs[tabs.length - 1].element.focus();
          activateTab(tabs[tabs.length - 1].element, tabs[tabs.length - 1].pageType);
          break;
      }
    });

    // Ensure proper focus management when tabbing into the tab list
    var tabList = $('.action-item-tabs');
    tabList.on('focus', function(e) {
      // If focus comes to the tablist container, redirect to the active tab
      var activeTabInfo = tabs.find(function(tab) { return tab.pageType === activeTab; });
      var activeTabElement = activeTabInfo ? activeTabInfo.element : tabs[0].element;
      if (e.target === this) {
        activeTabElement.focus();
      }
    });
  };

  this.handleTabClick = function(pageType) {
    var params = Object.assign({}, this.actionItemParams);
    params.page = 1;
    params.type = pageType;
    delete params.query_hash;
    page.show(pageUrl + '?' + getQueryString(params));
  };

  this.onSort = function(ev) {
    var params = Object.assign({}, this.actionItemParams);
    params.page = 1;
    params[FILTER_KEY] = ev.target.id;

    window.retainFocusOn = '#action-item-sort';
    delete params.query_hash;
    page.show(pageUrl + '?' + getQueryString(params));
  };

  if(hasAccess(ctx)) {
    if (PORTAL.is_guest_user || (FEATURES.service_catalog && FEATURES.journeys)) {
      this.init();
    } else {
      page.redirect(PAGE_URLS.home);
      return false;
    }
  }
}

function clearActionItemList(ctx, next){
  if (PORTAL.is_guest_user) {
    PAGINATE_CALLBACKS['guest_action_items.list'] = null;
  } else {
    PAGINATE_CALLBACKS['action_items.list'] = null;
    PAGINATE_CALLBACKS['approval.list'] = null;
  }
  next();
}
