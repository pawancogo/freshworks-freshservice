var JOURNEY_LIST_QUERY = {
  IN_PROGRESS: [{
    value: ["0", "1"],
    condition: "status",
    operator: "is_in",
    type: "default"
  }]
};

function home(ctx) {

  if(!(this instanceof home))
    return new home(ctx)

  this.changeList = [];
  this.onboardList = [];
  this.offboardList = [];
  this.journeyList = [];
  this.isVASearchEnabled = window.FEATURES.freddy_agent_enabled;

  this.checkIdleLogout = function() {

    if(!window.sessionStorage) {
      return;
    }
    
    // Check for idle logout flag in sessionStorage and set flash message
    // Flag is valid only for 1 minute (60000 milliseconds)
    try {
      var logoutData = sessionStorage.getItem('idle_session_logout');
      if (logoutData) {
        var data = JSON.parse(logoutData);
        var currentTime = Date.now();
        var oneMinute = 60000; // 1 minute in milliseconds
        
        // Check if flag exists, timestamp is within 1 minute, and user is not logged in
        if (data.flag === 'true' && data.timestamp && (currentTime - data.timestamp) <= oneMinute) {
          if (typeof PORTAL !== 'undefined' && PORTAL.logged_in !== true) {
            if (PORTAL.flash) {
              PORTAL.flash.notice = I18n.t('js_translations.idle_session_logout');
            } else {
              PORTAL.flash = {
                notice: I18n.t('js_translations.idle_session_logout')
              };
            }
          }
        }
        // Always remove the flag after checking (whether expired or not)
        sessionStorage.removeItem('idle_session_logout');
      }
    } catch(e) {
      // sessionStorage not available or invalid data, continue without it
      try {
        sessionStorage.removeItem('idle_session_logout');
      } catch(removeError) {
        // Ignore removal errors
      }
    }
  };

  this.init = function() {
    this.checkIdleLogout();
    
    if (ctx)
      setPageName(ctx);

    this.render();
  };

  this.render = function() {

    var visibleCards = CARDS.filter(isCardVisible);

    
    var homePageData = {
      cards: visibleCards,
      announcement: HOME_DATA && HOME_DATA.announcement && HOME_DATA.announcement[0]
    };
    
    if(this.isVASearchEnabled) {
      homePageData.searchConfig = {
        pills: VA_ON_PORTAL_CONSTANTS.HOME_SEARCH.pills
      };
    }

    jQuery(PAGE_MAIN).html(PAGES_TEMPLATES.home(homePageData));

    this.initSearch();
    
    if(PORTAL.logged_in)
      this.afterRender();
    
    if(ctx){
      triggerFSEvent({
        event: FSEVENTS.PAGEUPDATE,
        detail: {
          ctx: ctx,
          page: PAGE_NAME[ctx.routePath],
        }
      });
    }
  };

  this.afterRender = function() {
    var ticketRequest = {
      url: API_URLS.ticket.list,
      method: 'GET',
      data: {
        page: 1,
        per_page: 3,
        wf_filter: 'open_or_pending'
      }
    }
    performServerCall(ticketRequest)
      .then(this.renderList.bind(this))
      .catch(function(err) {
        console.log("Something went wrong...");
        console.log(err);
      });
    this.bindGlobalSearchBanner();
    this.bindTabEvents();
    this.initDayPassConsumptionModal();
  };

  this.bindTabEvents = function(){
    var _self = this;
    var $tabContainer = jQuery('#home-lists-container');
    if(FEATURES.onboarding){
      $tabContainer.on('click', '#emp-onboarding-list',function(){
        jQuery('#page-onboarding-list .results-loader').show();
        _self.renderOnboradingList();
      });
    }
    if(FEATURES.offboarding){
      $tabContainer.on('click', '#emp-offboarding-list',function(){
        jQuery('#page-offboarding-list .results-loader').show();
        _self.renderOffboradingList();
      });
    }
    if(PORTAL.has_initiate_journey_access || PORTAL.has_journey_requests){
      $tabContainer.on('click', '#emp-journey-list',function(){
        jQuery('#page-journey-list .results-loader').show();
        _self.renderJourneyList();
      });
    }
    if(FEATURES.change){
      $tabContainer.on('click', '#change-list', function(){
        jQuery('#page-changes-list .results-loader').show();
        _self.renderChangeList();
      });
    }
  };

  this.bindGlobalSearchBanner = function() {
    portalUtils.bindGlobalSearchEvents();
  };

  this.renderList = function(ticketData) {

    var tabsList = [{
      id: 'ticket-list',
      text: I18n.t('portal.home_tabs.open_tickets')
    }]

    if(FEATURES.onboarding)
      tabsList.push({
        id: 'emp-onboarding-list',
        text: I18n.t('portal.home_tabs.onboard')
      });
    
    if(FEATURES.offboarding)
      tabsList.push({
        id: 'emp-offboarding-list',
        text: I18n.t('portal.home_tabs.offboard')
      });

    var showJourneyTab = PORTAL.has_initiate_journey_access || PORTAL.has_journey_requests;
    if(showJourneyTab)
      tabsList.push({
        id: 'emp-journey-list',
        text: I18n.t('portal.home_tabs.journey')
      });

    if(FEATURES.change)
      tabsList.push({
        id: 'change-list',
        text: I18n.t('portal.home_tabs.change')
      });

    var data = {
      tickets: ticketData.tickets,
      features: FEATURES,
      tabsList: tabsList
    }
    
    if(ticketData.tickets.length || FEATURES.onboarding || FEATURES.change || FEATURES.offboarding || showJourneyTab) {
      jQuery('#home-lists-container').html(PARTIALS.home_lists(data));
      var portalTabs = new PortalTabs();
      portalTabs.init();
    } else {
      jQuery('#home-lists-container').hide();
    }
  }

  this.renderOnboradingList = function(){
    var _self = this;
    if(this.onboardList.length === 0 ) {
      performServerCall({
        url: API_URLS.onboard.list,
        method: 'GET',
        dataType: 'JSON',
        data: {
          page: 1,
          per_page: 3,
          category: 'awaiting'
        }
      }).then(function(response){
          _self.onboardList = response.onboarding_requests;
          jQuery('#page-onboarding-list').html(PARTIALS.home_list_emp_onboards({emp_onboards: _self.onboardList.slice(0,3)}));
      }).catch(function(err) {
        console.log("Something went wrong...");
        console.log(err);
      });
    }
  }

  this.renderOffboradingList = function(){
    var _self = this;
    if(this.offboardList.length === 0 ) {
      performServerCall({
        url: API_URLS.offboard.list,
        method: 'GET',
        dataType: 'JSON',
        data: {
          page: 1,
          per_page: 3,
          category: 'awaiting'
        }
      }).then(function(response){
          _self.offboardList = response.offboarding_requests;
          jQuery('#page-offboarding-list').html(PARTIALS.home_list_emp_offboards({emp_offboards: _self.offboardList.slice(0,3)}));
      }).catch(function(err) {
        console.log("Something went wrong...");
        console.log(err);
      });
    }
  }

  this.renderJourneyList = function(){
    var _self = this;

    performServerCall({
      url: API_URLS.journey_requests.list,
      method: 'GET',
      data: {
        page: 1,
        per_page: 3,
        query_hash: encodeURIComponent(JSON.stringify(JOURNEY_LIST_QUERY.IN_PROGRESS))
      }
    }).then(function(response){
        _self.journeyList = response.journey_requests;
        jQuery('#journey-list-container').html(PARTIALS.home_list_emp_journeys({journeys: response.journey_requests, currentFilter: 'in_progress'}));
    }).catch(function(err) {
      console.log("Something went wrong...");
      console.log(err);
    });
  }

  this.renderChangeList = function(){
    var _self = this;
    if(this.changeList.length === 0 ) {
      performServerCall({
        url: API_URLS.changes.list,
        method: 'GET',
        data: {
          page: 1,
          per_page: 3,
          wf_change_filter: 'all_changes'
        }
      }).then(function(response){
          _self.changeList = response.changes;
          jQuery('#page-changes-list').html(PARTIALS.home_list_changes({changes: response.changes}));
      }).catch(function(err) {
        console.log("Something went wrong...");
        console.log(err);
      });
    }
  }

  this.initDayPassConsumptionModal = function() {
    var dayPassConfigEl = jQuery('.daypass-configs');
    // When day_pass_revamp? flag is enabled
    if(dayPassConfigEl.length) {
      var redirectUrl = dayPassConfigEl.data().redirectUrl;
      var showDaypassNotAvailableModal = dayPassConfigEl.data().showDaypassNotAvailableModal;

      if (showDaypassNotAvailableModal) {
        dayPassConfigEl.data().showDaypassNotAvailableModal = false;
        dayPassUtils.initNoDayPassModal();
      } else if(redirectUrl) {
        dayPassConfigEl.data().redirectUrl = '';
        dayPassUtils.showConsumeDayPassModal(redirectUrl);
      }
    }
  },
  this.initSearch = function() {
    var searchElement = document.getElementById('banner-search');
    var isVASearch = this.isVASearchEnabled && searchElement && searchElement.dataset.vaSearch === 'true';
    isVASearch ? this.initVAHomeSearch() : this.bindGlobalSearchBanner();
  },
  this.initVAHomeSearch = function() {

    var vaHomeSearch = new VAPortalHomeSearch();
    vaHomeSearch.init();
  },

  this.init();
}
