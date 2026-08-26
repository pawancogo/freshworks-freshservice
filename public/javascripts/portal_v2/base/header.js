'use strict';

function portalHeader() {

  function render() {
    var headerData = {
      menuitems   : NAV_MENU,
      requestmenu : PORTAL.logged_in ? REQUEST_MENU : [],
      features    : FEATURES,
      urls        : PAGE_URLS,
      notificationsData: NOTIFICATIONS_DATA
    };

    if(PORTAL.is_guest_user) {
      jQuery('#header-main').html(GUEST_PARTIALS.header(headerData));
      return;
    } else {
      jQuery('#header-main').html(LAYOUT_TEMPLATES.header(headerData));
    }

    if(!window.FEATURES.freddy_agent_enabled) {
      jQuery('#search-layout-container').html(PAGES_TEMPLATES.search({
        urls: PAGE_URLS
      }));
    }

    afterRender();
  }

  function afterRender() {
    initSearch();

    updateNavStatus(window.location.pathname);
    jQuery('#header-main .menu').hide();
    new AppMenuActions('header .menu-trigger');
    
    var profileMenu = jQuery('[href="/support/profile/edit"]');
    if (profileMenu.length) {
      profileMenu.text(I18n.translate('portal.user_dropdown.my_profile'));
    }
    initSwitchToAgentPortal();
  }

  function initSearch () {
    var isVASearchEnabled = window.FEATURES.freddy_agent_enabled;
    !isVASearchEnabled && initGlobalSearch();
  }

  function initGlobalSearch() {
    GLOBAL_SEARCH = new portalSearch('search-layout-container');
    !isSkinnedPage() && portalUtils.bindGlobalSearchEvents();
  }

  function initSwitchToAgentPortal() {
    var dayPassConfigEl = jQuery('.daypass-configs');
    // When day_pass_revamp? flag is enabled
    if(dayPassConfigEl.length) {
      var daypassNotAvailable = dayPassConfigEl.data().daypassNotAvailable;
      var trialAccount = dayPassConfigEl.data().trialAccount;
      var occasionalAgentWithoutDaypass = (dayPassConfigEl.data()).occasionalAgentWithoutDaypass;
      jQuery("#switch-agent-portal").on('click', function(e) {
        e.preventDefault();
        if(occasionalAgentWithoutDaypass) {
          if(trialAccount) {
            dayPassUtils.consumeDayPass();
          } else if (daypassNotAvailable) {
            dayPassUtils.initNoDayPassModal();
          } else {
            dayPassUtils.showConsumeDayPassModal()
          }
        } else {
          dayPassUtils.consumeDayPass();
        }
      });
    }
  }

  render();
}
