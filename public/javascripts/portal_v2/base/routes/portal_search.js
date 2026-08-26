
/*

  Search Popup
  * Popup opens with animation based on the current page (home page or in header)
  * Supports browser navigation on clicking on any results or navigating through search

*/


function portalSearch(searchOverlay){

  // Constants
  this.maxMatches = 10;
  this.MIN_CHAR_TO_SEARCH = 2;
  this.loggedIn = PORTAL.logged_in;
  this.serviceCatalogFeatureAdded = FEATURES.service_catalog;
  this.ticketArchivalFeatureAdded = FEATURES.ticket_archival_enabled;
  this.solutionsEnabledFeatureAdded = FEATURES.solutions_enabled;
  this.changeFeatureAdded = FEATURES.change;
  this.allowJourneysInSearch = PORTAL.has_initiate_journey_access || PORTAL.has_journey_requests;
  this.auroraSearch = TEMP_FLAGS.aurora_search;
  this.searchOverlay = document.getElementById(searchOverlay || 'search-layout-container');

  // Variables
  this.resultData = {};
  this.isOpen = false;
  
  // To Handle user specific recent search and nom login recent search 
  if( typeof(USER_INFO) != "undefined" ){
    this.localStorage = "FsPortalSearchKeyword_"+USER_INFO.user_id;
  } else {
    this.localStorage = "FsPortalSearchKeyword_"+window.location.hostname.split('.')[0];
  }
  this.urls = {
    search              : PAGE_URLS.search_show,
    createTicket        : PAGE_URLS.new_ticket,
    getPopularArticles  : API_URLS.search.popular_article
  };
  this.templates = {
    recentSearch            : HBSUtils.getTemplate('support_v2/partials/recent-searches'),
    results                 : PAGES_TEMPLATES.search_results
  };
  this.elements = {
    closeBtn                 : document.querySelectorAll('.close-search-btn'),
    searchInput              : document.getElementById('global-search-overlay'),
    clearSearchText          : document.getElementById('clear-search-text'),
    noResultText             : document.getElementById('no-result-text'),
    recentSearchContainer    : document.getElementById('recent-search'),
    createTicketText         : document.getElementById('create-ticket-text'),
    resultsContianer         : document.getElementById('search-results'),
    createTicketContainer    : document.getElementById('create-ticket-container'),
    popularArticlesContainer : this.searchOverlay.querySelector('.popular-articles-container')
  };
 
  this.dynamicContentEventsFn = this.dynamicContentEvents.bind(this);
  
  this.globalEscCloseFn = this.globalEscClose.bind(this);
  this.attachEvents();

  this.URL_MODULE_MAP = {
    '/support/catalog/items' : 'catalog_items',
    '/support/solutions' : 'solutions',
    '/support/tickets' : 'tickets',
    '/support/changes' : 'changes',
    '/support/journey_requests' : 'journey_requests',
  };
};

