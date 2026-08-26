/*!(function($) {
  var mobileAppAvailableUrls = [
      "/helpdesk/dashboard",
      "/helpdesk/tickets/",
      "/public/tickets/",
      "/support/tickets/",
      "/public/approvals/token",
      "/support/login",
      "/login/normal",
      "/catalog/request_items/",
      "/support/catalog/items/",
      "/cmdb/items/",
      "/itil/requesters/",
      "/itil/changes/"
    ],
    OSMapping = {
      "ios": "removeiOSBanner",
      "android": "removeAndroidBanner"
    },
    appURL,
    isMobileViewAvailable,
    UA;

  detectBrowser = function() {
    UA = navigator.userAgent;
    OSType = null;
    if (UA.match(/iPhone|iPod/i) !== null || (UA.match(/iPad/))) {
      if (UA.match(/Safari/i) !== null) {
        OSType = 'ios';
      }
    } else if (UA.match(/Android/i) !== null) {
      OSType = 'android';
    }
    if (!OSType)
      return;
    appURL = window.location.pathname;
    isMobileViewAvailable = false;
    for (var i = 0; i < mobileAppAvailableUrls.length; i++) {
      if (mobileAppAvailableUrls[i].indexOf(appURL) > -1) {
        isMobileViewAvailable = true;
        break;
      }
    }
    if (isMobileViewAvailable)
      return;
    this[OSMapping[OSType]]();
  };
  removeiOSBanner = function() {
    jQuery("meta[name='apple-itunes-app']").remove();
  };

  removeAndroidBanner = function() {
    jQuery("link[rel='manifest']").remove();
  };

  detectBrowser();

  $('body').on('pjaxDone', detectBrowser);

})(window.jQuery);*/