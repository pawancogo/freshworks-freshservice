window.initDynamicBannerUtils = function () {
   
  window.DynamicBannerUtils = {};
  DynamicBannerUtils.bannerData = {};

  // Centralized Copilot PLG Metrics Logger
  // Used for tracking copilot banner instrumentation events
  DynamicBannerUtils.CopilotMetrics = {
    logEvent: function(eventType, payload) {
      if (window.API_V2_PATH) {
        jQuery.ajax({
          url: window.API_V2_PATH + '/metrics/single_click_copilot_license_assignment/' + eventType,
          type: 'POST',
          contentType: 'application/json',
          data: JSON.stringify(payload || {})
        });
      }
    },
    bannerShown: function() {
      this.logEvent('banner_shown');
    },
    bannerCancelled: function() {
      this.logEvent('banner_cancelled');
    },
    sliderOpened: function(source) {
      this.logEvent('slider_opened', { source: source });
    }
  };

  // Don't render the banners if onboarding header is present
  if(jQuery('.dynamic-banner-container').hasClass('onboarding-header-visible')) {
    return;
  } 

  DynamicBannerUtils.fetchBannersData = function () {
    privateApiAjax({
      url: API_V2_PATH + "/banner",
      type: 'GET',
      dataType: 'JSON',
      success: function (bannerData) {
        DynamicBannerUtils.bannerData = bannerData;
        DynamicBannerUtils.renderBannerTemplates();
        DynamicBannerUtils.updateBannerHeight();
      }
    });
  }

  DynamicBannerUtils.renderBannerTemplates = function () {
    
    
    if (window.userEmailNotVerified) {
      var customActivationBanner = localStorage.getItem('custom-activation-banner');
      if (customActivationBanner) {
        var today = moment(new Date).format('YYYY-MM-DD');
        var userActivatioBannerId = '13';
        DynamicBannerUtils.emailVerificationRemindLaterExpired = moment(today).isAfter(customActivationBanner);
        var hiddenBanners = ItilUtil.localstorage.get('seenBanners') ? JSON.parse(ItilUtil.localstorage.get('seenBanners')) : []
        if (DynamicBannerUtils.emailVerificationRemindLaterExpired && hiddenBanners.includes(userActivatioBannerId)) {
          var filteredHiddenBanners = hiddenBanners.filter(function (elem){
            return elem != userActivatioBannerId
          });
          ItilUtil.localstorage.set('seenBanners', filteredHiddenBanners);
        }
      }
    }
    
    var hiddenBanners = ItilUtil.localstorage.get('seenBanners') ? JSON.parse(ItilUtil.localstorage.get('seenBanners')) : []
    //exculde already hidden banners in localstorage and re-render
    filterData = this.bannerData.bannerList.filter(function (bannerObj, index) {
      var accountTypeFilter = true;
      if (bannerObj.filterParams && bannerObj.filterParams.account_state) {
          accountTypeFilter = bannerObj.filterParams.account_state.includes(window.account_attributes.account_type);
      }
      return hiddenBanners.indexOf(String(bannerObj.index)) === -1 && accountTypeFilter
    })

    var subbannerData = filterData.concat();
    subbannerData.shift();
   
    /*get hbs template and attach it to banner*/
    var bannerTemplate = HBSUtils.getTemplate('dynamic_banner/dy_banner_content')({
      bannerData: subbannerData,
      mainBanner: filterData[0],
      activeIndex: this.bannerData.index,
      dewFreddyIconEnabled: window.dewFreddyIconEnabled || false
    });

    var hasBannerContent = filterData.length > 0;

    jQuery(".dynamic-banner-container")
      .html(hasBannerContent ? bannerTemplate : "")
      .toggleClass('has-content', hasBannerContent);

    // Instrumentation: Log copilot banner shown event
    DynamicBannerUtils.logCopilotBannerShown(filterData);

    DynamicBannerUtils.initDomEvents();
    DynamicBannerUtils.handleHiddenWarnings();
    
    if(window.userEmailNotVerified) {
      DynamicBannerUtils.handleUserActivationBanner();
    }

    if (window.mode !== 'classic-ui') {
      DynamicBannerUtils.initMutationObserver();
      setTimeout(function() {
        DynamicBannerUtils.previousBannerHeight = jQuery('#fs-dynamic-banner').outerHeight() || 0;
        DynamicBannerUtils.updateBannerCache();
        DynamicBannerUtils.updateTopNavForBanners();
      }, 100);
    } 

    // Triggering the event via native js, instead of using jQuery,
    // since vanilla JS event listener code cannot catch jQuery added/triggered events (jQuery can catch vanilla JS events)
    // and there can be native js code event listeners (in Ember code) for this. (`window.addEventListener('bannerLoaded', ...)`)
    const bannerLoadedEvent = ItilUtil.createBrowserNativeEvent('bannerLoaded');
    window.dispatchEvent(bannerLoadedEvent);
  }
    
  DynamicBannerUtils.updateBannerHeight = function () {
    if (document.getElementById('product-banner-style')) {
      document.getElementById('product-banner-style').remove();
    }
    var bannerHeight = window.mode === 'classic-ui' ? 0 : jQuery('#fs-dynamic-banner').outerHeight();
    if(bannerHeight) {
      const style = document.createElement('style');
      style.id = 'product-banner-style';
      style.innerHTML = `body { --fs-banner-height: ${bannerHeight}px; }`;
      document.head.appendChild(style);
    }
  }

  // Instrumentation: Log copilot banner shown event via API call
  DynamicBannerUtils.logCopilotBannerShown = function (filterData) {
    // Check if any banner in the filtered data is a copilot license banner
    var hasCopilotBanner = filterData.some(function (banner) {
      return banner.copilotLicenseBanner === true;
    });

    if (hasCopilotBanner) {
      DynamicBannerUtils.CopilotMetrics.bannerShown();
    }
  }

  DynamicBannerUtils.handleCloseBanner = function(_this) {
    // Check if the banner being closed is a copilot license banner
    var $closeButton = jQuery(_this);
    var isCopilotBanner = false;

    // Case 1: Main banner - close button is inside .banner-content
    var $bannerContent = $closeButton.closest('.banner-content');
    if ($bannerContent.length > 0) {
      isCopilotBanner = $bannerContent.find('.copilot-license-cta').length > 0;
    }

    // Case 2: Sub-banner in dropdown - close button is inside li
    if (!isCopilotBanner) {
      var $subBannerItem = $closeButton.closest('li');
      if ($subBannerItem.length > 0) {
        isCopilotBanner = $subBannerItem.find('.copilot-license-cta').length > 0;
      }
    }

    if (isCopilotBanner) {
      DynamicBannerUtils.CopilotMetrics.bannerCancelled();
    }

    DynamicBannerUtils.handleWarningClose('seenBanners', jQuery(_this).attr('data-index'));
    window.location.reload();
  }

  DynamicBannerUtils.handleUserActivationBanner = function(){
    var customActivationBannerReminder = jQuery('#fs-dynamic-banner #activation-banner-reminder');
    if (DynamicBannerUtils.emailVerificationRemindLaterExpired) {
      customActivationBannerReminder.hide();
    }
    else{
      customActivationBannerReminder.off('click').on('click', function() {
        localStorage.setItem("custom-activation-banner", moment(new Date).add('days',2).format('YYYY-MM-DD'));
        DynamicBannerUtils.handleCloseBanner(this);
      });
    }
  }

  DynamicBannerUtils.handleWarningClose = function (lsKey, bannerIndex) {
    /*if seen banners are emptry returns null and set empty array*/
    var allSeenBanners = ItilUtil.localstorage.get(lsKey) ? JSON.parse(ItilUtil.localstorage.get(lsKey)) : []
    allSeenBanners.push(bannerIndex);
    ItilUtil.localstorage.set(lsKey, allSeenBanners);
  }

  DynamicBannerUtils.deprecateHiddenBanners = function (bannerToDeprecate) {
    /*if seen banners are empty returns null and set empty array*/
    var currentHiddenBanners = ItilUtil.localstorage.get('seenBanners') ? JSON.parse(ItilUtil.localstorage.get('seenBanners')) : []
    currentHiddenBanners = _.map(currentHiddenBanners, function (i) {
      return parseInt(i)
    });
    var updatedHiddenBannerList = _.difference(currentHiddenBanners, bannerToDeprecate);
    ItilUtil.localstorage.set('seenBanners', updatedHiddenBannerList);
  }

  DynamicBannerUtils.unBindEvents = function (containerDom) {
    containerDom.find(".remove-delegate").off('click');
    containerDom.find(".dynamic-more").off('click')
    jQuery("#fs-dynamic-banner .close-notify").off('click');

    if (DynamicBannerUtils.mutationObserver) {
      DynamicBannerUtils.mutationObserver.disconnect();
      DynamicBannerUtils.mutationObserver = null;
    }
    
    if (DynamicBannerUtils.resizeObserver) {
      DynamicBannerUtils.resizeObserver.disconnect();
      DynamicBannerUtils.resizeObserver = null;
    }
    
    if (DynamicBannerUtils.scrollHandler) {
      window.removeEventListener('scroll', DynamicBannerUtils.scrollHandler);
      DynamicBannerUtils.scrollHandler = null;
    }
    
    if (DynamicBannerUtils.resizeHandler) {
      window.removeEventListener('resize', DynamicBannerUtils.resizeHandler);
      DynamicBannerUtils.resizeHandler = null;
    }
    
    if (DynamicBannerUtils.bannerCache) {
      DynamicBannerUtils.bannerCache = null;
    }
  }
  
  DynamicBannerUtils.initDomEvents = function () {
    var containerDom = jQuery("#fs-dynamic-banner");
    this.unBindEvents(containerDom);

    jQuery("#fs-dynamic-banner .close-notify").on('click', function (e) {
      e.stopPropagation();
      DynamicBannerUtils.handleCloseBanner(this);
    })

    //work around for Delegate when present inside toggle dropdown to trigger dynamic ajax
    if (jQuery(".read-more .remove-delegate").length) {
      jQuery(".remove-delegate").on('click', function (e) {
        e.preventDefault();
        jQuery(".remove-delegate").clone().appendTo(".delegate-handle")[0].click();
      })
    }

    //on successfull delegate reload page
    containerDom.find(".remove-delegate,.delegate-handle").on('ajax:success', function (evt, xhr, status) {
      location.reload();
    });

    jQuery('#fs-dynamic-banner .activation-link:not(.sent)').on('keypress click', function (e) {
      var $activationLinkElm = jQuery(this);
      var activationUrl = $activationLinkElm.data('activationUrl');
      var activationEmail = $activationLinkElm.data('activationEmail');
      jQuery.ajax({
        url: activationUrl,
        type: 'PUT',
        dataType: "JSON",
        success: function (data) {
          toastr.success(I18n.t('js_translations.dynamic_banner.activation_email_dynamic_banner_info'), '', {target: '#wrap'});
          jQuery('#fs-dynamic-banner #activation-banner-reminder').click();
        }
      });
    });

    ItilUtil.handleMainContentScript();
  }

  DynamicBannerUtils.initMutationObserver = function () {
    if (window.mode !== 'modern-ui') return;
    
    var bannerContainer = document.getElementById('fs-dynamic-banner');
    var themeBannerContainer = document.querySelector('.fs-theme-banner.inner-banner:not(.hide)');

    if (DynamicBannerUtils.mutationObserver) {
      DynamicBannerUtils.mutationObserver.disconnect();
    }

    DynamicBannerUtils.previousBannerHeight = jQuery('#fs-dynamic-banner').outerHeight() || 0;
    DynamicBannerUtils.mutationObserver = new MutationObserver(function(mutations) {
      mutations.forEach(function(mutation) {
        if (mutation.type === 'attributes') {
          var attributeName = mutation.attributeName;
          if (attributeName === 'style' || attributeName === 'class' || attributeName === 'data-scroll') {
            DynamicBannerUtils.updateTopNavForBanners();
          }
        }
      });
    });

    if (bannerContainer) {
      DynamicBannerUtils.mutationObserver.observe(bannerContainer, {
        attributes: true,
        attributeOldValue: true,
        childList: true,
        subtree: true,
        attributeFilter: ['style', 'class', 'data-scroll', 'transform']
      });
    }

    if (themeBannerContainer) {
      DynamicBannerUtils.mutationObserver.observe(themeBannerContainer, {
        attributes: true,
        attributeOldValue: true,
        childList: true,
        subtree: true,
        attributeFilter: ['style', 'class', 'data-scroll', 'transform']
      });
    }

    DynamicBannerUtils.initBannerResizeObserver();
    DynamicBannerUtils.initScrollListener();
    DynamicBannerUtils.initWindowResizeListener();
  }

  DynamicBannerUtils.initScrollListener = function () {
    if (window.mode === 'classic-ui') return;
    if (DynamicBannerUtils.scrollHandler) {
      window.removeEventListener('scroll', DynamicBannerUtils.scrollHandler);
    } 
    DynamicBannerUtils.updateBannerCache();
    
    var isScrolling = false;
    DynamicBannerUtils.scrollHandler = function() {
      if (!isScrolling) {
        requestAnimationFrame(function() {
          DynamicBannerUtils.updateTopNavForBanners();
          isScrolling = false;
        });
        isScrolling = true;
      }
    };

    window.addEventListener('scroll', DynamicBannerUtils.scrollHandler, { passive: true });
  }

  DynamicBannerUtils.initBannerResizeObserver = function () {
    if (window.mode === 'classic-ui') return;
    var bannerContainer = document.getElementById('fs-dynamic-banner');
    if (!bannerContainer) return;
    if (DynamicBannerUtils.resizeObserver) {
      DynamicBannerUtils.resizeObserver.disconnect();
    }
    if (typeof ResizeObserver !== 'undefined') {
      DynamicBannerUtils.resizeObserver = new ResizeObserver(function(entries) {
        entries.forEach(function(entry) {
          var currentHeight = entry.contentRect.height;
          var previousHeight = DynamicBannerUtils.previousBannerHeight || 0;
          if (Math.abs(currentHeight - previousHeight) > 1) {
            DynamicBannerUtils.onBannerHeightChange();
            DynamicBannerUtils.previousBannerHeight = currentHeight;
          }
        });
      });

      DynamicBannerUtils.resizeObserver.observe(bannerContainer);
    }
  }

  DynamicBannerUtils.initWindowResizeListener = function () {
    if (window.mode === 'classic-ui') return;
    if (DynamicBannerUtils.resizeHandler) {
      window.removeEventListener('resize', DynamicBannerUtils.resizeHandler);
    }
    DynamicBannerUtils.resizeHandler = DynamicBannerUtils.throttle(function() {
      var currentHeight = jQuery('#fs-dynamic-banner').outerHeight() || 0;
      var previousHeight = DynamicBannerUtils.previousBannerHeight || 0;
      if (Math.abs(currentHeight - previousHeight) > 1) {
        DynamicBannerUtils.onBannerHeightChange();
        DynamicBannerUtils.previousBannerHeight = currentHeight;
      }
    }, 100);

    window.addEventListener('resize', DynamicBannerUtils.resizeHandler, { passive: true });
  }

  DynamicBannerUtils.onBannerHeightChange = function () {
    if (window.mode === 'classic-ui') return;
    DynamicBannerUtils.updateBannerHeight();
    DynamicBannerUtils.updateBannerCache();
    DynamicBannerUtils.updateTopNavForBanners();
  }

  DynamicBannerUtils.throttle = function (func, limit) {
    var inThrottle;
    return function() {
      var args = arguments;
      var context = this;
      if (!inThrottle) {
        func.apply(context, args);
        inThrottle = true;
        setTimeout(function() { inThrottle = false; }, limit);
      }
    }
  }

  DynamicBannerUtils.updateBannerCache = function () {
    if (!DynamicBannerUtils.elementsCache) {
      DynamicBannerUtils.elementsCache = {
        lastTopPosition: -1
      };
    }
    
    var cache = DynamicBannerUtils.elementsCache;
    cache.banner = document.getElementById('fs-dynamic-banner');
    cache.themeBanner = document.querySelector('.fs-theme-banner.inner-banner:not(.hide)');
    cache.topNavElements = document.querySelectorAll('.top_nav_bg, .menu-list-container, .fd-menu, #ws-switcher-left-view-menu');
    
    cache.bannerHeight = cache.banner ? (jQuery(cache.banner).outerHeight() || 0) : 0;
    cache.themeBannerHeight = cache.themeBanner ? (jQuery(cache.themeBanner).outerHeight() || 0) : 0;
  }

  DynamicBannerUtils.calculateVisibleBannerHeight = function (bannerRect, bannerHeight) {
    if (bannerRect.top >= 0) {
      return bannerHeight;
    } else if (bannerRect.bottom <= 0) {
      return 0;
    } else {
      if (bannerRect.top > -5) {
        return bannerHeight;
      }
      return Math.max(0, Math.min(bannerHeight, bannerRect.bottom));
    }
  }

  DynamicBannerUtils.updateTopNavForBanners = function () {
    if (window.mode === 'classic-ui') return;
    if (!DynamicBannerUtils.elementsCache) {
      DynamicBannerUtils.updateBannerCache();
    }
    var cache = DynamicBannerUtils.elementsCache;
    if (!cache || !cache.topNavElements) return;
    
    var newTopPosition = 0;
    var bannerVisible = 0;
    var themeBannerVisible = 0;
    if (cache.banner && cache.bannerHeight > 0) {
      bannerVisible = DynamicBannerUtils.calculateVisibleBannerHeight(
        cache.banner.getBoundingClientRect(), 
        cache.bannerHeight
      );
    }
    
    if (cache.themeBanner && cache.themeBannerHeight > 0) {
      themeBannerVisible = DynamicBannerUtils.calculateVisibleBannerHeight(
        cache.themeBanner.getBoundingClientRect(), 
        cache.themeBannerHeight
      );
    }
    
    var totalBannerHeight = cache.bannerHeight + cache.themeBannerHeight;
    
    if (totalBannerHeight === 0) {
      newTopPosition = 0;
    } else if (cache.themeBanner && cache.themeBannerHeight > 0 && (!cache.banner || cache.bannerHeight === 0)) {
      newTopPosition = themeBannerVisible;
    } else if (cache.banner && cache.bannerHeight > 0 && (!cache.themeBanner || cache.themeBannerHeight === 0)) {
      newTopPosition = bannerVisible;
    } else {
      newTopPosition = bannerVisible + themeBannerVisible;
    }
    
    if (Math.abs(newTopPosition - cache.lastTopPosition) > 0.5) {
      cache.topNavElements.forEach(function(element) {
        element.style.top = newTopPosition + 'px';
      });
      cache.lastTopPosition = newTopPosition;
    }
  }

  DynamicBannerUtils.updateCount = function (parentDom) {
    parentDom.find(".subBannerCnt").text(parentDom.find("li:not('.hide')").length)
  }

  DynamicBannerUtils.handleHiddenWarnings = function () {
    //TODO: check if has banners from Backend and localstorage matches and show it 
    var bannerDom = jQuery("#fs-dynamic-banner");
    bannerDom.find(".dynamic-more").on('click', function (e) {
      e.stopPropagation();
    })
    if (bannerDom.find(".read-more").length) {
      var bannerList = JSON.parse(bannerDom.attr("data-list"));
      var loadedBanners = ItilUtil.localstorage.get('loadedBanners') ? JSON.parse(ItilUtil.localstorage.get('loadedBanners')) : []
      var isNewBannerAvailable = _.difference(bannerList, loadedBanners);

      //neglect triggering when assume identity and delegation present in the list index 1,2
      isNewBannerAvailable = _.without(isNewBannerAvailable, 1, 2)
      //load new data to local storage based on if new banners Available
      if (isNewBannerAvailable.length > 0 || loadedBanners.length == 0) {
        bannerDom.find(".dropdown-toggle")[0].click();
      }

      //sets onload showing all loaded banners
      ItilUtil.localstorage.set('loadedBanners', bannerDom.attr("data-list"));
      var hiddenBanners = ItilUtil.localstorage.get('seenBanners') ? JSON.parse(ItilUtil.localstorage.get('seenBanners')) : []
      hiddenBanners = _.map(hiddenBanners, function (i) {
        return parseInt(i)
      });

      if (isNewBannerAvailable.length > 0) {
        var bannerToDeprecate = _.difference(hiddenBanners, loadedBanners);
        DynamicBannerUtils.deprecateHiddenBanners(bannerToDeprecate);
      }

      bannerList.forEach(function (banner) {
        if (hiddenBanners.indexOf((banner)) === -1) {
          bannerDom.find(".sub" + banner).removeClass('hide');
        }
      });
      DynamicBannerUtils.updateCount(bannerDom);
      bannerDom.find("li:not('.hide')").length ? bannerDom.removeClass('no-child') : bannerDom.addClass('no-child');
    }
  }

  DynamicBannerUtils.fetchBannersData();
};

if (window.legacyAssetsDeferManagerInstance) {
  window.initDynamicBannerUtils(); // since this case gets invoked after window.load event, at a later point (after ember app load complete)
} else {
  // In cases where a user lands in an ember page and navigates a legacy page immediately before the page load completion,
  // `window.onload()` will too late when this gets executes via 'legacy_assets_defer_manager.js' for ember pages. Hence moving inside doc.ready
  jQuery(document).ready(function () {
    window.initDynamicBannerUtils();
  });
}
