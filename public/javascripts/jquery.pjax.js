// jquery.pjax.js
// copyright chris wanstrath
// https://github.com/defunkt/jquery-pjax

/*
  *
  * In this PJAX Plugin, we have added the Ember route transition logics too with the existing API's.
  *
  * We need to assign the ember container data-pjax="#ember-body-content" and the transition
  * data should be like data-ember-transition="_routeName.index" to the element.
  *
  * FSAppInstance is the global object, once the ember module has Initialized, this object will assign it in to the
  * Window. It has two services to communicate to the Ember aplication, which is 'routerService' & 'willRerenderService'.
  *
  * 'routerService' is used to transition to the particular router, which has assigned in data-ember-transition
  * to the element.
  *
  * 'willRerenderService' is used to initialize/destroy the layout components, while transition to ember module
  * to non-ember module and vice versa.
  *
  */

(function($){

// When called on a container with a selector, fetches the href with
// ajax into the container or with the data-pjax attribute on the link
// itself.
//
// Tries to make sure the back button and ctrl+click work the way
// you'd expect.
//
// Exported as $.fn.pjax
//
// Accepts a jQuery ajax options object that may include these
// pjax specific options:
//
//
// container - Where to stick the response body. Usually a String selector.
//             $(container).html(xhr.responseBody)
//             (default: current jquery context)
//      push - Whether to pushState the URL. Defaults to true (of course).
//   replace - Want to use replaceState instead? That's cool.
//
// For convenience the second parameter can be either the container or
// the options object.
//
// Returns the jQuery object

function fnPjax(selector, container, options) {
  var context = this
  return this.on('click.pjax', selector, function(event) {
    var opts = $.extend({}, optionsFor(container, options))
    if (!opts.container)
      opts.container = $(this).attr('data-pjax') || context
    handleClick(event, opts)
  })
}

// Public: pjax on click handler
//
// Exported as $.pjax.click.
//
// event   - "click" jQuery.Event
// options - pjax options
//
// Examples
//
//   $(document).on('click', 'a', $.pjax.click)
//   // is the same as
//   $(document).pjax('a')
//
//  $(document).on('click', 'a', function(event) {
//    var container = $(this).closest('[data-pjax-container]')
//    $.pjax.click(event, container)
//  })
//
// Returns nothing.
function handleClick(event, container, options) {
  // Incase pjax click is manually triggered as $.pjax.click, target link might not contain pjax container in data-pjax attribute
  // Instead its sent inside container object as an attribute named 'container'
  var containerId = (container && container.container) || '';

  options = optionsFor(container, options)
  var link = event.currentTarget

  if (link.tagName.toUpperCase() !== 'A')
    throw "$.fn.pjax or $.pjax.click requires an anchor element"

  // Middle click, cmd click, and ctrl click should open
  // links in a new tab as normal.
  if ( event.which > 1 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey )
    return

  // Ignore cross origin links
  if ( location.protocol !== link.protocol || location.host !== link.host )
    return

  // Ignore anchors on the same page
  if (link.hash && link.href.replace(link.hash, '') ===
       location.href.replace(location.hash, ''))
    return

  // Ignore empty anchor "foo.html#"
  if (link.href === location.href + '#')
    return

  // Based on this event, current react components present in legacy pages will be unmounted
  window.dispatchEvent(new CustomEvent('JQuery-pjax-transition-start', { detail: { link: link } }));


  var defaults = {
    url: link.href,
    container: $(link).attr('data-pjax'),
    target: link,
  }

  // container = '#vue-body-container' or '#react-body-container' or '#ember-body-container' or '#body-container'
  // appName = 'vue' or 'react' or 'ember' or 'body' where body denotes legacy pages
  var appContainerId = defaults.container || containerId;
  var appName = appContainerId.slice(1).split('-')[0];
  
  var emberAppInstance = window.FSAppInstance;
  var emberElementLength = $("[data-test-id='ember-page-wrapper']").children().length;

  var reactAppReady = window.FSReactAppReady;
  var reactElementLength = $("[data-test-id='react-page-wrapper']").children().length;

  var vueAppReady = window.FSVueAppReady;
  var vueElementLength = $("[data-test-id='vue-page-wrapper']").children().length;

  // To Resolve header title appending issue when moving from legacy to ember pages
  if(!location.pathname.includes('/a/') && link.href.includes('/a/')) {
    // if transitioning from vue to ember page, vue will take care of removing the header container elements
    if(!location.pathname.includes('/itam/') && !location.pathname.includes('/b/')) jQuery('#header-page-title-container').html('');
  }

  if(!location.pathname.includes('/b/') && link.href.includes('/b/')) {
    // if transitioning from vue to react page, vue will take care of removing the header container elements
    if(!location.pathname.includes('/itam/')) jQuery('#header-page-title-container').html('');
  }

  if(!location.pathname.includes('/itam/') && link.href.includes('/itam/')) {
    if(!location.pathname.includes('/b/')) jQuery('#header-page-title-container').html('');
  }

  //When navigating from ember to ember page, no need to call this function as it is handled in ember app router during transition
  if(!(location.pathname.includes('/a/') && link.href.includes('/a/'))) {
    window.showHideBetaFeedbackBtn && window.showHideBetaFeedbackBtn($(link).attr('href'));
  }

  if(link.dataset.emberTransition && (emberAppInstance || emberElementLength > 0)) {
    event.preventDefault();

    // Handle analytics transition to Ember
    const currentPageType = getCurrentPageType(location.pathname);
    const targetPageType = 'ember';
    
    if(currentPageType !== targetPageType) { // Avoid meta transfer if transitioning from ember route
      handleAnalyticsTransition(currentPageType, targetPageType);
    }

    window.FW_RUM.setContext({type : 'ember'});
    try {
      handleEmberTransition(emberAppInstance, link);
    }
    catch(e) {
      console.error(e);
      window.location.href = link.href;
    }
  } else if(link.href.includes('/b/') && link.dataset.modernTransition && (reactAppReady || reactElementLength > 0)) {
    event.preventDefault();

    // Handle analytics transition to React
    const currentPageType = getCurrentPageType(location.pathname);
    const targetPageType = 'react';
    
    if(currentPageType !== targetPageType) { // Avoid meta transfer if transitioning from react route
      handleAnalyticsTransition(currentPageType, targetPageType);
    }
    
    window.FW_RUM.setContext({type : 'react'});

    try {
      handleModernTransition(reactAppReady, link, appName, '/b/');
    }
    catch(e) {
      console.error(e);
      window.location.href = link.href;
    }
  }
  else if(link.href.includes('/itam/') && link.dataset.modernTransition && (vueAppReady || vueElementLength > 0)) {
    event.preventDefault();

    // Handle analytics transition to vue
    const currentPageType = getCurrentPageType(location.pathname);
    const targetPageType = 'vue';
    
    if(currentPageType !== targetPageType) { // Avoid meta transfer if transitioning from react route
      handleAnalyticsTransition(currentPageType, targetPageType);
    }
    
    window.FW_RUM.setContext({type : 'vue'});

    try {
      handleModernTransition(vueAppReady, link, appName, '/itam/');
    }
    catch(e) {
      console.error(e);
      window.location.href = link.href;
    }
  }
  else {

    // Handle analytics transition to Rails(legacy) page
    const currentPageType = getCurrentPageType(location.pathname);
    const targetPageType = getTargetPageType(link.href);
    
    // Transfer metadata from current framework to target framework
    handleAnalyticsTransition(currentPageType, targetPageType);

    // Register route transition for Rails(legacy)/SSR pages
    // Only register if transitioning to a non-ember, non-react and non-vue page
    if(targetPageType === 'legacy') {
      if(window.FW_RUM_SSR_ADAPTER) {
        window.FW_RUM_SSR_ADAPTER.registerRouteTransition();
      }
    }

    if(!link.href.includes('/itam/') && location.pathname.includes('/itam/') && vueAppReady) {
      window.setRefreshVueRoot && window.setRefreshVueRoot(false);
    }

    window.FW_RUM.setContext({type : targetPageType});

    // TODO [CLEANUP_CLASSIC_UI]: Remove once Classic UI is fully deprecated.
    // When navigating via PJAX in preview mode on the Portal Preference page,
    // force a reload so that the correct assets (Classic or Modern) are applied
    // based on the admin’s branding preview selection.
    const PORTAL_PREFERENCE_PATH = "/account/portal-preference";
    const hasPreviewParam = new URLSearchParams(location.search).has('preview');

    if(location.pathname === PORTAL_PREFERENCE_PATH && hasPreviewParam) {
      window.location.href = defaults.url;
      return;
    }

    pjax($.extend({}, defaults, options));

    event.preventDefault();

    /**
     * Since pjax uses ajax internally and service worker doesn't support it,
     * legacy-to-ember pjax transitions have issue, where service worker cache doesn't kick in.
     * Need to handle those cases, using a boolean, set based on cache-presence, and handle in required places
     */
    if ('caches' in window) {
      const API_CACHE_NAME_PREFIX = 'FS-api-cache';
      window.caches.keys().then(function (cacheKeys) {
        const toEmber = location.pathname.includes('/a/');
        const hasApiCache = cacheKeys.length > 0 &&
          cacheKeys.some(function (key) { return key.includes(API_CACHE_NAME_PREFIX); });

        if (toEmber) {
          if (hasApiCache) {
            // Setting this boolean to trigger manual fetch from sw cache (in required places),
            // since service worker cache doesn't kick-in in this case (legacy page land-in to ember page transition)
            localStorage.setItem('pjax-to-ember-with-sw-cache', true);
            console.log(`LS :: 'pjax-to-ember-with-sw-cache' = true`);
          } else {
            // Setting this boolean to trigger manual fetch call and manual sw cache update,
            // since service worker cache doesn't kick-in in this case (legacy page land-in to ember page transition)
            localStorage.setItem('pjax-to-ember-without-sw-cache', true);
            console.log(`LS :: 'pjax-to-ember-without-sw-cache' = true`);
          }
        }
      });
    }
  }

}

// Centralized method to transfer keyMetaData between analytics adapters
function transferAnalyticsMetaData(fromAnalyticsAdapter, toAnalyticsAdapter) {
  if (window[fromAnalyticsAdapter] && window[toAnalyticsAdapter] && window[fromAnalyticsAdapter].keyMetaData) {
    window[toAnalyticsAdapter].keyMetaData = window[fromAnalyticsAdapter].keyMetaData;
  }
}

// Helper method to determine current page type based on pathname
function getCurrentPageType(pathname) {
  if (pathname.includes('/a/')) return 'ember';
  if (pathname.includes('/b/')) return 'react';
  if (pathname.includes('/itam/')) return 'vue';
  return 'legacy';
}

// Helper method to determine target page type based on href
function getTargetPageType(href) {
  if (href.includes('/a/')) return 'ember';
  if (href.includes('/b/')) return 'react';
  if (href.includes('/itam/')) return 'vue';
  return 'legacy';
}

// Centralized method to handle analytics adapter transitions
function handleAnalyticsTransition(currentPageType, targetPageType) {
  const adapterMap = {
    'legacy': 'FW_RUM_SSR_ADAPTER',
    'ember': 'FW_RUM_EMBER_ADAPTER',
    'react': 'FW_RUM_REACT_ADAPTER',
    'vue': 'FW_RUM_VUE_ADAPTER'
  };

  const fromAnalyticsAdapter = adapterMap[currentPageType];
  const toAnalyticsAdapter = adapterMap[targetPageType];

  if (fromAnalyticsAdapter !== toAnalyticsAdapter) {
    transferAnalyticsMetaData(fromAnalyticsAdapter, toAnalyticsAdapter);
  }
}

function handleEmberTransition(emberAppInstance, link) {

  // React specific (needs refactor)
  if (window.FSReactAppReady) {
    window.setRefreshReactRoot && window.setRefreshReactRoot(false);
  }

  if (window.FSVueAppReady) {
    window.setRefreshVueRoot && window.setRefreshVueRoot(false);
  }

  emberAppInstance.routerService.one('routeDidChange', function(ev, params) {
    var gatewayService = emberAppInstance.gatewayService;
    gatewayService.set('refreshComponent', true);

    jQuery('#ember-body-content').show();

    // Display Sandbox Notice in Ember Pages
    if(typeof showSandboxNotice == 'function') {
      showSandboxNotice();
    }

    var body_class = ['ember-application-body'];

    if(window.shortcuts) {
      body_class.push('shortcuts-active');
    }

    if (window.colorMode) {
      body_class.push(window.colorMode);
    }

    if(window.keyboardUser) {
      body_class.push('keyboard-user');
    }

    if (window.mode) {
      body_class.push(window.mode);
    }

    if (jQuery('body').hasClass('d42-mfe-vars')) {
      body_class.push('d42-mfe-vars');
    }

    jQuery('body').attr("class", body_class.join(' '));
    var toastContainer = jQuery('#toast-container');
    if (toastContainer.length) {
      jQuery('body').append(toastContainer);
    }

    // Hide other containers
    jQuery('#react-body-content').hide();
    jQuery('#vue-body-content').hide();
    jQuery('#body-container').hide().html('');

    // Handle tickets submenu expanded/collapsed case
    var targetName = ev.to && ev.to.name;
    if(targetName && targetName.indexOf('tickets') !== -1) {
      // setting active class to the collapsed menu
      jQuery('#tickets-menu-with-kanban-in-collapsed-view').addClass('active');

      // setting active class for corresponding expanded submenu
      var subMenu = targetName.indexOf('tickets.board') !== -1 ? 'board' : 'tickets';
      jQuery('#tickets-menu-with-kanban-in-collapsed-view li[data-tab-name="' + subMenu + '"]').addClass('active');
      jQuery('#tickets-menu-with-kanban-in-expanded-view li[data-tab-name="' + subMenu + '"]').addClass('active');
    }

    showHideSwitcher(link);

    //emitting this event to handle RTS callback pages from legecy to ember
    jQuery(window).trigger('EmberRouteDidChange.socket_agent');
  });
  setActiveClassForNav(link);

  var service = emberAppInstance.routerService;
  var current_route_path = service._router.currentPath;

  // NOTE: these are referred from lib/ember/constants.rb ROUTES
  var transition = JSON.parse(link.dataset.emberTransition);
  var hasArray = new RegExp(/\[.*?\]/gi);
  var transition_name = transition.name,
      transition_model = hasArray.test(transition.models) ? JSON.parse(transition.models) : transition.models,
      query_params = transition.options;
  var href = '/' + link.href.split("/a/")[1];
  var router_prev_url = service._router.currentURL;
  var currentPath = '/' + window.location.pathname.split('/a/')[1];
  var checkForUrlMatch = link.dataset.checkForUrlMatch === 'true'; // This property needs to be set true if the url has transition.models, because when we have transition.models, transition.name and service._router.currentPath will be equal but transition.models may be different

  //Clear flash messages during transition
  var flash_messages = emberAppInstance.appInstance.lookup('service:flash-messages');

  if(flash_messages) {
    flash_messages.clearMessages();
    jQuery(".flash-message.alert").hide();
  }

  // Util Function to construct Ember Transition Object. Will be used in the below scenarios
  var constructTransitionParams = function() {
    var paramsToRouter = [transition_name];

    // Adding model id info if available
    if(transition_model) {

      // If Multiple models are needed in the url params
      // Eg: /a/solutions/categories/<category_id>/folders/<folder_id>
      if (Array.isArray(transition_model)) {
        paramsToRouter = paramsToRouter.concat(transition_model);
      }

      // Straight forward model transition
      // Eg: /a/tickets/<ticket_id>
      else {
        paramsToRouter.push(transition_model);
      }
    }

    // Adding Query params if available
    // Eg: /a/tickets/<ticket_id>/show?current=activity => { queryParams: {current_tab: 'activity'} }
    query_params && query_params.hasOwnProperty('queryParams') && paramsToRouter.push(query_params);

    return paramsToRouter;
  }

  /*
   *

    FAQ:

    1.Question: Why we need to do the below logic here for switching the route?
      Answer: We can not able to achieve this by only using the 'route.transitionTo' API. Because, we are in the hybrid approach.
              Which is why, we are using the both PJAX and the ember transition to push state. To achieve the proper state maintainence,
              here we are using this three(transitionTo, replaceWith, refresh) API's.

    2.Question: Why can't we achieve it by using only with 'route.transitionTo' API, like doing in the Ember App?.
      Answer: While we transition to Ember modules to the Non-ember moules and viceversa, it will use the PJAX to change the state.
              So the ember route will be still remain active. But the Ember elements/components, which has rendered in the page will be destroyed.

    3.Question: How we implemented this three API's?
      Answer: 'transitionTo'  ->  When we hit the different routes, this will fall under the transitionTo.
              'replaceWith'   ->  When the route(currentPath) are same and the URL is different(the Query param has applied in the URL) and
                                  we need to replace the route as currentPath.
              'refresh'       ->  When the route currentPath and the URL remains same, this will refresh the existing route.
  *
  */

  if ((current_route_path == transition_name) && !(checkForUrlMatch && router_prev_url !== href)) {

    /*
     *

      Passes the following (href !== router_prev_url) condition on two scenarios:

      Scenario 1: Getting back to Ember
       1. Current page is Ember and the page route has query params
       2. User moves out of ember page to non-ember page via PJax
       3. User clicks on a pjax link from the new non-ember page to get back the same old ember page but with no query params
       4. if non-ember to ember with query params, add data-legacy-to-ember-transition dataset on anchor, it will not reset queryParam, but do a proper transition.

      Scenario 2: Ember to Ember link outside Ember Root element
       1. Current Page is Ember.
       2. User clicks on the pjax link inserted using Emberwarmhole outside ember root element
    */

    if (href !== router_prev_url) {

      // NOTE: This is specific for solution page,
      // Because we are using the single router for the multiple page like dynamic segments in router.
      if (transition_name == "solutions.index.all_articles" && service._router.currentRoute.params.filter_type !== transition_model) {
        // Reset the queryparams.
        service.transitionTo(transition_name, transition_model, query_params);
      } else if (transition_name === 'projects.boot' || transition_name === 'admin.project-management.index') {
        // FR projects uses single route for all the pages like projects, tasks. These needs to be individual route entries for end user
        service.transitionTo(transition_name, transition_model);
      } else if(currentPath === router_prev_url || link.dataset.legacyEmberTransition || link.dataset.nonEmberToEmberTransition ) {
        // Ember to Ember transition outside ember root element where the old URL does not have query param. Generally used in Burger Menus, Eg: Dashboard Show
        // transitionTo is called using apply() beacuse the query params and model transition is handled based on number of params in Ember Route
        // Ref: https://github.com/emberjs/ember.js/blob/d414901668464b86fa96e2c724a8ce907d2b064d/packages/%40ember/-internals/routing/lib/utils.ts#L12
        var transition = service.transitionTo.apply(service, constructTransitionParams());
        // no intent indicate transition not happening
        if (!transition.intent && !transition.from && link.dataset.emberSameRouteRefresh) {
          service._router.targetState.router.refresh();
        }
      } else {
        // Ember to Ember transition outside ember root element where the old URL have differnt models / query params. Generally used header breadcrumbs Eg: Solutions index child folder list.
        // transitionTo is called using apply() beacuse the query params and model transition is handled based on number of params in Ember Route
        // Ref: https://github.com/emberjs/ember.js/blob/d414901668464b86fa96e2c724a8ce907d2b064d/packages/%40ember/-internals/routing/lib/utils.ts#L12
        if(transition_model || query_params) {
          service.transitionTo.apply(service, constructTransitionParams());
        }
        else {
          // This scenario executes only when the prev url have a query param that has to be reset
          service._router.targetState.router.replaceWith(transition_name);
        }
      }

    } else {
      // Explict call to registerRouteTransition is required
      // in cases where previous ember URL and current ember URL remains same
      // to ensure proper registration of ember transition.


      // Adding extra check for handling solution page navigation,
      // this issue came because of we reseting the router when legacy to ember to legacy using ember check in router.js file
      // the issues is when transit from legacy to solution -> browser back to legacy page -> clicking solution page will break
      if(transition_name == "solutions.index.all_articles") {
          service.transitionTo(transition_name, transition_model, query_params);
      } else if (transition.name === 'tickets.new' && service._router.targetState.router.state.routeInfos.length === 0) {
        // Added this condition for new ticket to fix scenario
        // legacy --> new-ticket --> browser back to legacy page--> new-ticket
        service.transitionTo(transition_name);
      } else if (transition.name === 'problems.show' && service._router.targetState.router.state.routeInfos.length === 0) {
        // Added this condition for ember-problem-details-page to fix scenario
        // legacy --> ember-problem-details-page --> browser back to legacy page--> ember-problem-details-page
        service.transitionTo(transition_name, transition_model);
      } else if(transition_name == "alerts.index") {
        // If Ember route is reseted and trying to navigate from non-ember details page(click some tabs) to alerts page is not loading,
        service.transitionTo(transition_name);
      } else if(transition_name === 'projects.boot') {
        // To handle Freshrelease projects page load
        locationReplace(link.href);
      }  else {
        if(window.FW_RUM_EMBER_ADAPTER) {
          window.FW_RUM_EMBER_ADAPTER.registerRouteTransition('/pjax-to-ember');
        }

        service._router.targetState.router.refresh();
      }
    }

  } else {
    service.transitionTo.apply(service, constructTransitionParams());

    // This applies only when the route transition from the parent to child.
    // Ex. On page load the dashboard route was initated with 'dashboard.show' but the
    // NAV button transition has mapped with 'dashboard.index'.
    if (current_route_path.split('.')[0] == transition_name.split('.')[0]) {
      if(window.FW_RUM_EMBER_ADAPTER) {
        window.FW_RUM_EMBER_ADAPTER.registerRouteTransition('/pjax-to-ember');
      }
    }
  }

}

function handleModernTransition(appReady, link, appName, pathPrefix) {
  // Hide ember container
  var emberAppInstance = window.FSAppInstance;
  if (emberAppInstance) {
    var gatewayService = emberAppInstance.gatewayService;
    gatewayService.set('refreshComponent', false);
  }

  // appName = 'react' appNameCapitalized = 'React'
  appNameCapitalized = appName.slice(0,1).toUpperCase() + appName.substr(1);
  
  // listening to window.FSReactAppReference.reactEventEmitter for routeChange event once
  window[`FS${appNameCapitalized}AppReference`][`${appName}EventEmitter`].one(
    'routeChange',
    (location) => {
      window[`setRefresh${appNameCapitalized}Root`] && window[`setRefresh${appNameCapitalized}Root`](true);
      // React specific (needs refactor)
      // consuming reactNavigate to navigate to the route
      if(appName === 'vue') {
        jQuery(`#${appName}-body-content`).addClass(`theme-${themePreference}`);
      }

      jQuery(`#${appName}-body-content`).show();

      var body_class = [`${appName}-application-body`];

      if (jQuery('body').hasClass('d42-mfe-vars')) {
        body_class.push('d42-mfe-vars');
      }

      if (window.shortcuts) {
        body_class.push('shortcuts-active');
      }

      if (window.colorMode) {
        body_class.push(window.colorMode);
      }

      if (window.keyboardUser) {
        body_class.push('keyboard-user');
      }
      // Add mode class to body (classic-ui or modern-ui)
      if (window.mode) {
        body_class.push(window.mode);
      }

      jQuery('body').attr('class', body_class.join(' '));
      var toastContainer = jQuery('#toast-container');
      if (toastContainer.length) {
        jQuery('body').append(toastContainer);
      }

      // Hide other containers
      jQuery('#ember-body-content').hide();

      if(appName === 'react') {
        jQuery('#vue-body-content').hide();
      } else if(appName === 'vue') {
        jQuery('#react-body-content').hide();
      }

      jQuery('#body-container').hide().html('');

      showHideSwitcher(link);
      window.pjaxCurrentUrl = window.location.pathname;
    }
  );

  setActiveClassForNav(link);

  var current_route_path = window[`current${appNameCapitalized}Path`] || ''; // ex: '/b/hello_world'
  current_route_path = current_route_path.replace(pathPrefix, '');

  var transition = JSON.parse(link.dataset.modernTransition);
  var hasArray = new RegExp(/\[.*?\]/gi);
  var transition_name = transition.name,
    transition_model = hasArray.test(transition.models)
      ? JSON.parse(transition.models)
      : transition.models,
    query_params = transition.options;
  var href = '/' + link.href.split(pathPrefix)[1];

  var currentPath = '/' + window.location.pathname.split(pathPrefix)[1];
  var checkForUrlMatch = link.dataset.checkForUrlMatch === 'true';

  const routeChangeCallback = (/*location*/) => {
    // removed jsonFixInProgress and resetJsonFix
  };

  if (window[`FS${appNameCapitalized}AppReference`]) {
    window[`FS${appNameCapitalized}AppReference`][`${appName}EventEmitter`]
      .off('routeChange', routeChangeCallback)
      .on('routeChange', routeChangeCallback);
  }

  if (current_route_path == transition_name) {
    // && !(checkForUrlMatch && window.currentReactUrl !== href)) {
    if (href !== current_route_path) {
      performTransition(transition_name, appName);

      // if(transition_name === 'posts.index' || transition_name === 'posts.show') {
      // reactAppReady.transitionTo(transition_name, transition_model);
      // } else {
      // reactAppReady.transitionTo(transition_name, transition_model, query_params);
      // }
    } else {
      // reactAppReady.transitionTo(transition_name, transition_model, query_params);
      performTransition(transition_name, appName);
    }
  } else {
    // Not required as react-analytic-collector would hadle all transitions via AnalyticsWrapper
    // if(window.FW_RUM_REACT_ADAPTER) {
    //   window.FW_RUM_REACT_ADAPTER.registerRouteTransition('/pjax-to-react');
    // }
    performTransition(transition_name, appName);
  }
}

function performTransition(transition_name, appName) {
  // Preload the route before the transition begins 
  // React take time to load and resolve routes whenever react page is visited from non react page
  // This leads to intermittent showing of notfoundComponent even though transition is performed for valid route
  // To solve that, preloading the route before performing the transition
  if(appName === 'react') {
    window[`${appName}RouterLoad`]({ to: '/' + transition_name }).then(() => {
      window[`${appName}Navigate`]({ to: '/' + transition_name });
    })
  } else if(appName === 'vue') {
    window[`${appName}Navigate`].isReady().then(() => {
      window[`${appName}Navigate`].push({
        path: transition_name,
        force: true
      });
    });
  }
}

function setActiveClassForNav(link) {
  if(link && !(link.parentElement.classList.contains('ember-breadcrumbs') || link.parentElement.classList.contains('mkp-pjax-anchor-container'))) { //Second condition to ignore change for breadcrumb and marketplace app links
    jQuery('ul.header-tabs li.active').removeClass('active');
    jQuery('ul.header-tabs [aria-current="true"]').attr("aria-current", false);
    jQuery(link).attr('aria-current', true);
    if(link.parentElement.parentElement.classList.contains('dropdown-menu')) {
      // For the side nav menu with submenus
      link.parentNode.classList.add('active');  // Add active class to the submenu item
      jQuery(link).parents('.new_nav_li').addClass('active').removeClass('hover-cls')
      jQuery(link).parents('.new_nav_li').find(' > [role=menuitem]').attr('aria-current', true);
    } else {
      link.parentNode.classList.add('active')
      link.parentNode.classList.remove('hover-cls');
    }
    window.selected_tab = link;

    // Update search context whenever tab becomes active
    if (typeof set_context_search === 'function') {
      set_context_search();
    }
  }
}

function showHideSwitcher(link) {
  var isAdmin = link && link.href && link.href.includes('/admin/');
  jQuery('#workspace-switcher-container').toggleClass('hide', !isAdmin);
}

// Public: pjax on form submit handler
//
// Exported as $.pjax.submit
//
// event   - "click" jQuery.Event
// options - pjax options
//
// Examples
//
//  $(document).on('submit', 'form', function(event) {
//    var container = $(this).closest('[data-pjax-container]')
//    $.pjax.submit(event, container)
//  })
//
// Returns nothing.
function handleSubmit(event, container, options) {
  options = optionsFor(container, options)

  var form = event.currentTarget

  if (form.tagName.toUpperCase() !== 'FORM')
    throw "$.pjax.submit requires a form element"

  var defaults = {
    type: form.method,
    url: form.action,
    data: $(form).serializeArray(),
    container: $(form).attr('data-pjax'),
    target: form,
    timeout: 0
  }

  pjax($.extend({}, defaults, options))

  event.preventDefault()
}

// Loads a URL with ajax, puts the response body inside a container,
// then pushState()'s the loaded URL.
//
// Works just like $.ajax in that it accepts a jQuery ajax
// settings object (with keys like url, type, data, etc).
//
// Accepts these extra keys:
//
// container - Where to stick the response body.
//             $(container).html(xhr.responseBody)
//      push - Whether to pushState the URL. Defaults to true (of course).
//   replace - Want to use replaceState instead? That's cool.
//
// Use it just like $.ajax:
//
//   var xhr = $.pjax({ url: this.href, container: '#main' })
//   console.log( xhr.readyState )
//
// Returns whatever $.ajax returns.
function pjax(options) {
  options = $.extend(true, {}, $.ajaxSettings, pjax.defaults, options)
  //hack for previous css
  if ($.isFunction(options.url)) {
    options.url = options.url()
  }

  var target = options.target

  var hash = parseURL(options.url).hash

  var context = options.context = findContainerFor(options.container)

  // We want the browser to maintain two separate internal caches: one
  // for pjax'd partial page loads and one for normal page loads.
  // Without adding this secret parameter, some browsers will often
  // confuse the two.
  if (!options.data) options.data = {}
  options.data._pjax = context.selector

  function fire(type, args) {
    fireNative(type, args);
    var event = $.Event(type, { relatedTarget: target })
    context.trigger(event, args)
    return !event.isDefaultPrevented()
  }

  // Vanilla JS Event to support inside Ember
  function fireNative(type, args) {
    var nativeEvt = new CustomEvent(type + ":native", {options: args});
    document.dispatchEvent(nativeEvt);
  }

  var timeoutTimer

  options.beforeSend = function(xhr, settings) {
    // No timeout for non-GET requests
    // Its not safe to request the resource again with a fallback method.
    if (settings.type !== 'GET') {
      settings.timeout = 0
    }

    if (settings.timeout > 0) {
      timeoutTimer = setTimeout(function() {
        if (fire('pjax:timeout', [xhr, options]))
          xhr.abort('timeout')
      }, settings.timeout)

      // Clear timeout setting so jquerys internal timeout isn't invoked
      settings.timeout = 0
    }

    xhr.setRequestHeader('X-PJAX', 'true')
    xhr.setRequestHeader('X-PJAX-Container', context.selector)

    if (!fire('pjax:beforeSend', [xhr, settings, options]))
      return false

    options.requestUrl = parseURL(settings.url).href

    var targetUrl = new URL(options.requestUrl).pathname;
    window.showHideBetaFeedbackBtn && window.showHideBetaFeedbackBtn(targetUrl);
  }

  options.complete = function(xhr, textStatus) {
    if (timeoutTimer)
      clearTimeout(timeoutTimer)

    fire('pjax:complete', [xhr, textStatus, options])

    fire('pjax:end', [xhr, options])
    // when popstate.pjax trigger, current url already changed to next url, so saving
    // current url, when pjax navigation complete
    window.pjaxCurrentUrl = window.location.pathname;

    if (window.userpilot) {
      window.userpilot.reload();
    }
  }

  options.error = function(xhr, textStatus, errorThrown) {
    var container = extractContainer("", xhr, options)
    var allowed = fire('pjax:error', [xhr, textStatus, errorThrown, options])
    if (xhr.status === 401) {
      // Redirect to logout because FID session also needs to be destroyed
      window.location.href = '/logout';
      return false; // prevent default error handling
    }

    if (options.type == 'GET' && textStatus !== 'abort' && allowed) {
      locationReplace(container.url)
    }
  }

  options.success = function(data, status, xhr) {
    fire('pjax:beforeReplace', [xhr, options])

    var emberAppInstance = window.FSAppInstance;
    if(emberAppInstance) {
      var gatewayService = emberAppInstance.gatewayService;
      gatewayService.set('refreshComponent', false);
    }

    if(window.FSReactAppReady) {
      window.setRefreshReactRoot && window.setRefreshReactRoot(false);
    }

    if (window.FSVueAppReady) {
      window.setRefreshVueRoot && window.setRefreshVueRoot(false);
    }

    // TODO: Need to change the pathname like route name.
    var href = window.location.href;
    var pathname = window.location.pathname;

    if(pathname.indexOf('/a/') == -1) {
      var modules = ["tickets", "problems", "changes", "releases"];
      var splitter = pathname.split("/");

      var ticketId = parseInt(splitter[3]);

      if(modules.indexOf(splitter[2]) > -1 && !isNaN(ticketId) && typeof ticketId === "number") {
        splitter[3] = "details";
        pathname = splitter.join("/");
      }

      //Should be fired for only non-ember modules
      window.FW_RUM_SSR_ADAPTER.resolveRouteTransition(href, pathname)
    }

    var container = extractContainer(data, xhr, options)

    if (!container.contents) {
      locationReplace(container.url)
      return
    }
    pjax.state = {
      id: options.id || uniqueId(),
      url: container.url,
      title: container.title,
      container: context.selector,
      timeout: options.timeout,
      data: $(options.target).data()
    }
    for (var key in pjax.state.data) {
      if (pjax.state.data.hasOwnProperty(key)) {
            var obj = pjax.state.data[key];
            if($.type(obj) == 'object')
            {
              pjax.state.data[key] = '';
            }
        }
    }
    if (options.push || options.replace) {
      try
      {
        window.history.replaceState(pjax.state, container.title, container.url)
      }
      catch(err)
      {
        window.location = container.url;
      }
    }
    if (container.title) document.title = container.title
    context.html(container.contents)

    // Scroll to top by default
    if (typeof options.scrollTo === 'number')
      $(window).scrollTop(options.scrollTo)

    // Google Analytics support
    if ( (options.replace || options.push) && window._gaq )
      _gaq.push(['_trackPageview'])

    // If the URL has a hash in it, make sure the browser
    // knows to navigate to the hash.
    if ( hash !== '' ) {
      // Avoid using simple hash set here. Will add another history
      // entry. Replace the url with replaceState and scroll to target
      // by hand.
      //
      //   window.location.hash = hash
      var url = parseURL(container.url)
      url.hash = hash

      pjax.state.url = url.href
      window.history.replaceState(pjax.state, container.title, url.href)

      var target = $(url.hash)
      if (target.length) $(window).scrollTop(target.offset().top)
    }

    fire('pjax:success', [data, status, xhr, options])
  }


  // Initialize pjax.state for the initial page load. Assume we're
  // using the container and options of the link we're loading for the
  // back button to the initial page. This ensures good back button
  // behavior.
  if (!pjax.state) {
    var pjax_data = null;
    if(Fjax.pjax_parallel_request != null)
    {
      pjax_data = Fjax.pjax_parallel_request;
      Fjax.pjax_parallel_request = null;
    }
    pjax.state = {
      id: uniqueId(),
      url: window.location.href,
      title: document.title,
      container: context.selector,
      timeout: options.timeout,
      data: pjax_data
    }
    cacheBackData.push(pjax_data);
    window.history.replaceState(pjax.state, document.title)
  }

  cacheBackData.push($(target).data());

  // Cancel the current request if we're already pjaxing
  var xhr = pjax.xhr
  if ( xhr && xhr.readyState < 4) {
    if(cancelPopstate)
    {
      xhr.onreadystatechange = $.noop
      xhr.abort()
    }
    else
    {
      cancelClick = true;
      xhr.onreadystatechange = $.noop;
      xhr.abort();
    }
  }
  else
  {
    cancelClick = false;
    cancelPopstate = false;
  }

  pjax.options = options
  var xhr = pjax.xhr = $.ajax(options)
  if (xhr.readyState > 0) {
    if (options.push && !options.replace) {
      // Cache current container element before replacing it
      cachePush(pjax.state.id, '1');
      if(cancelPopstate || cancelClick)
      {
        window.history.replaceState(null, "", stripPjaxParam(options.requestUrl))
        cancelPopstate = false;
        cancelClick = false;
      }
      else
      {
        window.history.pushState(null, "", stripPjaxParam(options.requestUrl))
      }

    }

    fire('pjax:start', [xhr, options])
    fire('pjax:send', [xhr, options])
  }
  return pjax.xhr
}

// Public: Reload current page with pjax.
//
// Returns whatever $.pjax returns.
function pjaxReload(container, options) {
  var defaults = {
    url: window.location.href,
    push: false,
    replace: true,
    scrollTo: false
  }

  return pjax($.extend(defaults, optionsFor(container, options)))
}

// Internal: Hard replace current state with url.
//
// Work for around WebKit
//   https://bugs.webkit.org/show_bug.cgi?id=93506
//
// Returns nothing.
function locationReplace(url) {
  window.history.replaceState(null, "", "#")
  window.location.replace(url)
}

// popstate handler takes care of the back and forward buttons
//
// You probably shouldn't use pjax on pages with other pushState
// stuff yet.
function onPjaxPopstate(event) {
  var state = event.state
  var url = '';

  if (state) {
    url = state.url || state.path || state.current || '';
  }

  // defaulting to current page pathname
  url = url || window.location.pathname;
  // Removes the ember layout while hitting back/forward when moving from ember to non-ember page
  if (!url.includes('/a/') && window.FSAppInstance) {
    var gatewayService = window.FSAppInstance.gatewayService;
    gatewayService.set('refreshComponent', false);
  }

  // Handles react app while hitting back/forward when moving from react to non-react page
  if (!url.includes('/b/') && window.FSReactAppReady) {
    window.setRefreshReactRoot && window.setRefreshReactRoot(false);
  }

  // Handles vue app while hitting back/forward when moving from vue to non-vue page
  if (!url.includes('/itam/') && window.FSVueAppReady) {
    window.setRefreshVueRoot && window.setRefreshVueRoot(false);
  }

  // NOTE: Will reload the page if it's an Ember page. Because we have an issue with the PJAX.
  if (state && state.container && !url.include('/a/') && !url.include('/b/') && !url.include('/itam/')) {
    if($.browser.opera)
    {
      window.location.href = state.url;
    }

    // This will remove the ember layout while hitting back/forward
    var emberAppInstance = window.FSAppInstance;

    if(emberAppInstance) {
      var gatewayService = emberAppInstance.gatewayService;
      gatewayService.set('refreshComponent', false);
    }

    // Langing to Dashboard -> Ember-module -> Admin -> Any full page reload modeul like "Tags" -> Ember-module -> dashboard.
    // Hit browser back, it will return the ember module("#ember-body-container") state, So the container is getting wrong.
    // Here we will strict the container as "#body-container".

    // var container = $(state.container);
    var container = $('#body-container');
    if (container.length) {
      var contents = cacheMapping[state.id]

      if (pjax.state) {
        // Since state ids always increase, we can deduce the history
        // direction from the previous state.
        var direction = pjax.state.id < state.id ? 'forward' : 'back';
        // Cache current container before replacement and inform the
        // cache which direction the history shifted.
        cachePop(direction, pjax.state.id,'1');
        $.xhrPool_Abort();

      }

      var popstateEvent = $.Event('pjax:popstate', {
        state: state,
        direction: direction
      })

      cancelPopstate = true;
      container.trigger(popstateEvent);
      var options = {
        id: state.id,
        data: state.data,
        url: state.url,
        container: container,
        push: false,
        timeout: state.timeout,
        scrollTo: false
      }
        pjax(options);
      // Force reflow/relayout before the browser tries to restore the
      // scroll position.
      container[0].offsetHeight
    } else {
      locationReplace(location.href)
    }
  }
  // else {
    // If we do the else case here to handle the ember transition, we are facing the max-callstack error.
    //
    // SCENARIO: If the URL contain the hash(#) then the popstate event will be called and the code will
    // comes to the else part again it will call "locationReplace(location.href)" recursively and it max-callstack error.
    // Better we can check a seprate if condition for ember path. Below we have checked it.
  // }

  // on popstate.pjax trigger, comparing current & next url to check if page need refresh or just transition,
  const prevUrl = window.pjaxCurrentUrl;
  const bothEmber = prevUrl && url && prevUrl.includes('/a/') && url.includes('/a/');
  const bothReact = prevUrl && url && prevUrl.includes('/b/') && url.includes('/b/');
  const bothVue = prevUrl && url && prevUrl.includes('/itam/') && url.includes('/itam/');
  const bothLegacy = prevUrl && url && !prevUrl.includes('/a/') && !prevUrl.includes('/b/') && !prevUrl.includes("/itam/") && !url.includes('/a/') && !url.includes('/b/') && !url.includes('/itam/');

  if (state && !bothEmber && !bothLegacy && !bothReact && !bothVue) {
    locationReplace(location.href);
  }
    // TODO: Need to fix this.
    // Commented the below logic to transition to ember modules while hitting the back/forward in browser.
    // Because, we faced issues in setting the active tab selection.

    // As of now, we are reloading the ember modules on back/forward.

    /*
    var emberAppInstance = window.FSAppInstance;

    // If the Ember APP Instance availabel in window object, then it will do the transition to the pages.
    if(emberAppInstance) {
      var service = emberAppInstance.routerService;
      var link = jQuery( "[data-ember-transition='" + service.currentRouteName + "']")[0]

      // If the link element is null, will reload the page. Because it is difficult to set the
      // active state in the Navigation bar. For the only reason, we are reloading the whole page to set the active state
      // in the NAV bar.

      if(link) {
        var gatewayService = emberAppInstance.gatewayService;

        // While doing the back/forward, we need to set the active tab selection as like the rails pages(PJAX).
        // Here we are doing Ember Route transition, so we need to retain all the selection and active state
        // like an existing PJAX request.
        setActiveClassForNav(link);
        setSelectedTab(service.currentRouteName);

        service._router.currentState.router.refresh();

        $('#ember-body-content').show();
        $('#body-container').hide().html('');

        gatewayService.set('refreshComponent', true);
      } else {
        locationReplace(location.href)
      }
    } else {
      locationReplace(location.href)
    }
    */
}

// Fallback version of main pjax function for browsers that don't
// support pushState.
//
// Returns nothing since it retriggers a hard form submission.
function fallbackPjax(options) {
  var url = $.isFunction(options.url) ? options.url() : options.url,
      method = options.type ? options.type.toUpperCase() : 'GET'

  var form = $('<form>', {
    method: method === 'GET' ? 'GET' : 'POST',
    action: url,
    style: 'display:none'
  })

  if (method !== 'GET' && method !== 'POST') {
    form.append($('<input>', {
      type: 'hidden',
      name: '_method',
      value: method.toLowerCase()
    }))
  }

  var data = options.data
  if (typeof data === 'string') {
    $.each(data.split('&'), function(index, value) {
      var pair = value.split('=')
      form.append($('<input>', {type: 'hidden', name: pair[0], value: pair[1]}))
    })
  } else if (typeof data === 'object') {
    for (key in data)
      form.append($('<input>', {type: 'hidden', name: key, value: data[key]}))
  }

  $(document.body).append(form)
  form.submit()
}

// Internal: Generate unique id for state object.
//
// Use a timestamp instead of a counter since ids should still be
// unique across page loads.
//
// Returns Number.
function uniqueId() {
  return (new Date).getTime()
}

// Internal: Strips _pjax param from url
//
// url - String
//
// Returns String.
function stripPjaxParam(url) {
  return url
    .replace(/\?_pjax=[^&]+&?/, '?')
    .replace(/_pjax=[^&]+&?/, '')
    .replace(/[\?&]$/, '')
}

// Internal: Parse URL components and returns a Locationish object.
//
// url - String URL
//
// Returns HTMLAnchorElement that acts like Location.
function parseURL(url) {
  var a = document.createElement('a')
  a.href = url
  return a
}

// Internal: Build options Object for arguments.
//
// For convenience the first parameter can be either the container or
// the options object.
//
// Examples
//
//   optionsFor('#container')
//   // => {container: '#container'}
//
//   optionsFor('#container', {push: true})
//   // => {container: '#container', push: true}
//
//   optionsFor({container: '#container', push: true})
//   // => {container: '#container', push: true}
//
// Returns options Object.
function optionsFor(container, options) {
  // Both container and options
  if ( container && options )
    options.container = container

  // First argument is options Object
  else if ( $.isPlainObject(container) )
    options = container

  // Only container
  else
    options = {container: container}

  // Find and validate container
  if (options.container)
    options.container = findContainerFor(options.container)

  return options
}

// Internal: Find container element for a variety of inputs.
//
// Because we can't persist elements using the history API, we must be
// able to find a String selector that will consistently find the Element.
//
// container - A selector String, jQuery object, or DOM Element.
//
// Returns a jQuery object whose context is `document` and has a selector.
function findContainerFor(container) {
  container = $(container)

  if ( !container.length ) {
    throw "no pjax container for " + container.selector
  } else if ( container.selector !== '' && container.context === document ) {
    return container
  } else if ( container.attr('id') ) {
    return $('#' + container.attr('id'))
  } else {
    throw "cant get selector for pjax container!"
  }
}

// Internal: Filter and find all elements matching the selector.
//
// Where $.fn.find only matches descendants, findAll will test all the
// top level elements in the jQuery object as well.
//
// elems    - jQuery object of Elements
// selector - String selector to match
//
// Returns a jQuery object.
function findAll(elems, selector) {
  return elems.filter(selector).add(elems.find(selector));
}

// Internal: Extracts container and metadata from response.
//
// 1. Extracts X-PJAX-URL header if set
// 2. Extracts inline <title> tags
// 3. Builds response Element and extracts fragment if set
//
// data    - String response data
// xhr     - XHR response
// options - pjax options Object
//
// Returns an Object with url, title, and contents keys.
function extractContainer(data, xhr, options) {
  var obj = {}

  // Prefer X-PJAX-URL header if it was set, otherwise fallback to
  // using the original requested url.
  obj.url = stripPjaxParam(xhr.getResponseHeader('X-PJAX-URL') || options.requestUrl)

  // Attempt to parse response html into elements
  var $data = $(data)
  if ($data.is('html')) {
      var $head = $data.find('head').first();
      var $body = $data.find('body').first();

  } else {
    var $head = $body = $data
  }

  // If response data is empty, return fast
  if ($body.length === 0)
    return obj

  // If there's a <title> tag in the header, use it as
  // the page's title.
  obj.title = findAll($head, 'title').last().text()

  if (!/<html/i.test(data)) {
    obj.contents = $body
  } else if (! $data.is('html')) {
    //If none of top level tags are HTML, continue
    obj.contents = $body
  }

  // Clean up any <title> tags
  if (obj.contents) {
    // Remove any parent title elements
    obj.contents = obj.contents.not('title')

    // Then scrub any titles from their descendents
    obj.contents.find('title').remove()
  }

  // Trim any whitespace off the title
  if (obj.title) obj.title = $.trim(obj.title)

  return obj
}

// Internal: History DOM caching class.
var cacheMapping      = {}
var cacheForwardStack = []
var cacheBackStack    = []
var cacheBackData = []
var cancelPopstate = false;
var cancelClick = false;


// Push previous state id and container contents into the history
// cache. Should be called in conjunction with `pushState` to save the
// previous container contents.
//
// id    - State ID Number
// value - DOM Element to cache
//
// Returns nothing.
function cachePush(id, value) {

  cacheMapping[id] = value
  // Remove all entires in forward history stack after pushing
  // a new page.
  while (cacheForwardStack.length)
  {
    delete cacheMapping[cacheForwardStack.shift()]
  }

  // Trim back history stack to max cache length.
  while (cacheBackStack.length > pjax.defaults.maxCacheLength)
  {
    delete cacheMapping[cacheBackStack.shift()]
  }

}


// Shifts cache from directional history cache. Should be
// called on `popstate` with the previous state id and container
// contents.
//
// direction - "forward" or "back" String
// id        - State ID Number
// value     - DOM Element to cache
//
// Returns nothing.
function cachePop(direction, id, value) {
  var pushStack, popStack , style_list;

  cacheMapping[id] = value

  if (direction === 'forward') {
    pushStack = cacheBackStack
    popStack  = cacheForwardStack
  } else {
    pushStack = cacheForwardStack
    popStack  = cacheBackStack
  }

  pushStack.push(id)
  if (id = popStack.pop())
    delete cacheMapping[id]
}

// Install pjax functions on $.pjax to enable pushState behavior.
//
// Does nothing if already enabled.
//
// Examples
//
//     $.pjax.enable()
//
// Returns nothing.
function enable() {
  $.fn.pjax = fnPjax
  $.pjax = pjax
  $.pjax.enable = $.noop
  $.pjax.disable = disable
  $.pjax.click = handleClick
  $.pjax.submit = handleSubmit
  $.pjax.reload = pjaxReload
  $.pjax.defaults = {
    timeout: 650,
    push: true,
    replace: false,
    type: 'GET',
    dataType: 'html',
    scrollTo: 0,
    maxCacheLength: 20
  }
  $(window).bind('popstate.pjax', onPjaxPopstate)
}

// Disable pushState behavior.
//
// This is the case when a browser doesn't support pushState. It is
// sometimes useful to disable pushState for debugging on a modern
// browser.
//
// Examples
//
//     $.pjax.disable()
//
// Returns nothing.
function disable() {
  $.fn.pjax = function() { return this }
  $.pjax = fallbackPjax
  $.pjax.enable = enable
  $.pjax.disable = $.noop
  $.pjax.click = $.noop
  $.pjax.submit = $.noop
  $.pjax.reload = function() { window.location.reload() }

  $(window).unbind('popstate.pjax', onPjaxPopstate)
}


// Add the state property to jQuery's event object so we can use it in
// $(window).bind('popstate')
if ( $.inArray('state', $.event.props) < 0 )
  $.event.props.push('state')

 // Is pjax supported by this browser?
$.support.pjax =
  window.history && window.history.pushState && window.history.replaceState &&
  // pushState isn't reliable on iOS until 5.
  !navigator.userAgent.match(/((iPod|iPhone|iPad).+\bOS\s+(?:[1-4](?:_\d+)?)(?!\d)|WebApps\/.+CFNetwork)/)

$.support.pjax ? enable() : disable()

})(jQuery);