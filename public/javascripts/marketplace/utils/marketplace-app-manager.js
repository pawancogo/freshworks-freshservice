var Bluebird = Promise.noConflict();
var MarketplaceApp = ProtoClass.create({
  initialize: function initialize(options) {
    if (jQuery.inArray(options.placeholder, MarketplaceConstants.GLOBAL_PLACEHOLDERS) < 0)
      this.subscribeEvents();
  },

  subscribeEvents: function subscribeEvents() {
    var _this = this;
    var events = this.getEvents() || [];
    events.map(function(event) {
      return jQuery(document).on(event, function(_e, event_data) {
        if(event != "propertiesLoaded") {
          _this.triggerEvent(MarketplaceConstants.eventNameMap[page_type][event], event_data);
        }
      });
    });
  },

  triggerEvent: function triggerEvent(event, data) {
    var payload = {
      type: event,
      data: data
    };
    window.mkpManager.trigger(payload);
  },

  triggerCtiEvent: function triggerCtiEvent(event, data) {
    var payload = {
      type: event,
      data: data
    };
    window.mkpCtiManager.trigger(payload);
  },

  getEvents: function getEvents() {
    return MarketplaceConstants.eventList[page_type];
  },

  activateApp: function activateApp(app, placeholder) {
    app.trigger({
      type: 'app.activated'
    });

    if (jQuery.inArray(placeholder, MarketplaceConstants.BACKGROUND_LOCATIONS) > -1) {
      this.triggerPropertyLoad();
    }
  },

  triggerPropertyLoad: function activateBgApp() {
    var _this = this;
    setTimeout(function() {
      _this.triggerEvent("ticket.propertiesLoaded");
    }, 2000);
  },

  renderTopNavApp: function renderTopNavApp(app, placeholder) {
    var _this = this;
    var widgetLi = document.createElement('li');
    widgetLi.className = "mkp_placeholder " + placeholder + " btn tooltip";
    jQuery(widgetLi).data("mkp-app-activated", false).attr("title", app.displayName);
    app.element.addEventListener('load', function() {
      if (placeholder.indexOf('conversation_editor') > -1) {
        jQuery('body').on('click', 'li.mkp_placeholder.ticket_conversation_editor', function(ev) {
          jQuery(this).data("mkp-app-activated", true);
          _this.activateApp(app);
        });
      }
      else {
        widgetLi.onclick = function() {
          jQuery(this).data("mkp-app-activated", true);
          _this.activateApp(app);
        }
      }
    });
    var appLabel = document.createElement('label');
    jQuery(appLabel).text(app.displayName);

    var appIcon = document.createElement('img');
    jQuery(appIcon).attr('src', app.iconURL);
    jQuery(widgetLi).append(appLabel);
    jQuery(appIcon).insertBefore(appLabel);

    var contentDiv = document.createElement('div');
    contentDiv.className = 'content';
    jQuery(contentDiv).html(app.element);
    jQuery(widgetLi).append(contentDiv);
    return widgetLi;
  },

  renderTopNavApps: function renderTopNavApp(apps, placeholder) {
    var parent = [],
      _this = this;
    apps.forEach(function(app) {
      parent.push(_this.renderTopNavApp(app, placeholder));
    });
    return parent;
  },

  isDefaultApp: function isDefaultApp(app) {
    return jQuery.inArray(app.displayName, MarketplaceConstants.DEFAULT_APPS) > -1;
  },

  renderSidebarApp: function renderSidebarApp(app) {
    var _this = this;
    var widgetDiv = document.createElement('div');
    widgetDiv.className = 'widget inactive' + (this.isDefaultApp(app) ? " default_app" : "");

    var header = document.createElement('h3');
    jQuery(header).data("mkp-app-activated", false);
    app.element.addEventListener('load', function() {
      header.onclick = function() {
        if (jQuery(this).data("mkp-app-activated") === false) {
          jQuery(this).data("mkp-app-activated", true);
          _this.activateApp(app);
        }
      }
    });
    jQuery(header).text(app.displayName);

    var appIcon = document.createElement('img');
    jQuery(appIcon).attr('src', app.iconURL);
    jQuery(header).prepend(appIcon);
    jQuery(widgetDiv).append(header);

    var contentDiv = document.createElement('div');
    contentDiv.className = 'content';
    jQuery(contentDiv).html(app.element);
    jQuery(widgetDiv).append(contentDiv);

    return widgetDiv;
  },

  renderSidebarApps: function renderSidebarApps(apps, placeholder) {
    var parent = [],
      _this = this;

    apps.map(function(app) {
      if (jQuery.inArray(placeholder, MarketplaceConstants.BACKGROUND_LOCATIONS) > -1 ||
        _this.isDefaultApp(app)) {
        app.element.addEventListener('load', function() {
          if(window.sidebarLoaded) { 
            _this.activateApp(app, placeholder);
          }
          else {
            jQuery(document).on('propertiesLoaded', function(_e, event_data) {
              _this.activateApp(app, placeholder);
            });
          }
        }); 
      }
      return parent.push(_this.renderSidebarApp(app));
    });
    return parent;
  },

  renderFullPageApp: function renderFullPageApp(apps, placeholder) {
    var parent = [],
      _this = this,
      app = apps[0];
    app.element.addEventListener('load', function() {
      _this.activateApp(app);
    });


    var widgetDiv = document.createElement('div');
    widgetDiv.className = 'mkp_placeholder full_page_app';
    var header = document.createElement('h3');
    jQuery(header).text(app.displayName).addClass("title");
    jQuery(widgetDiv).append(header);

    var contentDiv = document.createElement('div');
    contentDiv.className = 'content';
    jQuery(contentDiv).html(app.element);
    jQuery(widgetDiv).append(contentDiv);

    return widgetDiv;
  },

  renderApps: function renderApps(apps, placeholder) {
    this.reactivateApps(apps);
    if ((placeholder.indexOf('top_navigation') > -1) || (placeholder.indexOf('conversation_editor') > -1) || (placeholder.indexOf('new_ticket_description_editor') > -1)) {
      return this.renderTopNavApps(apps, placeholder);
    }
    if (placeholder.indexOf('full_page_app') > -1) {
      return this.renderFullPageApp(apps, placeholder);
    }

    if (placeholder.indexOf('cti_global_sidebar') > -1) {
      return this.renderCtiGlobalSidebarApp(apps, placeholder);
    }

    return this.renderSidebarApps(apps, placeholder);
  },

  renderCtiGlobalSidebarApp: function renderCtiGlobalSidebarApp(apps, placeholder) {
    var _this = this;
        app = apps[0];

    app.element.addEventListener('load', function() {
      _this.activateApp(app, placeholder);
    });

    var contentDiv = document.createElement('div');
    contentDiv.className = 'cti_app_content';
    // We need allow-top-navigation and allow-top-navigation-by-user-activation
    // so that app that requires to open a page in new tab will work.
    if (MarketplaceConstants.SANDBOX_TOP_NAVIGATION_ALLOWED_APPS.includes(app.displayName)) {
      var sandboxAttributes = app.element.getAttribute("sandbox");
      var newSandboxAttributes = sandboxAttributes + " allow-top-navigation allow-top-navigation-by-user-activation";
      app.element.setAttribute("sandbox", newSandboxAttributes);
    }
    jQuery(contentDiv).html(app.element);
    return contentDiv;
  },

  reactivateApps: function(_apps) {
    var _this = this;
    _apps.forEach(function(_app) {
      jQuery(document).on("activateMKPApps", function() {
        _this.activateApp(_app);
      });
    });
  }
});