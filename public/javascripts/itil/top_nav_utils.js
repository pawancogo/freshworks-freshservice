jQuery(document).ready(function () {
  // For sticky header and handle the banners above the sticky header
  // TODO [CLEANUP_CLASSIC_UI]: if condition can be removed when classic UI is no longer supported
  jQuery(window).on('scroll.headerScrolls', function() {
    var wrap = jQuery('#wrap');
    var scrollTop = window.pageYOffset || document.documentElement.scrollTop;
    if (window.mode === 'modern-ui') {
      var totalBannerHeight = 0;
      var dynamicBanner = document.getElementById('fs-dynamic-banner');
      if (dynamicBanner) {
        totalBannerHeight += jQuery('#fs-dynamic-banner').outerHeight() || 0;
      }
      var themeBanner = document.querySelector('.fs-theme-banner.inner-banner:not(.hide)');
      if (themeBanner) {
        totalBannerHeight += jQuery(themeBanner).outerHeight() || 0;
      }
      if (totalBannerHeight > 0) {
        wrap.toggleClass('is_header_stuck', scrollTop >= totalBannerHeight);
      } else {
        var topPx = jQuery('#wrap .header').offset().top - scrollTop;
        wrap.toggleClass('is_header_stuck', topPx < 0);
      }
    } else {
      var topPx = jQuery('#wrap .header').offset().top - scrollTop;
      wrap.toggleClass('is_header_stuck', topPx < 0);
    }
    var headerTopPx = jQuery('#wrap .header').offset().top - scrollTop;
    if (headerTopPx >= 0 && wrap.hasClass('personalised-onboarding-enabled')) {
      window.dispatchEvent(ItilUtil.createBrowserNativeEvent('onboardingBannerPositionChanged'));
    }
  });
  // For header hamburger menu in list page view filters in IE11
  if (jQuery.browser.msie || jQuery.browser.msedge) {
    jQuery(document).on('click', '#header-page-title-container a[data-pjax]', function(ev) {
      // allow pjax in ember modules
      var hasNoEmberBody = jQuery(ev.target).attr('data-pjax') !== '#ember-body-content';
      var hasNoEmberBreadCrumbs = jQuery(ev.target).parents('.ember-breadcrumbs').length === 0;

      if((hasNoEmberBody && hasNoEmberBreadCrumbs) || hasNoEmberBreadCrumbs) {
        ev.preventDefault();
        window.location.href = this.href;
      }
    });
  }
});

