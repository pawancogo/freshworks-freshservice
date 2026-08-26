var _flattenArray = Array.prototype.concat;
var MarketplaceAdapter = ProtoClass.create({
  initialize: function initialize() {
    this.dataAPI = new DataAPI();
    this.interfaceAPI = new InterfaceAPI();
    this.eventAPI = new EventAPI();
    this.pageType = null;
  },
  getMarketplaceSku: function getMarketplaceSku() {
    const accountSku = account_attributes.cloud_type;
    const isD42Enabled = window.ACCOUNT_ATTRIBUTES && 
                         window.ACCOUNT_ATTRIBUTES.bootstrap && 
                         window.ACCOUNT_ATTRIBUTES.bootstrap.temp_features && 
                         window.ACCOUNT_ATTRIBUTES.bootstrap.temp_features['itam_powered_from_device42'];
    
    if (accountSku === 'itsm' && isD42Enabled) {
      return 'freshservice_' + accountSku + '_d42';
    }
    
    return 'freshservice_' + accountSku;
  },
  getLocations: function getLocations() {
    var placeholders = _flattenArray.apply([], Object.values(MarketplaceConstants.LOCATIONS || {}));
    var view_ports = MarketplaceConstants.LOCATIONS_WITH_VIEW_PORT;

    // Array.prototype.reduce is overwritten. So, using Array.prototype.reduceRight.
    placeholders = placeholders.reduceRight(function(result, placeholder) {
      result[placeholder] = {
        services: [],
        hasViewport: (jQuery.inArray(placeholder, view_ports) > -1)
      };

      if (placeholder == MarketplaceConstants.CUSTOM_IPARAM)
        return result;

      result[placeholder].services = ['EventAPI', 'InterfaceAPI', 'DataAPI'];
      return result;
    }, {});

    placeholders.overlay = {
      services: ['DataAPI']
    };

    return placeholders;
  },
  addWorkspaceIds: function addWorkspaceIds(adapterAttributes) {
    if (window.marketplace_attributes.workspace_level_app_installation_enabled) {
      adapterAttributes.workspaceIds = window.marketplace_attributes.workspace_ids || [];
    }
  },

  getOrganisationUrl: function getOrganisationUrl() {
    return 'https://' + account_attributes.organisation_domain + '/';
  },

  getAdapter: function getAdapter(pageType) {
    var self = this;
    this.pageType = pageType || page_type;

    /**
     *  jQuery used here is very old and the promise it returns 
     *  doesnt conform to ES6 standard. So we are wrapping it with
     *  the promise in the window which is hopefully polyfilled to
     *  meet the standard.
     */
    function wrappedAJAX(options) {
      return new Promise(function(resolve, reject) {
        var request = jQuery.ajax(options);
        request.done(resolve);
        request.fail(reject);
      });
    }

    function getAttribute(attribute) {
      var result = self.dataAPI.get(attribute);

      if (result.error) {
        return Promise.reject({ message: result.error });
      }

      return Promise.resolve(result);
    }

    function interface(args) {
      // The second argument is applicable only for showModal.
      var instance = args.instance || {};
      var result = self.interfaceAPI[args.method](args.options, instance.element);

      // Interface returned promise. Pass it on.
      if (result && typeof result.then === 'function') {
        return result;
      }

      // Interface returned boolean. Resolve/Reject accordingly.
      if (typeof result === 'boolean') {
        if (result) {
          return Promise.resolve();
        }

        return Promise.reject();
      }

      // Interface returned nothing. Resolve always.
      return Promise.resolve();
    }

    // Define property defines new object or modify existing object
    function _defineProperty(obj, key, value) {
      if (key in obj) {
        Object.defineProperty(obj, key, { value: value, enumerable: true, configurable: true, writable: true });
      } else {
        obj[key] = value;
      }
      return obj;
    }

    function getEvents() {
      const eventPageMap = Object.values(MarketplaceConstants.eventNameMap || {});
      return eventPageMap.reduceRight(function(result, event) {
        result = _flattenArray.apply(result, Object.values(event || {}));
        return result;
      }, []);
    }

    var defaultValues = {
      Promise: window.Promise,
      ajax: wrappedAJAX,
      csrfToken: ItilUtil.getCSRFToken(),
      apiKey: window.marketplace_attributes.mkp_api_key,
      authToken: window.marketplace_attributes.mkp_auth_token,
      region: window.marketplace_attributes.mkp_region,
      galleryURL: window.location.origin + '/integrations/applications',
      // 'page' is deprecated. will leave it here for now. will get kicked out soon.
      page: this.pageType,
      modelID: context,
      product: 'freshservice',
      locations: this.getLocations(),
      accountID: account_attributes.account_id,
      domain: window.location.origin,
      org: this.getOrganisationUrl(),
      getAttribute: getAttribute,
      interface: interface,
      interceptableEvents: [],
      overlays: ['showModal'],
      interceptTimeout: MarketplaceConstants.INTERCEPT_EVENT_TIMEOUT,
      theme: window.marketplace_attributes.theme,
      sku: this.getMarketplaceSku()
    };

    this.addWorkspaceIds(defaultValues);

    if (this.pageType == MarketplaceConstants.CUSTOM_IPARAM) {
      return _defineProperty(defaultValues, 'isInstall', true);
    }

    return _defineProperty(defaultValues, 'events', getEvents());
  },
  getGalleryAdapter: function () {
    /**
     *  jQuery used here is very old and the promise it returns 
     *  doesnt conform to ES6 standard. So we are wrapping it with
     *  the promise in the window which is hopefully polyfilled to
     *  meet the standard.
     */
         function wrappedAJAX(options) {
          return new Promise(function(resolve, reject) {
            var request = jQuery.ajax(options);
            request.done(resolve);
            request.fail(reject);
          });
        }

      /**
       * 
       * This method is called by fresh parent when app gallery load is triggered from Neo bar
       * It is to make pjax load of gallery page instead of full page load to optimize the performance of gallery load 
       * 
       * @param {*} opts - route query params sent by marketplace
       */
        function _redirectToGallery(opts) {
          // If gallery is first initialized from legacy page, route will not be present and route query params will also be not set 
          // Thus irrespective of selection, page will redirect to installed-apps section of gallery always. 
          // To avoid that, route options returned from marketplace will be used to set the controller params while initialising gallery
          var toSameGalleryRoute = _.isEqual(window.galleryQueryParams, opts);
          window.galleryQueryParams = opts;

          var marketplaceAppsController;
          if (window.FSAppInstance) {
            marketplaceAppsController = window.FSAppInstance.marketplaceAppsController;
            var isNavigatingToSameRoute = marketplaceAppsController && marketplaceAppsController.galleryInstance && toSameGalleryRoute
            var currentWorkspaceId = window.ACCOUNT_ATTRIBUTES.bootstrap.current_workspace_id;

            // Issue 1 :
            // Neobar click (gallery home) -> any other page -> neobar click of same route (gallery home) - 
            // page will not redirect to gallery since route change for gallery didn't happen in mkp side even though in product side it changed
            // hence manually redirecting with full reload if mkp route stays same while navigating between other pages in product

            // Issue 2:
            // Workspace switcher breadcrum <Uicomponents:Workspace::Breadcrum> requires current workspace Id to construct switcher
            // On freshly logging in to freshservice and landing on any ember non admin pages, currentWorksaceId is not set in current-account service.
            // When landing directly on mkp pages from noebar(pjax) in the above scenario breaks page due to invalid workspace id value (0)
            // To avoid this, doing full load here since full load retriggers ember_helper and values in current account service will be updated

            var isInEmberPage = window.location.pathname.includes('/a/');
            var isInGallery = window.location.pathname.includes('/a/admin/marketplace');
            var mkpIframeElement = document.querySelector('.marketplace-gallery-content iframe#gallery-frame');
            var isInNativeIntegration = mkpIframeElement && mkpIframeElement.src.includes('/integrations/');
            
            if (isNavigatingToSameRoute && isInEmberPage && !isInGallery) {
              window.FSAppInstance.routerService.transitionTo('admin.marketplace.apps', { queryParams: opts });
              initWorkspaceSwitcher();
              return;
            }

            if ((isNavigatingToSameRoute && (!isInEmberPage || isInGallery)) || !currentWorkspaceId || isInNativeIntegration) {
              var anchor = document.createElement('a');
              let params = new URLSearchParams(opts).toString();
              let url =  '/a/admin/marketplace/gallery?' + params;
              anchor.setAttribute('href', url);
              anchor.click();
              return;
            }
          }
          
          var anchor = document.createElement('a')
          anchor.setAttribute('href', '/a/admin/marketplace/gallery');
          anchor.setAttribute('class', 'mkp-gallery-pjax-anchor-element');
          anchor.setAttribute('data-pjax', '#ember-body-content');
          anchor.setAttribute('data-ember-transition', 
                                JSON.stringify({
                                  'name': 'admin.marketplace.apps.index',
                                  'options': {queryParams: opts}
                                })
                              );
          document.body.appendChild(anchor);
          anchor.click();
          document.body.removeChild(anchor);

          // If gallery is already initialized, use redirect method from freshparent instead of initializing gallery again
          if (marketplaceAppsController && marketplaceAppsController.galleryInstance) {
            marketplaceAppsController.triggerRedirectInsideGallery();
          }
           
          initWorkspaceSwitcher();
        }

        function initWorkspaceSwitcher() {
          // workspace switcher loading begins
          if(window.wsAccountData) {
            $LAB.script(LAB_URL_LIST["workspace_switcher"]).wait(function(){
              window.workspaceSwitcherInstance = new Workspace(window.wsAccountData);
              jQuery('#workspace-switcher-container').removeClass('hide');
            });
          }
          // workspace switcher loading ends
        }

    var defaultValues = {
      Promise: window.Promise,
      ajax: wrappedAJAX,
      csrfToken: ItilUtil.getCSRFToken(),
      apiKey: window.marketplace_attributes.mkp_api_key,
      authToken: window.marketplace_attributes.mkp_auth_token,
      region: window.marketplace_attributes.mkp_region,
      galleryURL: window.location.origin + '/a/admin/marketplace/gallery',
      isAdmin: window.marketplace_attributes.isAdmin || false,
      // 'page' is deprecated. will leave it here for now. will get kicked out soon.
      page: 'full_page',
      product: 'freshservice',
      locations: [],
      accountID: account_attributes.account_id,
      domain: window.location.origin,
      org: this.getOrganisationUrl(),
      interceptableEvents: [],
      overlays: [],
      interceptTimeout: MarketplaceConstants.INTERCEPT_EVENT_TIMEOUT,
      pod: window.marketplace_attributes.pod,
			account: account_attributes.account_id,
			tenant: window.marketplace_attributes.tenant_id,
			iframeID: 'gallery-frame',
      theme: window.marketplace_attributes.theme,
      redirectToGallery: _redirectToGallery,
      sku: this.getMarketplaceSku()
    };

    this.addWorkspaceIds(defaultValues);

    return defaultValues;
  }
});