portalSearch.prototype = {

  open: function(element) {
    if(this.isOpen)
      return false;
    
    this.isFromRoute = false;
    this.routeCtx = null;
    this.page = 1;
    this.init(element);
    this.setSearchTerm(element.value);
    jQuery('#all-result').trigger('click');
    var pageTitle = I18n.t('portal.search.search_title') + " : " + PORTAL.name;
    this.updateURL(null, pageTitle);
    this.preSelectTab();
  },

  openFromRoute: function(ctx) {
    this.isFromRoute = true;
    this.page = getParams(ctx.path).page || 1;

    this.routeCtx = ctx;
    var element = document.getElementById('global-search-home') || document.getElementById('header-search') || document.getElementById('search-header-mobile');

    this.init(element);
    /**
      * Page.js updates `routeCtx` before `location.pathname`.
      * This means `routeCtx.pathname` always reflects the most recent route,
      * while `location.pathname` may still hold the previous URL during transitions.
      * So we are preferring routeCtx
    */
    var params = new URLSearchParams(this.routeCtx.querystring || window.location.search);
    var searchText = params.get('term') || '';
    if(searchText.length) {
      this.setSearchTerm(searchText);
      this.currentTerm = searchText;
      if(this.getCurrentModule() === 'all-result')
        this.searchWith(searchText);
      else {
        this.showCurrentBlock('search-results');
        jQuery('#' + this.getCurrentModule()).trigger('click');
      }
    }
    document.title = I18n.t('portal.search.search_title') + " : " + PORTAL.name;
  },

  /* 
  ** Handling of opening overlay and init to fetch popular articles 
  */
  init: function(element){
    this.isOpen = true;

    // For Animation Effect
    this.searchOverlay.classList.remove('hide');
    var sOverLay = this.searchOverlay;
    sOverLay.setAttribute('data-source', element.id);
    setTimeout(function(){
      sOverLay.classList.add('show');
    },0);

    this.elements.searchInput.focus();
    DOC_BODY.classList.add('overflow-hidden');

    // Doc Event Listener for 'Esc' key press
    document.removeEventListener('keydown',this.globalEscCloseFn, true);
    document.addEventListener('keydown', this.globalEscCloseFn, true);
    
    this.activePageState = {
      title: document.title,
      url  : location.href.replace(location.origin, '')
    };

    if(this.loggedIn || this.solutionsEnabledFeatureAdded) {
      this.renderPopularAricles();
      this.showRecentSearches();
    } else {
      this.showCurrentBlock('search-disabled');
    }

    triggerFSEvent({ event: FSEVENTS.SEARCHOPEN });
  },

  attachEvents: function() {
    var searchInput = this.elements.searchInput;
    var triggerClose = this.triggerClose.bind(this);

    /*
      * Using mouseup and keyup events instead of click event for close button
      * If click event is used, when pressed 'enter' key, on keyup the focus will be on the parent search element 
      * Which opens the search overlay back again immediately after closed
    */
    this.elements.closeBtn.forEach(function(closeItemBtn) {
      closeItemBtn.addEventListener('mouseup', triggerClose);
      closeItemBtn.addEventListener('keyup', function(e) {
        if( e.keyCode === KEYS.ENTER  || e.keyCode === KEYS.SPACE) {
          e.preventDefault();
          triggerClose();
        }
      });
    });

    this.elements.clearSearchText.addEventListener('click', function(){
      this.elements.searchInput.focus();
      this.resetToDefault();
    }.bind(this));

    this.searchOverlay.addEventListener('click', this.dynamicContentEventsFn);
    this.elements.searchInput.addEventListener('blur', this.setRecentSearches.bind(this));
    this.elements.searchInput.addEventListener('keyup', this.searchInit.bind(this));

    /* ----- Focus Trap Events | Start------- */
    document.getElementById('last-focusable-element').addEventListener('focus', function() {
      searchInput.focus();
    });

    document.getElementById('first-focusable-element').addEventListener('focus', function() {
      var focussableElements = document.getElementById('search-overlay').querySelectorAll('button, [href], input, select, textarea, [tabindex]:not([tabindex="-1"])');
      for(var i = focussableElements.length - 2; i>0; i--) {
        if(jQuery(focussableElements[i]).is(':visible')) {
          focussableElements[i].focus();
          break;
        }
      }
    });
    /* ----- Focus Trap Events | End ------- */
  },

  globalEscClose: function(e) {
    if(e.keyCode === KEYS.ESC)
      this.triggerClose();
  },

  dynamicContentEvents: function(ev) {
    var targetClassList = ev.target.classList, elem = ev.target;

    if(targetClassList.contains('closure-link'))
      this.pushPathToHistory();

    else if(targetClassList.contains('view-all-link'))
      document.getElementById(elem.getAttribute('data-tab')).click();

    else if(targetClassList.contains('recent-search-link')) {
      var searchText = elem.getAttribute('data-search-text');
      this.setSearchTerm(searchText);
      this.searchWith(searchText);

      var queryParam = this.addAuroraSearchQueryParams('?term=' + encodeURIComponent(searchText));
      this.updateURL(location.pathname + queryParam);
    }

    else if(elem.getAttribute('data-page-no') != undefined) {
      ev.preventDefault();
      this.page = elem.getAttribute('data-page-no');
      this.showTabResults(this.getCurrentModule());

      var params = getParams(location.href);
      params.page = this.page
      this.updateURL(location.pathname + '?' + getQueryString(params));
    }

    else if(elem.getAttribute('data-prev-next') != undefined && !elem.disabled) {
      ev.preventDefault();

      this.page = parseInt(this.page);
      this.page = elem.getAttribute('data-prev-next') === 'next' ? this.page + 1 : this.page - 1;
      this.showTabResults(this.getCurrentModule());
      
      var params = getParams(location.href);
      params.page = this.page
      this.updateURL(location.pathname + '?' + getQueryString(params));
    }

    switch (ev.target.id) {
      case 'all-result':
        this.updateCurrModule('all-result');
        var searchTexLength = this.elements.searchInput.value.length
        this.page = 1;
        if(ev.isTrusted && searchTexLength)
          this.searchWith(this.currentTerm);
        break;

      case 'solutions':
        // updateCurrModule is already called in the showTabResults. Redundancy check
        if(ev.isTrusted) this.page = 1;
        this.showTabResults("solutions");
        break;

      case 'catalog_items':
        if(PORTAL.logged_in && this.serviceCatalogFeatureAdded) {
          if(ev.isTrusted) this.page = 1;
          this.showTabResults("catalog_items");
        }
        break;

      case 'tickets':
        if(PORTAL.logged_in) {
          if(ev.isTrusted) this.page = 1;
          this.showTabResults("tickets");
        }
        break;
      
      case 'changes':
        if(PORTAL.logged_in && this.changeFeatureAdded) {
          if(ev.isTrusted) this.page = 1;
          this.showTabResults("changes");
        }
        break;

      case 'journey_requests':
        if(PORTAL.logged_in && this.allowJourneysInSearch) {
          if(ev.isTrusted) this.page = 1;
          this.showTabResults("journey_requests");
        }
        break;

      case 'archived_tickets':
        if(PORTAL.logged_in && this.ticketArchivalFeatureAdded) {
          if(ev.isTrusted) this.page = 1;
          this.showTabResults("archived_tickets");
        }
        break;

      case 'try-again-link':
        this.searchWith(this.elements.searchInput.value);
        break;
    }
  },

  triggerClose: function() {
    // To handle direct hit to /support/search 

    // If the search is loaded by browser back and forward history
    if(this.isFromRoute && CURR_PAGE_CONTEXT && CURR_PAGE_CONTEXT.prevCtx) {
      // To break out of a route loop, we are checking for the URL in prevCtx
      var prevURL = CURR_PAGE_CONTEXT.prevCtx.path;
      if(prevURL.indexOf(PAGE_URLS.search_show) != 0)
        page.show(CURR_PAGE_CONTEXT.prevCtx.path);
      else
        window.history.back();
    }
    // If the search is loaded directly using url / duplicate tab
    else if(this.isFromRoute) {
      page.show(PAGE_URLS.home);
    }
    // If the search is opened by the search textbox in the header / home hero banner
    else {
      this.updateURL(this.activePageState.url, this.activePageState.title);
      this.closeModal(false);

      // Focus on tickets tab if logged in and the list container is visible
      if(jQuery('#home-lists-container').is(':visible')) {
        document.getElementById('ticket-list').setAttribute('aria-selected', true);
        document.getElementById('ticket-list-con').classList.add('active');
      }
      var focusElem = document.getElementById('global-search-home') || document.getElementById('header-search') || document.getElementById('search-header-mobile');
      focusElem.value = null;
      focusElem.focus();
    }
    
  },

  closeModal: function(noAnimation){

    /* noAnimation is to avoid animating back to the home hero banner 
       to avoid confusion of either moving to home banner or the header search
    */
    if(noAnimation) {
      this.searchOverlay.classList.add('hide');
      this.searchOverlay.classList.remove('show');
    }
    else {
      // For Animation Effect
      this.searchOverlay.classList.remove('show');
      var searchOverlay = this.searchOverlay;
      setTimeout(function(){
        searchOverlay.classList.add('hide');
      }, 100);
    }
    
    DOC_BODY.classList.remove('overflow-hidden');
    this.popularArticle = [];
    this.resetToDefault();
    document.removeEventListener('keydown',this.globalEscCloseFn, true);
    triggerFSEvent({ event: FSEVENTS.SEARCHCLOSE });
   
    this.activePageState = {};
    this.isOpen = false;
  },

  searchInit: function(e){

    // To avoid key press like F1 to F12, function, alt, options, control etc.
    if(portalUtils.nonCharacterPress.indexOf(e.keyCode) === -1 ) {
      var queryParam;
      var value = e.currentTarget.value.trim();
      this.elements.createTicketContainer.classList.remove('show');
        
      // Updates the search term in the url dynamically, while typing for better ux
      if(value.length) {
        queryParam = this.addAuroraSearchQueryParams('?term=' + encodeURIComponent(value));
        this.elements.clearSearchText.classList.remove('hide');
      }
      else {
        queryParam = '';
        this.elements.clearSearchText.classList.add('hide');
      }

      this.updateURL(window.location.pathname + queryParam);

      if(this.getCurrentModule() === 'all-result')
        this.searchAllResults(value);
      else
        this.searchTabResults(value);
      
    }
  },

  searchTabResults: function(value) {
    var validLength = (value.length >= this.MIN_CHAR_TO_SEARCH), self = this;
    if(validLength) {
      this.page = 1;
      this.currentTerm = value;
      this.showCurrentBlock('search-results');
      jQuery('#search-results .tabs-content').addClass('show-tabs-loader');
      // Waiting for user to complete typing, once user stops typing after 500ms get results endpoint will be called
      clearTimeout(this.getResultTimer);
      this.getResultTimer = setTimeout(function() {
        self.showTabResults(self.getCurrentModule());
        jQuery('#search-results .tabs-content').removeClass('show-tabs-loader');
      }, 500);
    }
    else {
      clearTimeout(this.getResultTimer);
      jQuery('#search-results .tabs-content').removeClass('show-tabs-loader');
      this.resetSearchContainer();
    }
  },

  searchAllResults: function(value) {
    var validLength = (value.length >= this.MIN_CHAR_TO_SEARCH), self = this;
    if(validLength) {
      this.showCurrentBlock('loader-template');
      // Waiting for user to complete typing, once user stops typing after 500ms get results endpoint will be called
      clearTimeout(this.getResultTimer);
      this.getResultTimer = setTimeout(function() {
        self.searchWith(value);
      }, 500);
    }
    else {
      clearTimeout(this.getResultTimer);
      this.resetSearchContainer();
    }
  },

  searchWith: function(value){
    this.currentTerm = value;
    this.showCurrentBlock('loader-template');

    this.getSearchData(value);
  },

  /* 
  ** Setting Recent searches only on keyboard enter
  */
  setRecentSearches: function(e){
    var text = e.currentTarget.value.trim();
    if(text.length < this.MIN_CHAR_TO_SEARCH)
      return

    var existingData = this.getRecentSearches();
    var oldKeyIndex = existingData.indexOf(text);

    if(oldKeyIndex !== -1) existingData.splice(oldKeyIndex, 1);
    existingData.unshift(text);
    if(existingData.length > 5) existingData.pop();

    localStorage.setItem(this.localStorage, JSON.stringify(existingData));
    this.showRecentSearches();
  },

  getRecentSearches: function(){
    var recentSearchArr = JSON.parse(localStorage.getItem(this.localStorage));
    return recentSearchArr? recentSearchArr : [];
  },

  showRecentSearches: function(){
    var recentSearches = this.getRecentSearches();
    if(recentSearches.length) {
      this.elements.recentSearchContainer.innerHTML = this.templates.recentSearch({searches: recentSearches.slice(0,5)});
      this.elements.recentSearchContainer.classList.add('active');
      document.getElementById('clear-recent-search').addEventListener('click',this.clearRecentSearches.bind(this));
      this.switchFromSearchStart();
    }
    else  {
      this.elements.recentSearchContainer.innerHTML = '';
      this.elements.recentSearchContainer.classList.add('active');
    }
  },

  renderPopularAricles: function() {

    if(this.elements.popularArticlesContainer.classList.contains('active')) {
      this.switchFromSearchStart();
      return;
    }

    var popularAricleApi = performServerCall({
      url : this.urls.getPopularArticles,
      type: 'GET'
    });

    popularAricleApi.then(function(articles){
      if(articles.length) {
        jQuery('#popular-article-list').html(this.templates.results({
          data : articles,
          tab  : 'popularArticle',
          urls : PAGE_URLS
        }))
        
        this.elements.popularArticlesContainer.classList.add('active');

        this.switchFromSearchStart();
      }
    }.bind(this));
  },

  switchFromSearchStart: function() {
    var searchContentContainer = document.getElementById('search-content-container');
    if(searchContentContainer.getAttribute('data-show') === 'start-search')
      searchContentContainer.setAttribute('data-show', 'before-results-load');
  },

  // Update the URL of the page without pushing them to the history
  // Alternate for history.replaceState using page.replace
  updateURL: function (url, title) {
    //update routeCtx using page.replace method
    this.routeCtx = page.replace(url || this.urls.search, null, null, false);
    if(title) document.title = title;
  },

  // Updates the history of the browser
  // Inserts the search result page url in between the old page and the next page
  pushPathToHistory: function() {
    var path = location.href.replace(location.origin,'');
    page.replace(this.activePageState.url, null, null, false);
    page.show(path, undefined, false, true);
  },

  getSearchData: function(text) {
    var apiUrl, currentModule = this.getCurrentModule();
    apiUrl = (currentModule === 'all-result') ? PAGE_URLS.search_show : PAGE_URLS.search_show + '/' + currentModule;
    // console.log(currentModule);
    var searchApi = performServerCall({
      url: apiUrl,
      data: {
        term: text,
        isApi: true,
        aurora_search: true
      },
      type: 'GET',
      getPageData: true
    });
    
    searchApi.then(function(data) {
      this.isOpen ? this.renderResults(data, text) : this.resetSearchContainer();
    }.bind(this));

    searchApi.catch(function() {
      this.renderErrors(text, 'server-error')
    }.bind(this));

  },

  renderResults: function(data, text) {

    if(this.searchOverlay.querySelector('.tabs-content .results-loader'))
      this.searchOverlay.querySelector('.tabs-content .results-loader').style.display = 'none';

    var currentModule = this.getCurrentModule();
    this.resultData = data;

    var tabsAvailable = ['solutions', 'tickets', 'catalog_items', 'archived_tickets'];
    this.changeFeatureAdded && tabsAvailable.push('changes');
    this.allowJourneysInSearch && tabsAvailable.push('journey_requests');
    
    var hasOnlyEmptyTabs = tabsAvailable.every(function(tab) {
      return this.isArray(data[tab]).length === 0;
    }.bind(this));
	    
	  if(hasOnlyEmptyTabs) {  
      if(currentModule === 'all-result') 
        this.renderErrors(text);
      else {
        this.showTabResults(currentModule);
        this.showCurrentBlock('search-results');
      }
    } 
    else {
      this.showTabResults(PORTAL.logged_in ? currentModule : 'all-result');
      this.showCurrentBlock('search-results');
    }

    triggerFSEvent({
      event: FSEVENTS.SEARCHRESULTS,
      element: this.elements.resultsContianer,
      detail: {
        text    : text,
        results : data
      }
    });
  },

  renderErrors: function(text, block) {
    block = block || 'no-results-found';

    this.elements.noResultText.innerText = text;
    this.updateCreateTicketLink(text);
    this.showCurrentBlock(block);
  },

  showTabResults: function(tabName) {
    var createTicketContainer = this.elements.createTicketContainer;
    createTicketContainer.classList.remove('show');
    
    var filteredData = {};
    if(tabName === 'all-result') {
      filteredData = this.filterDataForTab(tabName);
      createTicketContainer.classList.add('show');
    }

    var metaParams = {
      term: this.currentTerm || '',
      page: this.page || 1,
      isApi: true
    };
    
    if(tabName === 'catalog_items') {
      metaParams.aurora_search = true;
    }

    this.updateCurrModule(tabName, metaParams.page);
    jQuery('#' + tabName + '-tabpanel').removeClass('no-result').html(this.templates.results({
      data                     : filteredData, 
      tab                      : tabName, 
      is_logged_in             : this.loggedIn, 
      is_service_catalog_added : this.serviceCatalogFeatureAdded,
      is_ticket_archival_added : this.ticketArchivalFeatureAdded,
      is_change_added          : this.changeFeatureAdded,
      is_journeys_added        : this.allowJourneysInSearch,
      urls                     : PAGE_URLS,
      metaParams               : metaParams
    }));

    if(!PAGINATE_CALLBACKS['search.' + tabName])
      PAGINATE_CALLBACKS['search.' + tabName] = function (resp) {
        if(resp.meta && resp.meta.total_entries > 0)
          createTicketContainer.classList.add('show');
      };

    this.elements.createTicketText.innerText = this.currentTerm;
    this.updateCreateTicketLink(this.currentTerm);
  },

  filterDataForTab: function(module) {
    var tabData = {};

    switch(module) {
      case 'solutions':
        var solutions = this.resultData;
        tabData.solutions = this.loggedIn ? this.isArray(solutions).slice(0,5) : solutions;
        break;
      
      case 'catalog_items':
        tabData.catalog_items = this.isArray(this.resultData.catalog_items);
        break;

      case 'tickets':
        tabData.tickets = this.isArray(this.resultData.tickets);
        break;

      case 'changes':
        tabData.changes = this.isArray(this.resultData.changes);
        break;

      case 'journey_requests':
        tabData.journey_requests = this.isArray(this.resultData.journey_requests);
        break;

      case 'archived_tickets':
        tabData.archived_tickets = this.isArray(this.resultData.archived_tickets);
        break;

      default:
        var solutions = this.resultData.solutions;
        tabData = {
          solutions        : this.loggedIn ? this.isArray(solutions).slice(0,5) : solutions,
          catalog_items    : this.isArray(this.resultData.catalog_items).slice(0,5),
          tickets          : this.isArray(this.resultData.tickets).slice(0,5),
          archived_tickets : this.isArray(this.resultData.archived_tickets).slice(0,5),
          changes          : this.isArray(this.resultData.changes).slice(0,5),
          journey_requests : this.isArray(this.resultData.journey_requests).slice(0,5),
        }
    }

    return tabData;
  },

  // Hiding elements like tabs as to many blocks to hide or show based on multiple click actions
  showCurrentBlock: function(containerID){
    document.getElementById('search-content-container').setAttribute('data-show', containerID);
  },

  isArray: function(arr){
    return Array.isArray(arr) ? arr : [];
  },

  setSearchTerm: function(term) {
    this.elements.searchInput.value = term;
    if(term && term.trim().length)
      this.elements.clearSearchText.classList.remove('hide');
    else 
      this.elements.clearSearchText.classList.add('hide');
  },

  clearRecentSearches: function(){
    localStorage.removeItem(this.localStorage);
    this.showRecentSearches();

    if(!this.elements.popularArticlesContainer.classList.contains('active'))
      this.showCurrentBlock('before-start');
  },

  getCurrentModule: function() {
    var currentModule = (this.routeCtx ? this.routeCtx.pathname : location.pathname).split('/').pop();
    return (currentModule === 'search') ? 'all-result' : currentModule;
  },

  addAuroraSearchQueryParams: function(urlParams, module) {
    var module = module || this.getCurrentModule();
    if(this.auroraSearch && ['all-result', 'catalog_items'].includes(module)) {
      urlParams = urlParams + '&aurora_search=true';
    }
    return urlParams;
  },

  updateCurrModule: function(module) {
    var currentModule = this.getCurrentModule();
    if(currentModule !== module) {
      var urlParams = getParams(location.href);
      urlParams.page = 1;
      delete urlParams.aurora_search;
      urlParams = this.addAuroraSearchQueryParams(getQueryString(urlParams), module);
      if(module === 'all-result')
        this.updateURL(this.urls.search + '?' + urlParams);
      else
        this.updateURL(this.urls.search + '/' + module + '?' + urlParams);
    }
  },

  updateCreateTicketLink: function(subject) {
    this.searchOverlay.querySelectorAll('.create-ticket').forEach(function(elem) {
      elem.href = PAGE_URLS.new_ticket + '?subject=' + encodeURIComponent(subject);
    });
  },

  resetSearchContainer: function() {
    if(!(this.loggedIn || this.solutionsEnabledFeatureAdded)) {
      this.showCurrentBlock('search-disabled');
      return;
    }
    
    if(this.elements.popularArticlesContainer.classList.contains('active') || this.elements.recentSearchContainer.classList.contains('active'))
      this.showCurrentBlock('before-results-load');
    else
      this.showCurrentBlock('start-search');
  },

  resetToDefault: function(){
    this.resetSearchContainer();
    this.setSearchTerm('');
  },
  preSelectTab: function(){
    var activePageModule = this.matchUrlToModule(GLOBAL_SEARCH.activePageState.url)
    var moduleTabElem = activePageModule && jQuery('#'+activePageModule);
    if(moduleTabElem.length){
      this.updateCurrModule(activePageModule);
      moduleTabElem.trigger('click');
    }

  },
  matchUrlToModule: function(url) {

    for(var moduleUrl in this.URL_MODULE_MAP){
      if(url.startsWith(moduleUrl)){
          return this.URL_MODULE_MAP[moduleUrl];
      }
    }

    return false;
  }
}


function portalSearchPage(ctx) {
  if(CURR_PAGE_CONTEXT === null || (CURR_PAGE_CONTEXT !== null && !CURR_PAGE_CONTEXT.prevCtx)){
    home();
    if(PORTAL.logged_in)
      setPageName(ctx);
    else
      page.redirect(PAGE_URLS.search_show + '?' + ctx.querystring);
  }

  // document.title = I18n.t('portal.search.search_title') + " : " + PORTAL.name;
  GLOBAL_SEARCH.openFromRoute(ctx);
}

function closePortalSearch(ctx, next) {
  if (!window.FEATURES.freddy_agent_enabled) {
    // If the loading page also is not search page, then close the overlay Modal
    if (GLOBAL_SEARCH.isOpen && ctx.page.current.indexOf(PAGE_URLS.search_show) !== 0) {
      GLOBAL_SEARCH.closeModal(true);
    }
  } else {
    // VA/Lexical cleanup when freddy agent is enabled
    if (window.LEXICAL_SEARCH && typeof window.LEXICAL_SEARCH.closeLexicalSearch === 'function') {
      window.LEXICAL_SEARCH.closeLexicalSearch();
      window.LEXICAL_SEARCH = null;
    }
  }
  next();
}
