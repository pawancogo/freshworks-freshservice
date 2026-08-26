// We require to attach keyboard events after window load
function handleSideNav() {
  // If FreshLnb customization is enabled, we don't need to handle the side nav.
  if(window.FRSHLNB_CUSTOMIZATION_ENABLED) {
    return;
  }

  // LNB_MIGRATION:LEGACY — remove when React LNB is the only path: classic rail nav (#fs-side-nav, #side-nav-trigger, expand/collapse, responsiveNav, scroll/resize handlers). Safe to delete this whole block once emb_lnb_customisation is retired (keep only the early return above, or drop handleSideNav if unused).
  jQuery("#fs-side-nav").scroll(function() {     
    if ( jQuery(this).scrollTop() > 0) {
      jQuery(".nav-logo-wrapper,.side-nav-menu-wrap").addClass("active-scroll");
    } else {
      jQuery(".nav-logo-wrapper,.side-nav-menu-wrap").removeClass("active-scroll");
    }
  });

  jQuery('#tickets-menu-with-kanban-in-collapsed-view a.dropdown-toggle.tickets').on('click', function(e){
    e.preventDefault();
    jQuery('#tickets-menu-with-kanban-in-collapsed-view [data-tab-name="tickets"] a').trigger('click');
  });

  // Exposing sideNavUtils to window object
  this.sideNavUtils = {
    expandString: I18n.t("js_translations.railnav.expand"),
    collpaseString: I18n.t("js_translations.railnav.collapse"),
    respNavbar: new responsiveNav(),
    maxScreenWidth: 1921,
    expandImpactElements: ".top_nav_bg, #inner, #header-top-bar, .itil-tab-header, #ember-body-content",
    tktsMenuWithKanbanInExpView: jQuery('#tickets-menu-with-kanban-in-expanded-view'),
    tktsMenuWithKanbanInCollapsedView: jQuery('#tickets-menu-with-kanban-in-collapsed-view')
  };
  
  sideNavUtils.toggleTooltip = function () {
    var title = (jQuery(".top_nav_bg").hasClass('expanded')) ? this.collpaseString : this.expandString;
    jQuery("#side-nav-trigger").attr('title', title);
    jQuery("#side-nav-trigger").attr('data-original-title', title);
    
    // Update Tippy.js tooltip content if it exists
    var tippyInstance = jQuery("#side-nav-trigger").data('tippy-instance');
    if (tippyInstance) {
      tippyInstance.setContent(title);
    }

    if (jQuery(".top_nav_bg").hasClass('expanded')) {
      jQuery("#fs-side-nav > li >.menu-tab").removeClass("tooltip");
    } else {
      jQuery("#fs-side-nav > li >.menu-tab").addClass("tooltip");
    }
    jQuery(".top_nav_bg .apps-button .tooltip").removeClass('tooltip');
  };

  sideNavUtils.handleEllip = function () {
    jQuery(".top_nav_bg .logo_text").removeClass('large_title');
    ItilUtil.dynamicVisibleEllipsis();
  }

  sideNavUtils.expand = function() {
    sideNavUtils.tktsMenuWithKanbanInExpView.removeClass('hide-tickets-spl-menu');
    sideNavUtils.tktsMenuWithKanbanInCollapsedView.addClass('hide-tickets-spl-menu');

    jQuery(sideNavUtils.expandImpactElements).addClass('expanded');
    jQuery('body').attr('data-nav-expanded', true);
    jQuery('#side-nav-trigger').attr('aria-expanded', true);

    MarketplaceUtils.setAppWorkspaceSelectorPosition(true);
  };

  sideNavUtils.collapse = function() {
    sideNavUtils.tktsMenuWithKanbanInExpView.addClass('hide-tickets-spl-menu');
    sideNavUtils.tktsMenuWithKanbanInCollapsedView.removeClass('hide-tickets-spl-menu');

    jQuery(sideNavUtils.expandImpactElements).removeClass('expanded');
    jQuery('body').removeAttr('data-nav-expanded');
    jQuery('#side-nav-trigger').attr('aria-expanded', false);

    MarketplaceUtils.setAppWorkspaceSelectorPosition(true);
  };

  sideNavUtils.toggle = function() {
    jQuery('#tickets-menu-with-kanban-in-expanded-view, #tickets-menu-with-kanban-in-collapsed-view').toggleClass('hide-tickets-spl-menu');
    jQuery(sideNavUtils.expandImpactElements).toggleClass('expanded');
    jQuery('body').attr('data-nav-expanded') ? jQuery('body').removeAttr('data-nav-expanded') : jQuery('body').attr('data-nav-expanded', true);

    MarketplaceUtils.setAppWorkspaceSelectorPosition(true);
  }

  sideNavUtils.handleNavResize = function () {
        //auto expand on resize from small screens to big screen
    if (window.innerWidth >= this.maxScreenWidth) {
      if (ItilUtil.localstorage.get('navExpanded') === 'false') {
        sideNavUtils.collapse();
      } else {
        sideNavUtils.expand();
      }
    } 
  
    sideNavUtils.respNavbar.init();
    sideNavUtils.respNavbar.setSubNavEvents();
    //to handle manual resize cases from expand collapse
    ItilUtil.handleMainContentScript();
    sideNavUtils.toggleTooltip();
  }

  if (window.innerWidth >= sideNavUtils.maxScreenWidth) {
    if (ItilUtil.localstorage.get('navExpanded') === 'false') {
      sideNavUtils.collapse();
    } else {
      sideNavUtils.expand();
    }

  }

  sideNavUtils.respNavbar.init();
  sideNavUtils.respNavbar.setSubNavEvents();

  jQuery(window).on('resize', function () {
    sideNavUtils.handleNavResize();
  });

  jQuery(".collapse-icon").on('click', function (e) {
    var isAreaExpanded = jQuery(".top_nav_bg").hasClass("expanded");
    //close the clicked subnavs in expanded state
    if (jQuery("#fs-side-nav .new_nav_li.open").not("#tickets-menu-with-kanban-in-expanded-view").length > 0) {
      jQuery("#fs-side-nav .new_nav_li.open").find('.dropdown-menu').hide()
      jQuery("#fs-side-nav .new_nav_li.open").removeClass('open dropup')
    }

    //to avoid initial jerk in the exapand collapse bar
    if (!isAreaExpanded) {
      setTimeout(function () {
        sideNavUtils.handleEllip();
      },100);
    }

   //save preference only in local storage
    if (window.innerWidth >= sideNavUtils.maxScreenWidth && jQuery(e.target).hasClass('collapse-icon')) {
      if (jQuery('.top_nav_bg').hasClass('expanded')) {
        sideNavUtils.collapse();
      } else {
        sideNavUtils.expand();
      }
      ItilUtil.localstorage.set('navExpanded', jQuery('.top_nav_bg').hasClass('expanded').toString());
    } else {
      sideNavUtils.toggle();
    }
    sideNavUtils.respNavbar ? sideNavUtils.respNavbar.resetContext(jQuery(".top_nav_bg").hasClass("expanded")) : null;
    jQuery(this).attr('aria-expanded', !isAreaExpanded);
    sideNavUtils.toggleTooltip();
  });

  function resizeAppNavHeight(target, skipShowCheck) {
    var onboardingHeaderHeight = jQuery('#personalisation-header').outerHeight() || 0;
    // TODO [CLEANUP_CLASSIC_UI]: The dewMigrationBannerHeight variable and its addition to the baseHeight calculation can be removed once DEW is rolled out to all users.
    var dewMigrationBannerHeight = jQuery('#dew_migration_banner').outerHeight() || 0;
    var navContainer = jQuery("#fs-side-nav")[0];
    var baseHeight = window.innerHeight - (200 + onboardingHeaderHeight + dewMigrationBannerHeight); // gap between bottom and top apps in px;
    var bottomApps = jQuery('.apps-button ul');

    // adjust the nav icons wrapper height based on bottom apps & window height
    if((skipShowCheck || (bottomApps.css('display') === 'none')) && jQuery(target).hasClass('apps-button')) {
      navContainer.style.height = baseHeight - bottomApps.innerHeight() + "px";
    } else {
      navContainer.style.height = baseHeight + "px";
    }

    if(!jQuery(this).hasClass('hover-cls'))
      jQuery(this).find('.dropdown-toggle[role="menuitem"]').attr('aria-expanded', jQuery(this).hasClass('open'));
  }

  jQuery('.top_nav_bg').on('click', '.apps-button, li.new_nav_li', function(e) {
    resizeAppNavHeight.call(this, e.currentTarget);
  });

  jQuery('.apps-button a').on('popupOpenedViaKeyboard', function(e) {
    resizeAppNavHeight.call(this, e.currentTarget.parentElement, true);
  });

  // To toggle more button on the load
  sideNavUtils.handleNavResize();
  sideNavUtils.handleEllip();

  jQuery(document).on('click', function (e) {
    e.stopPropagation();
    //prevent admin search to trigger resize event
    if(jQuery(e.target).hasClass("as-input")){
      return false;
    }
 
    var shouldUpdateNav = false;
    if (!jQuery(e.target).hasClass("menu-trigger") && (window.innerWidth < sideNavUtils.maxScreenWidth)) {
      shouldUpdateNav = jQuery(".top_nav_bg").hasClass("expanded");
      sideNavUtils.collapse();
      jQuery(".collapse-icon").attr('aria-expanded', false);
    }

    if (shouldUpdateNav) {
       
        sideNavUtils.respNavbar ? sideNavUtils.respNavbar.resetContext(jQuery(".top_nav_bg").hasClass("expanded")) : null;
    }
    
    sideNavUtils.toggleTooltip();

  });

  setTimeout(function () {
    //only on large screen expanded state loaded
    if (window.innerWidth >= sideNavUtils.maxScreenWidth) {
      if (ItilUtil.localstorage.get('navExpanded') === 'false') {
        sideNavUtils.collapse();
      } else {
        sideNavUtils.expand();
      }
    }
    sideNavUtils.toggleTooltip();
  });

  jQuery(document).on('pjax:complete.sidenav', function () {
    if(jQuery('.top_nav_bg').hasClass('expanded'))
      sideNavUtils.expand();
  });
}

if (window.legacyAssetsDeferManagerInstance) {
  handleSideNav(); // since this case gets invoked after window.load event, at a later point (after ember app load complete)
} else {
  // In cases where a user lands in an ember page and navigates a legacy page immediately before the page load completion,
  // `window.onload()` will too late when this gets executes via 'legacy_assets_defer_manager.js' for ember pages. Hence moving inside doc.ready
  jQuery(document).ready(function () {
    handleSideNav();
  });
}
