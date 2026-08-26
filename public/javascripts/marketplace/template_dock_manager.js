var context = 0;
var TemplateDockManager   = ProtoClass.create({
  initialize: function(extensionsEl, customMsgs, tabName) {
    this.extensionsWrapper = extensionsEl;
    this.customMessages = customMsgs;
    this.progressInterval;
    this.tabName = tabName;
    this.isSearched = false;
    this.appName;
    this.extensionId = jQuery('#app-window').attr('data-extension_id');
    this.developedBy;
    this.marketplaceAdapter = this.marketplaceAdapter || new MarketplaceAdapter();
    this.marketplaceManager = this.marketplaceManager || new MarketplaceManager(this.marketplaceAdapter.getAdapter("custom_iparam"));
    this.appInstance;
    this.action;
    this.pollRetryLimit = customMsgs.accApiPollRetryLimit;
    this.isAppBrowserOpened = false;
    this.accApiPollInterval = customMsgs.accapi_poll_interval;
    this.frshParent;

    this.loggerOptions = {
      status: {
        IN_PROGRESS: 202,
        OK: 200,
        NO_CONTENT: 204
      },
      messages: {
        NO_LOGS_FOUND: I18n.t('js_translations.marketplace.serverless.no_logs_found'),
        ERROR_FETCHING_LOGS: I18n.t('js_translations.marketplace.serverless.error_fetching_logs'),
        TAKING_TOO_LONG: I18n.t('js_translations.marketplace.serverless.taking_too_long'),
        FOUND_LOGS: I18n.t('js_translations.marketplace.serverless.found_logs'),
        LOADING: I18n.t('js_translations.marketplace.serverless.loading')
      },
      count: 12,
      logsAPIPollInterval: 5000
    };
    this.bindTemplateEvents();
    this.setupCarousel();
  },
  bindTemplateEvents: function(){
    jQuery(document).on("click.tmpl_events", ".fplugs-box,.backbtn, .show_btn" , this.loadAppInfo.fs_bindAsEventListener(this))
  },
  setupCarousel: function(){
    jQuery("#screenshotsCarousel").livequery("#screenshotsCarousel", function(){
      jQuery("#screenshotsCarousel").carousel({
        pause: true,
        interval: false
      });
      jQuery(this).on('slid', function (e) {
        var item = jQuery('#screenshotsCarousel .carousel-inner .item.active');
        // Deactivate all nav links
        jQuery('.slider-thumbs li').removeClass('active');
        //to activate the nav link based on slide
        var index = item.index() + 1;
        jQuery('.slider-thumbs li:nth-child(' + index + ')').addClass('active');
        jQuery(".carousel-dot.active").removeClass("active");
        jQuery('.carousel-indicators li:nth-child(' + index + ')').addClass('active');
      });
    });
  },
  showLoader: function(){
    jQuery(this.extensionsWrapper).empty();
    jQuery(this.extensionsWrapper).append('<div class="sloading loading-block"></div>');
  },

  loadAppInfo: function(e){
    e.preventDefault();
    e.stopPropagation();
    var el = jQuery(e.currentTarget);
    var viewInfo = el.attr("data-view");
    if (viewInfo === 'orchestration' || viewInfo === 'saas' || viewInfo === 'workflow') {
      return this.showGalleryView(el, viewInfo);
    } else {
      jQuery(this.extensionsWrapper).removeClass("gallery");
    }

    if(jQuery(el).hasClass("closable")){
      e.preventDefault();
      e.stopPropagation();
    }
    else{
      var ele = jQuery(el);
      this.getAppInfo(ele, false);
    }
  },

  showGalleryView: function(element, viewType) {

    var extensionId = element.attr("data-ext-id");
    var marketplaceManager = window.marketplaceV2 && window.marketplaceV2.marketplaceManager;
    if(marketplaceManager) {
      this.showLoader();
      var frame = marketplaceManager.getGallery({
        encryptedParam : window.marketplace_attributes.marketplace_encrypted_param, 
        initialRoute: 'app',
        option: {
          id:extensionId
        }
      });
      jQuery(this.extensionsWrapper).addClass("gallery-view");
      setTimeout(() => {
        jQuery(this.extensionsWrapper)
        .append(frame.iframeElement);
        this.setupEventListner(frame)
      });
    }
    return
  },
  setupEventListner: function(frame) {
    frame.iframeElement.onload = () => {
      //Remove loader once the mkp ui load's
      jQuery('.loading-block').remove();
      // NOTE: MKP initilialization for galleryEventExchange type does not require workspace ids to be passed
      var adapter = {
        eventHandler: window.marketplaceV2 && window.marketplaceV2.marktplaceEventHandler,
        iframeId: 'gallery-frame', // Note: it's unique GALLERY_FRAME_ID used across v2 adapter, neo marketplace popup
        type: "galleryEventExchange",
      };
      var marketplaceEventManager = new MarketplaceManager(adapter);
      marketplaceEventManager.setupChannel();
    };
  },
})