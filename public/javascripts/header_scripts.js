(function ($) {

  // Profile file image click handler
  var $profileAvatar = $('#profile-avatar-container');
  var $assumeAgentEle = $("#assumed_select_id");
  var $assumeAgentPlaceholder;
  $profileAvatar.on('click', function () {
    // Populate assumable agents list
    privateApiAjax({
      url: API_V2_PATH + '/agents/' + window.currentUserId + '/assumable_agents',
      type: 'GET',
      dataType: 'json',
      contentType: 'application/json',
      success: function (agentList) {
        if (agentList.length == 0) {
          $("#switch-agent-container").remove();
        } else {
          $assumeAgentEle.select2({
            multiple: false,
            data: agentList,
            dropdownCssClass: "layout-only",
            formatResult: function (entry) {
              let agentEntry = document.createElement('div');
              let temp = HBSUtils.getTemplate('assume_identity/agent_switcher_list_entry')({ user_name: entry.value });

              $(agentEntry).html(temp);
              return agentEntry;
            }
          }).bind("change keypress", function (obj) {
            // We are targeting here change event and keypress event
            // For any agent selected, change event is fired
            // In case of selection by enter press, change event is fired and window.event.keyCode is 13
            // In case of selection by mouse, window.event.keyCode is undefined
            // But, window.event.which gives 1, which is for left mouse click
            var keyCode = window.event.keyCode || window.event.which;
            if (keyCode === 9) {
              $assumeAgentEle.select2("val", window.strings.assumeIdentityBtnText);
            }
            else if (keyCode === 13 || keyCode === 1) { // Reload page for assume identity
              window.location = '/users/' + obj.val + '/assume_identity';
            }
          }).removeClass('hide');

          $("#agent-loading").remove();
          document.querySelector(".select2-drop > .select2-search > input").placeholder = window.strings.switchAgentPlaceholderText;
          $assumeAgentPlaceholder = $(".header-agent-select a > span.select2-chosen");
          $assumeAgentPlaceholder.attr({ "data-ellipsis": true, "data-offset": -7 });

          setTimeout(function () {
            // used setTimeout to add tooltip once the placeholder text is visible
            ItilUtil.handleEllipsis(".header-agent-select");

            var ua = window.navigator.userAgent;
            // mouseleave event to hide toooltip was not fired when select2-dropdown opens in firefox, safari and in ie11, so hiding it manually.
            if ((ua.indexOf('Edg/') < 0) && (ua.indexOf('Chrome') < 0)) {
              $assumeAgentEle.on("select2-opening", function () {
                if ($assumeAgentPlaceholder[0]._tippy) {
                  $assumeAgentPlaceholder[0]._tippy.hide();
                }
              });
            }
          });
        }
        $profileAvatar.off('click');
      }
    });
  });

  if (window.isLoggedInAgent) {
    // Bottom apps handler
    function handleBottomApps(installedApps) {
      window.bottomAppsConfig = {};
      bottomAppsConfig['count'] = 0;
      bottomAppsConfig['apps'] = installedApps;
      $.each(installedApps, function (k, v) { if (v) { bottomAppsConfig['count']++; } });
    }

    window.bottomApps && handleBottomApps(window.bottomApps);

    window.renderBottomApps = function (mkpConfig) {
      // atleast one app is present
      if (bottomAppsConfig.count) {
        var defaultConfig = {
          hasFreshCaller: bottomAppsConfig.apps.freshcaller,
          freshCallerIcon: window.bottomAppsIcons.freshCallerIcon,

          hasFreshChat: bottomAppsConfig.apps.freshchat,
          freshChatIcon: window.bottomAppsIcons.freshChatIcon,

          hasCTI: bottomAppsConfig.apps.cti,
          CTIIcon: window.bottomAppsIcons.CTIIcon,

          exploreSupportPortal: bottomAppsConfig.apps.explore_support_portal,
          supportPortalIcon: window.bottomAppsIcons.supportPortalIcon
        };

        if (mkpConfig) {
          $.extend(defaultConfig, {
            hasFullPageApp: mkpConfig['hasFullPageApp'],
            fullPageAppsConfig: mkpConfig['appConfigs'] && mkpConfig['appConfigs']['full_page_app'],
            hasCtiGlobalSidebarApp: mkpConfig['hasCtiGlobalSidebarApp'],
            ctiGlobalSidebarAppConfigs: mkpConfig['appConfigs'] && mkpConfig['appConfigs']['cti_global_sidebar']
          });
        }

        if(window.FRSHLNB_CUSTOMIZATION_ENABLED) {

          var bottomAppsPayload = {
            hasFreshCaller: defaultConfig.hasFreshCaller,
            hasFreshChat: defaultConfig.hasFreshChat,
            exploreSupportPortal: defaultConfig.exploreSupportPortal,
            hasCTI: defaultConfig.hasCTI,
            hasFullPageApp: defaultConfig.hasFullPageApp,
            fullPageAppsConfig: defaultConfig.fullPageAppsConfig,
            hasCtiGlobalSidebarApp: defaultConfig.hasCtiGlobalSidebarApp,
            ctiGlobalSidebarAppConfigs: defaultConfig.ctiGlobalSidebarAppConfigs
          };
          if (window.FRSH_LNB_CONFIG) {
            window.FRSH_LNB_CONFIG.bottomApps = bottomAppsPayload;
          }
          window.dispatchEvent(new CustomEvent('LNB:BottomAppsReady', { detail: bottomAppsPayload }));

           // init cti if present
          if (defaultConfig.hasCTI && $('.cti-widget').length) {
            $('.cti-widget').popupbox({ disableCloseOnClick: true });
          }

          return;
        }

        // LNB_MIGRATION:LEGACY — remove when React LNB is the only path: HBS navbar + bottom_apps into #bottom-icons (not FRSH_LNB_CONFIG / LNB:BottomAppsReady)
        var navbar = $(HBSUtils.getTemplate('navbar')({
          hasMoreApps: bottomAppsConfig.count > 1 ? true : false,
          className: bottomAppsConfig.count > 1 ? '' : 'single-apps-button',
          appIcon: window.bottomAppsIcons.appIcon
        }));

        $('#bottom-icons').append(navbar);

        var app = $(HBSUtils.getTemplate('bottom_apps')(defaultConfig));
        var isWorkspaceLevelAppsEnabled = MarketplaceUtils.isWorkspaceLevelAppInstallationEnabled();

        if (bottomAppsConfig.count > 1) {
          $('#bottom-icons ul.dropdown-menu .apps-list-items').append(app);

          if (isWorkspaceLevelAppsEnabled) {
            $('#bottom-icons ul.dropdown-menu').addClass('workspace-level-apps-enabled');
            MarketplaceUtils.setAppWorkspaceSelectorPosition(false);
          }

          // set apps-button dropdown top when not in expanded state
          if (!$('.top_nav_bg').hasClass('expanded')) {
            $('.apps-button > ul').css('top', - ($('.apps-button > ul').height() - 50));
          }
          $(".top_nav_bg .apps-button .tooltip").removeClass('tooltip');
        } else {
          $('#bottom-icons .single-apps-button').append(app);

          if (isWorkspaceLevelAppsEnabled) {
            $('#bottom-icons ul.dropdown-menu').addClass('workspace-level-apps-enabled');
            MarketplaceUtils.setAppWorkspaceSelectorPosition(false);
          }
        }

        // init cti if present
        if (bottomAppsConfig.apps.cti) {
          $('.cti-widget') && $('.cti-widget').popupbox({ disableCloseOnClick: true });
        }
      }
    }

    // if mkp cannot be rendered
    !window.canRenderMkp && renderBottomApps(false);

    $(document).ready(function () {

      // LNB_MIGRATION:LEGACY — classic rail #side-nav-trigger; React LNB does not use this header collapse control
      $(".collapse-icon").on('keydown', function (e) {
        e.stopPropagation();
      });

      $(".close-generic-banner").click(function () {
        let bannerId = $(this).data('banner-key');
        $(this).parents(".generic-banner").hide();
        ItilUtil.handleMainContentScript();
        $.ajax({
          url: '/account/remove_banner',
          type: "DELETE",
          data: { banner: bannerId },
          success: function (data) {
          }
        });
      });

      $('.omnibar-btn').on('click', function (e) {
        if ($(e.target).is('.omnibar-placeholder')) {
          var openOmnibarEvent = new CustomEvent('showOmnibar');
          var omnibarButton = document.querySelector('[data-omnibar-event-target]');
          omnibarButton.dispatchEvent(openOmnibarEvent);
        }
      });

      $('#toggle_shortcut').bind('change', function () {
        var that = this;
        $(this).attr('disabled', 'disabled');
        $.ajax({
          type: "PUT",
          dataType: "json",
          url: window.toggleShortcutsAgentPath,
          success: function (response) {
            $(that).removeAttr('disabled');

            /**
             *  Update `shortcuts_enabled` state in Ember
             */
            var emberAppInstance = window.FSAppInstance || {};
            var gatewayService = emberAppInstance.gatewayService;
            gatewayService && gatewayService.setKeyboardShortcutsState(response.shortcuts_enabled);

            if (response.shortcuts_enabled) {
              if (window.shortcuts !== undefined) {
                $(document).trigger("shortcuts:invoke");
              } else {
                Fjax.Assets.plugin('shortcut');
              }
            } else {
              $(document).trigger("shortcuts:destroy");
            }
          }
        });
      });

      $('#shortcuts_info').bind('click', function (ev) {
        ev.preventDefault();
        $('#shortcut_help_chart').trigger('click');
        $('#help_chart button.close').off('click.focusBackToInitiator').on('click.focusBackToInitiator', function() {
          $('#header-profile-avatar').focus();
        })
      });
  
      // Make the api call only when the progress meter element is present
      if($('.onbording-progress-meter').length) {
        $.ajax({
          url: "/admin/getting_started/get_started_progress",
          type: 'GET',
          success: function (data) {
            $('.onbording-progress-meter').attr('stroke-dasharray', data.percentage_completed + ' 100');
          },
          error: function (data) {
            $('.onbording-progress-meter').attr('stroke-dasharray', '0 100');
          }
        });
      }

      $('#toggle_holiday_theme').bind('change', function () {
        window.toggleTheme(false, 'profile-toggle');
      });

      window.closeThemeBanner = function closeThemeBanner() {
        var holiday_theme_wrapper = $('.fs-theme-banner');
        if(holiday_theme_wrapper.is(':visible')) {
          holiday_theme_wrapper.fadeOut('slow', function(){
            holiday_theme_wrapper.remove();

            var holidayThemeBannerCloseEvent = ItilUtil.createBrowserNativeEvent('themeBannerClosed');
            window.dispatchEvent(holidayThemeBannerCloseEvent);
          });
        }
      }

      window.toggleTheme = function toggleTheme(closeAction, triggeredBy) {
        var url = API_V2_PATH + '/agents/' + window.current_user_id + '/toggle-holiday-theme';
        privateApiAjax({
          type: 'PUT',
          dataType: 'json',
          contentType: 'application/json',
          url: closeAction ? url + '?opt_out_of_theme=true' : url,
          success: function (res) {
            window.closeThemeBanner();
            if(res.theme_enabled) {
              if(jQuery('.portal-rebrand-form').length) {
                // to hide preview if any theme is previewed.
                jQuery('.themes-list a.previewed').length && jQuery('.themes-list a.previewed').click();
                // to enable/disable preview of applied theme.
                jQuery('.themes-list a[data-theme-id="' + res.theme_id + '"]').toggleClass('disabled', res.theme_enabled);
              }
            }
            // Refresh page to ensure window.colorMode and other state is correctly set from backend
            window.location.reload();
          },
          error: function(err) {
            // admin resets portal, agent trying to toggle the theme will result in 403, perform page refresh to get latest state
            if(err.status === 403) {
              window.location.reload();
            }
          }
        });
      }
    });

    // Auto assigner handler
    window.toggleAgent = function toggleAgent(e) {
      var user_id = window.currentUserId;
      var value = $('#availabilty_toggle').is(":checked");

      new Ajax.Request(window.toggleAvailabilityAgentPath, {
        parameters: { value: value, id: user_id },
        onLoading: function () { $('#available_icon').addClass('header-spinner'); },
        onSuccess: function () {
          $('#available_icon').removeClass('header-spinner');
          $('#header-profile-avatar .availability').toggleClass('available unavailable');

          if ($('#available_icon').hasClass('ficon-round_robin_enabled')) {
            $('#available_icon')
              .removeClass('header-icons-agent-roundrobin-on ficon-round_robin_enabled')
              .addClass('header-icons-agent-roundrobin-off ficon-round_robin_disabled')
            $('#availabilty-toggle').attr('title', window.strings.userNotAvailableText)
          }
          else {
            $('#available_icon')
              .removeClass('header-icons-agent-roundrobin-off ficon-round_robin_disabled')
              .addClass('header-icons-agent-roundrobin-on ficon-round_robin_enabled')
            $('#availabilty-toggle').attr('title', window.strings.userAvailableText)
          }
        }
      });
    }

    // Accessibility toggler handler
    window.toggleAccessibility = function toggleAccessibility() {
      var val = $('#accessibility_toggle').is(':checked');
      window.FSAppInstance && FSAppInstance.appInstance.lookup('service:current-user').set('isA11yUser', val);

      $.ajax({ url: window.toggleAccessibilityAgentPath, type: 'PUT' });
    }

  }

  var handleThemeSelection = function() {
    var $profileMenuOptions = $('#profile-menu-options');
    var $themeSelectionMenu = $('#theme-selection-menu');

    var setSelectedThemeOptionAsActive = function (themePreference) {
      var selectedThemeOption = document.querySelector('.theme-selection-option[data-theme-value="' + themePreference + '"]');
      selectedThemeOption && !selectedThemeOption.classList.contains('active') && selectedThemeOption.classList.add('active');
    }

    var setInitialThemeOptionActive = function () {
      var themePreference = window.themePreference || 'light';
      setSelectedThemeOptionAsActive(themePreference);
    }

    // TODO [CLEANUP_CLASSIC_UI]: Remove the fservice-* classes once Classic UI is sunset. Handle the theme based styling in CSS.
    var addThemeClass = function(ele, selectedTheme) {
      var classToBeAdded = 'fservice-' + selectedTheme + '-theme';
      var dewClassToBeAdded = 'dew-' + selectedTheme + '-theme';
      $(ele).removeClass('fservice-light-theme fservice-dark-theme fservice-system-theme');
      $(ele).removeClass('dew-light-theme dew-dark-theme dew-system-theme');
      if(window.mode === 'modern-ui') {
        $(ele).addClass(classToBeAdded);
        $(ele).addClass(dewClassToBeAdded);
      } else {
        $(ele).addClass(classToBeAdded);
      }
    }

    var updateThemeOfAppInIframe = function(selectedTheme) {
      $('.fservice-app-in-iframe').each(function() {
        var iframeDoc = this.contentWindow.document;
        var htmlEle = iframeDoc.getElementsByTagName('html');
        addThemeClass(htmlEle, selectedTheme);
      })
    }

    var addThemeSelectionHandler = function () {
      $('.theme-selection-option').on('click', function (event) {
        event.stopPropagation();
        event.preventDefault();
        var selectedThemeEle = event.currentTarget;
        var selectedTheme = selectedThemeEle.dataset.themeValue;
        if (selectedTheme && selectedTheme !== window.themePreference) {
          var previouslySelectedThemeEle = document.querySelector('.theme-selection-option.active');
          previouslySelectedThemeEle && previouslySelectedThemeEle.classList.remove('active');
          selectedThemeEle.classList.add('active');
          addThemeClass('html', selectedTheme);
          updateThemeOfAppInIframe(selectedTheme);
          window.themePreference = selectedTheme;
          if (window.USER_ATTRIBUTES && window.USER_ATTRIBUTES.agent && window.USER_ATTRIBUTES.agent.preferences) {
            window.USER_ATTRIBUTES.agent.preferences.theme_preference = selectedTheme;
          }

          if(window.FSVueAppReady && $('#vue-body-content').children().length) {
            $('#vue-body-content, .render-component').removeClass('theme-light theme-dark').addClass(`theme-${selectedTheme}`);
          }

          var themePreferenceUpdatedEvent = new CustomEvent('FS::ThemePreferenceUpdated', { detail: { themePreference: selectedTheme } });
          document.dispatchEvent(themePreferenceUpdatedEvent);
          var putData = {
            theme_preference: selectedTheme
          }
          privateApiAjax({
            type: 'PUT',
            data: ItilUtil.protoJSONStringify(putData),
            dataType: "json",
            url: API_V2_PATH + '/agents/' + window.current_user_id + '/set-theme-preference',
            success: function (response) {
              // call runFunctionInGuest only when [fr-platform] / project-management app is rendering
              if (window.freshSynergyHost && document.querySelector('[fr-platform]')) {
                window.freshSynergyHost.runFunctionInGuest('frPlatform', 'fsToFrMethodCallbackHandler', {
                  eventName: 'theme_preference_changed', payload: selectedTheme
                });
              }
              window.dispatchEvent(new CustomEvent('fservice:themeUpdated', { theme: selectedTheme }));

              // dispatch event to d42 to perform refresh for gojs diagrams
              if(window.FSVueAppReady && window.vueEventBus) {
                window.vueEventBus.$emit("d42.theme:changed", { theme: selectedTheme });
              }
            }
          });
        }
      });
    }

    // LNB_MIGRATION:LEGACY — remove with flag: profile theme slide-out (#theme-selection-menu / #theme-selection-trigger); not rendered when React LNB uses #preference-menu
    if ($themeSelectionMenu.length) {
      $('#theme-selection-trigger').on('click', function (event) {
        event.stopPropagation();
        $profileMenuOptions.addClass('menu_slide_background');
        $themeSelectionMenu.addClass('menu_slide_in');
        $themeSelectionMenu.removeClass('hide');
        $themeSelectionMenu.show();
        $(document).on("click", closeProfileMenu);
        $("#back-to-profile-menu").focus();
      });
      $('#back-to-profile-menu').on('click', function (event) {
        event.stopPropagation();
        $(document).off('click', closeProfileMenu);
        $profileMenuOptions.addClass('menu_slide_out');
        $themeSelectionMenu.addClass('menu_slide_background');
        $profileMenuOptions.show();
        $("#theme-selection-trigger").focus();
      });
      $themeSelectionMenu.on('animationend', function () {
        if ($themeSelectionMenu.hasClass('menu_slide_background')) {
          $themeSelectionMenu.hide();
          $themeSelectionMenu.removeClass('menu_slide_background');
        }
        else {
          $themeSelectionMenu.removeClass('menu_slide_in');
        }
      });
    }

    var $preferenceMenu = $('#preference-menu');
    if ($preferenceMenu.length) {
      $('#customize-sidebar-trigger').on('click', function (event) {
        event.stopPropagation();
        window.dispatchEvent(new Event('FRSHLNB:OPEN_CUSTOMIZATION'));
        $(document).off('click', closeProfileMenu);
        $profileMenuOptions.addClass('menu_slide_out');
        $preferenceMenu.addClass('menu_slide_background');
        $profileMenuOptions.show();
        $('#preference-trigger').focus();
        // Close the main profile menu completely
        $('#LoggedOptions').css('visibility', 'hidden').removeClass('active-nav-menu').hide();
        $('#header-profile-avatar').removeClass('selected');
      });
      $('#preference-trigger').on('click', function (event) {
        event.stopPropagation();
        $profileMenuOptions.addClass('menu_slide_background');
        $preferenceMenu.addClass('menu_slide_in');
        $preferenceMenu.removeClass('hide');
        $preferenceMenu.show();
        $(document).on("click", closeProfileMenu);
        $("#back-to-profile-menu-from-preference").focus();
      });
      $('#back-to-profile-menu-from-preference').on('click', function (event) {
        event.stopPropagation();
        $(document).off('click', closeProfileMenu);
        $profileMenuOptions.addClass('menu_slide_out');
        $preferenceMenu.addClass('menu_slide_background');
        $profileMenuOptions.show();
        $("#preference-trigger").focus();
      });
      $preferenceMenu.on('animationend', function () {
        if ($preferenceMenu.hasClass('menu_slide_background')) {
          $preferenceMenu.hide();
          $preferenceMenu.removeClass('menu_slide_background');
        }
        else {
          $preferenceMenu.removeClass('menu_slide_in');
        }
      });
    }

    $profileMenuOptions.on('animationend', function () {
      if ($profileMenuOptions.hasClass('menu_slide_background')) {
        $profileMenuOptions.hide();
        $profileMenuOptions.removeClass('menu_slide_background');
      }
      else {
        $profileMenuOptions.removeClass('menu_slide_out');
      }
    });

    var closeProfileMenu = function (ev) {
      var themeSelectionMenu = document.querySelector('#theme-selection-menu');
      var preferenceMenu = document.querySelector('#preference-menu');
      var menuEl = themeSelectionMenu || preferenceMenu;
      if (menuEl && (menuEl === ev.target || $.contains(menuEl, ev.target))) {
        ev.stopPropagation();
      }
      else {
        $('#theme-selection-menu').hide();
        $('#preference-menu').hide();
        $('#profile-menu-options').show();
        $(document).off("click", closeProfileMenu);
      }
    };

    setInitialThemeOptionActive();
    addThemeSelectionHandler();

    // RTL
    if ($('html').attr('dir') === 'rtl') {
      $("#theme-selection-trigger i").removeClass("ficon-arrow-right").addClass("ficon-arrow-left");
      $themeSelectionMenu.find("#back-to-profile-menu i").removeClass("ficon ficon-arrow-left-2").addClass("ficon ficon-arrow-right-2");
      $("#preference-trigger i").removeClass("ficon-arrow-right").addClass("ficon-arrow-left");
      $preferenceMenu.find("#back-to-profile-menu-from-preference i").removeClass("ficon ficon-arrow-left-2").addClass("ficon ficon-arrow-right-2");
    }
  }


  /**
   * Document ready hook
   */
  $(document).ready(function () {

    var $quickHelpOptions = $('.quick_help_options');
    var $contactUsDetails = $('.contact_us_details');
    var $profileMenuOptions = $('#profile-menu-options');

    handleThemeSelection();

    // RTL
    if ($('html').attr('dir') === 'rtl') {
      $("#contact_us i").removeClass("ficon-arrow-right").addClass("ficon-arrow-left");
      $contactUsDetails.find(".back_to_quick_menu i").removeClass("ficon ficon-arrow-left-2").addClass("ficon ficon-arrow-right-2");
    }

    // Add account mode as class for handling mode specific css changes
    if(window.account_attributes && window.account_attributes.mode) {
      $('html').addClass(window.account_attributes.mode + '-application');
    }

    // Header section : 'New', 'Whats new' & 'Notifications' dropdowns - close others when opening one

    var checkClassAndHide = function ($el) { !$el.hasClass('hide') && $el.addClass('hide'); }
    var checkAndHide = function ($el) { $el.css('display') !== 'none' && $el.hide(); }
    var findNextTabStop = function ($el) {
      var tabbableElements = document.querySelectorAll('input, button, select, textarea, a[href]');
      var list = Array.from(tabbableElements).filter((item) => { return item.tabIndex > "0"; });
      return list.find(x => x.tabIndex === $el.tabIndex + 1) || list[0];
    };

    var topNavNewListContentsJQ = $("#top_nav_new_list a");
    if (topNavNewListContentsJQ.length) {
      var gridRowSize = 4;
      var gridData = [];
      topNavNewListContentsJQ.each(function (index, item) {
        var rowIndex = index % gridRowSize;
        if (!gridData[rowIndex]) {
          gridData[rowIndex] = [];
        }
        gridData[rowIndex].push(item.outerHTML);
      });
      $("#top_nav_new_list").remove();

      var ejsData = {
        id: "top_nav_new_list",
        className: "top_nav_new_dropdown dropdown-menu column-count-" + gridData[0].length,
        data: gridData
      };
      $("#top_nav_new").parent().append(JST["app/template/grid"](ejsData));
    }

    var closeHeaderDropdowns = function (e) {
      var targetId = e.currentTarget.id;
      var $newDropdown = $('#top_nav_new').next('.dropdown-menu');
      var $quickHelpDropdown = $('#quick_help_container .dropdown-menu');
      var $notificationsDropdown = $('#user-notifications-popover');
      var $loggedOptionsDropdown = $('#LoggedOptions');
      var $feedbackDropdown = $('#beta-feedback-box');

      $('#wrap .header-wrapper .icon_container').each(function (e, t) {
        if (t.id !== targetId) {
          $(t).parent().removeClass('open');
        }
        else {
          t.ariaExpanded = (t.ariaExpanded === "true") ? "false" : "true";
        }
      });
      switch (targetId) {
        case 'top_nav_new':
          checkClassAndHide($notificationsDropdown);
          checkAndHide($quickHelpDropdown);
          checkClassAndHide($feedbackDropdown);
          break;
        case 'quick_help_icon':
          checkAndHide($quickHelpDropdown);
          checkClassAndHide($notificationsDropdown);
          checkAndHide($newDropdown);
          checkClassAndHide($feedbackDropdown);
          break;
        case 'user-notification-icon':
          checkAndHide($newDropdown);
          checkAndHide($quickHelpDropdown);
          checkClassAndHide($feedbackDropdown);
          break;
        case 'beta-feedback-btn':
          checkAndHide($quickHelpDropdown);
          checkClassAndHide($notificationsDropdown);
          checkAndHide($newDropdown);
          break;
      }
    };

    $('#wrap .header-wrapper .icon_container, #beta-feedback-btn').on('click', closeHeaderDropdowns);

    // For setting focus to first item on notification icon Enter press
    $('#quick_help_icon').keydown(function (e) {
      if (e.key === "Enter") {
        setTimeout(function (ev) {
          var firstMenuItem = window.canShowRecommendedForYou ? 'show-recommended-for-you' : 'notification-icon';
          document.getElementById(firstMenuItem).focus();
          document.getElementById(firstMenuItem).tabindex = 0;
          e.stopPropagation();
        }, 100);
      }
    });

    // For setting focus to first item on header profile icon Enter press
    $('#header-profile-avatar').keydown(function (e) {
      if (e.key === "Enter") {
        setTimeout(function (e) {
          // first item of header profile container
          var profileFirstItem = $("#wrap .header-wrapper #LoggedOptions a:first");
          $(profileFirstItem).keydown(function (e) {
            if (e.shiftKey && e.key === "Tab") {
              e.preventDefault();
              e.stopPropagation();
              $('#LoggedOptions').css("visibility", "hidden").removeClass("active-nav-menu").hide();
              $('#header-profile-avatar').removeClass('selected');
              $('#header-profile-avatar').focus();
            }
          });
          profileFirstItem.focus();
        }, 100);
      }
    });

    // For setting focus to first item on user notifications icon Enter press
    $('#user_notify_header').keydown(function (e) {
      if (e.key === "Enter") {
        setTimeout(function (e) {
          // first item of user notifications container
          var userNotificationsFirstItem = $("#wrap .header-wrapper #user-notifications-popover a:visible:first");
          $(userNotificationsFirstItem).keydown(function (e) {
            if (e.shiftKey && e.key === "Tab") {
              e.preventDefault();
              e.stopPropagation();
              $('#user-notifications-popover').addClass("hide");
              $('#user_notify_header').removeClass('open');
              $('#user-notification-icon').focus();
            }
          });
          userNotificationsFirstItem.focus();
        }, 500)
      }
    });

    // For closing user notification dropdown on Escape key on notification dropdown items
    $('#wrap .header-wrapper #user-notifications-popover').keydown(function (e) {
      e.stopPropagation();
      if (e.key === 'Escape') {
        notifPopover = $('#user-notifications-popover');
        notifPopover.toggleClass('hide');
        $('#user_notify_header').toggleClass('open');
        var notificationEl = document.getElementById('user-notification-icon');
        notificationEl.focus();
      }
    });

    // For closing avatar dropdown on Escape key
    $('#header-profile-avatar').keydown(function (e) {
      e.stopPropagation();
      if (e.key === 'Escape') {
        $('#LoggedOptions').css("visibility", "hidden").removeClass("active-nav-menu").hide();
        $('#header-profile-avatar').removeClass('selected');
      }
    });

    // For closing avatar dropdown on Escape key on avatar dropdown items
    $('#wrap .header-wrapper #LoggedOptions').keydown(function (e) {
      e.stopPropagation();
      if (e.key === 'Escape') {
        $('#LoggedOptions').css("visibility", "hidden").removeClass("active-nav-menu").hide();
        $('#header-profile-avatar').removeClass('selected');
        var avatarEl = document.getElementById('header-profile-avatar');
        avatarEl.focus();
      }
    });

    $('#load-more-notifications').keydown(function (e) {
      e.stopPropagation();
      if (e.key === 'Tab') {
        e.preventDefault();
        notifPopover = $('#user-notifications-popover');
        notifPopover.toggleClass('hide');
        $('#user_notify_header').toggleClass('open');
        var notificationEl = document.getElementById('user-notification-icon');
        notificationEl.focus();
      }
    });

    $('#privacy-policy').keydown(function (e) {
      e.stopPropagation();
      if (e.key === 'Tab') {
        e.preventDefault();
        $('#LoggedOptions').css("visibility", "hidden").removeClass("active-nav-menu").hide();
        $('#header-profile-avatar').removeClass('selected');
        var avatarEl = document.getElementById('header-profile-avatar');
        avatarEl.focus();
      }
    });

    if (localStorage.getItem('productUpdatesHelpText')) {
      $('.product-updates-help').hide();
    } else {
      $('.product-updates-help').show();
      $('.product-updates-help .help-text-close').click(function () {
        $('.product-updates-help').hide();
      });
      localStorage.setItem('productUpdatesHelpText', true);
    }

    $("#triggerOnboarding").on("click", function (ev) {
      ev.preventDefault();
      if ($("#userOnboardingModal").html().trim() == "") {
        $.ajax({
          type: "GET",
          url: $(this).data("url"),
          success: function (resp) {
            $("#userOnboardingModal").html(resp);
            $("#openOnboardingModal").trigger("click");
          }
        });
      } else {
        $("#openOnboardingModal").trigger("click");
      }
    });

    $("#contact_us").on("click", function (ev) {
      ev.stopPropagation();
      $quickHelpOptions.addClass('menu_slide_background');
      $contactUsDetails.addClass('menu_slide_in');
      $contactUsDetails.removeClass("hide");
      $contactUsDetails.show();
      $(document).on("click", closeContactUs);
      $(".back_to_quick_menu").focus();
    });

    $(".back_to_quick_menu").on("click", function (ev) {
      ev.stopPropagation();
      $(document).off("click", closeContactUs);
      $quickHelpOptions.addClass('menu_slide_out');
      $contactUsDetails.addClass('menu_slide_background');
      $quickHelpOptions.show();
      $("#contact_us").focus();
    });

    $quickHelpOptions.on('animationend', function () {
      if ($quickHelpOptions.hasClass('menu_slide_background')) {
        $quickHelpOptions.hide();
        $quickHelpOptions.removeClass('menu_slide_background');
      }
      else {
        $quickHelpOptions.removeClass('menu_slide_out');
      }
    });

    $contactUsDetails.on('animationend', function () {
      if ($contactUsDetails.hasClass('menu_slide_background')) {
        $contactUsDetails.hide();
        $contactUsDetails.removeClass('menu_slide_background');
      }
      else {
        $contactUsDetails.removeClass('menu_slide_in');
      }
    });

    var closeContactUs = function (ev) {
      var contactUsDetails = document.querySelector('.contact_us_details');
      if (contactUsDetails == ev.target || $.contains(contactUsDetails, ev.target)) {
        ev.stopPropagation();
      }
      else {
        $(".contact_us_details").hide();
        $('#quick_help_container .dropdown-menu .quick_help_options').show();
        $(document).off("click", closeContactUs);
      }
    };

    // Check if oauth enabled and trigger get started page
    var oauthEnabled = typeof ItilUtil !== 'undefined' ? ItilUtil.sessionStorage.get('gs_ec_oauth_enabled') : null;
    if (oauthEnabled !== null && oauthEnabled) {
      setTimeout(function () { $("#triggerOnboarding").trigger("click");}, 2000);
    }

    // For rails dashboard, these scripts are included in different files. Avoiding duplication by this check
    // TODO: Below script inclusion check should be removed after ember_dashboard is enabled for all users
    if ($.cookie("change_url_done") == "true") {
      $.cookie("change_url_done", null, { path: "/", domain: "." + window.appBaseDomain });
      setTimeout(function () { $("#triggerOnboarding").trigger("click");}, 2000);
    }
    if (window.emailOnlySignUp) {
      // when the modal is shown, when clicked from "get started" button and email only signup is enabled, show account signup detail menu
      $(document).on('shown', '#userOnboardingModal', function () {
        if (localStorage.getItem('emailOnlySignup') === null) {
          setTimeout(function () {
            $('#userOnboardingModal .started-items .signup').trigger('click');
          }, 500);
          localStorage.setItem('emailOnlySignup', true);
        }
      });
    }

    // Moved from 'maincontent.html.erb'
    if(window.canShowFreshIdBannerInNonPjaxFlow) {
      var menuBar = jQuery('#wrap .header .top_nav_bg');
      var currentMarginTop = parseInt(menuBar.css('margin-top'));
      menuBar.css('margin-top', currentMarginTop - 51);
      jQuery('#freshid-banner').removeClass('hide');
      jQuery('body').on('click', '#freshid-banner .close-freshid-banner', function(ev){
        ev.preventDefault();
        ItilUtil.hideHeaderBanner("freshid_banner_disabled","<%= disable_banner_user_path(current_user) %>","#freshid-banner" );
        menuBar.css('margin-top', currentMarginTop);
      });
    }
    if(window.canShowAccountRestrictedModal) {
      setTimeout(function() { $('#account-restricted-modal-container').click(); }, 1000);
      $('.modal-backdrop, #account-restricted-modal').on('contextmenu', function(e) { e.preventDefault(); });
    }
    // ---

    // Moved from 'app/views/layouts/shared/_scripts.html.erb' file
    jQuery(".call_duration").each(function () {
      var format,time;
      if (jQuery(this).data("time") === undefined) { return; }
      time = jQuery(this).data("time");
      if (time>=3600) {
       format = "hh:mm:ss";
      } else {
        format = "mm:ss";
      }
      jQuery(this).html(time.toTime(format));
    });
    // ---

    // Moved from `app/views/layouts/shared/_fid_migration_popup.html.erb` file
    var $fidMigrationWarningModal = jQuery('#fid-migration-warning-modal');
    var $fidMigrationPopupBtn = jQuery('#fid-migration-warning');

    $fidMigrationWarningModal.find('#mig-warning-banner').fsBanner({
      content: '<%= escape_javascript(t("fid_migration.warning_banner_info", :due_date => "<span>#{migration_due_date}</span>")).html_safe %>',
      canClose: false,
      type: 'error',
    });

    $fidMigrationPopupBtn.click();
    var trapFocusInsideModal = new ItilUtil.TrapFocusInsideModal('#fid-migration-warning-modal');
    trapFocusInsideModal.init();

    var agreeForSelfServe;
    $fidMigrationWarningModal.find('#i-understand').click(function () {
      agreeForSelfServe = jQuery(this).prop('checked');
      jQuery('#fid-migration-warning-modal-submit').toggleClass('disabled', !agreeForSelfServe);
      trapFocusInsideModal.lastFocusableEleInModal = document.getElementById(agreeForSelfServe ? 'fid-migration-warning-modal-submit' : 'fid-migration-warning-modal-cancel');
    });

    jQuery(document).on('click.fid_force_migration', '#fid-migration-warning-modal .modal-footer a', function (e) {
      var isSupportHelpNeeded = e.target.id == 'fid-migration-warning-modal-cancel';
      var toasterOptions = { target: jQuery('body').hasClass('ember-application-body') ? '#ember-body-content' : '#body-container', timeOut: 5000 };
      privateApiAjax({
        type: 'POST',
        url: API_V2_PATH + '/freshid/save-agent-detail',
        datatype: "JSON",
        data: ItilUtil.jsonStringifyWrapper({ support_help_needed: isSupportHelpNeeded }),
        success: function (data, status, xhr) {
          trapFocusInsideModal.detachEvents();
          jQuery(document).off('.fid_force_migration');
          jQuery('#fid-migration-warning-modal').modal('hide');
          if (isSupportHelpNeeded) {
            toastr.success(window.strings.fidMigrationHelpSuccessText, '', toasterOptions);
          } else {
            window.location = '/admin/security';
          }
        },
        error: function (xhr, status, error) {
          isSupportHelpNeeded && toastr.error(window.strings.fidMigrationHelpErrorText, '', toasterOptions);
        }
      });
    });

    jQuery(document).on("pjax:start.fid_force_migration", function () {
      jQuery('#fid-migration-warning-modal').modal('hide');
    });

    jQuery(document).on("pjax:end.fid_force_migration", function () {
      $fidMigrationPopupBtn.click();
    });
    // ---

    // workspace switcher loading begins
    if(window.canLoadWorkspaceSwitcher) {
      $LAB.script(LAB_URL_LIST["workspace_switcher"]).wait(function(){
        window.workspaceSwitcherInstance = new Workspace(window.wsAccountData);
      });
    }
    // workspace switcher loading ends
  });

  // document ready callback handler ends

  $('body').on('click', "#LoggedOptions a:not('.toggle-button')", function () {
    $('#LoggedOptions').hide();
  });

  // Show red dot for quick help to the users who has not opened and seen freshservice status link.
  if (!localStorage.getItem('isFsStatusVisited')) {
    $('#quick_help_icon').addClass("notification_present");
  }

  $("#signout-link").click(function () {
    // When logout happens from FS the session state changed event is triggered for the same browser which inturn calls logout again.
    // We are adding this cookie for restricting omnibar logout
    ItilUtil.createOmnibarLogoutRestrictCookie();
  });

  jQuery("#profile-email-verification").fsBanner({
    content: I18n.t('js_translations.dynamic_banner.resend_email'),
    canClose: false,
    type: 'warning custom-warning'
  });

  jQuery('.profile-email-verification .activation-link:not(.sent)').on('click', function () {
    var $activationLinkElm = jQuery(this);
    var $profileEmailVerEle = jQuery("#profile-email-verification");
    var activationUrl = $profileEmailVerEle.data('activationUrl');
    var emailId = $profileEmailVerEle.data('emailId').toString();
    jQuery.ajax({
        url: activationUrl,
        type: 'PUT',
        dataType: "JSON",
        success: function (data) {
          $activationLinkElm.addClass('sent disabled-link').replaceWith($('<span>' + I18n.t('js_translations.dynamic_banner.activation_email_sent_info') + '</span>'));
          toastr.success(I18n.t('js_translations.dynamic_banner.activation_email_banner_info', {reply_email: emailId}));
          jQuery('#LoggedOptions').css('visibility', 'hidden')
        }
    });
  });

  jQuery("#onboarding-email-verification").fsBanner({
    content: '<button class="btn activation-link" type="button">' + I18n.t('js_translations.dynamic_banner.onboarding_resend_email') + '</button>',
    canClose: false,
    type: ''
  });

  jQuery('.onboarding-email-verification .activation-link:not(.sent)').on('click', function () {
    var $activationLinkElm = jQuery(this);
    var $profileEmailVerEle = jQuery("#onboarding-email-verification");
    var activationUrl = $profileEmailVerEle.data('activationUrl');
    var emailId = $profileEmailVerEle.data('emailId').toString();
    jQuery.ajax({
        url: activationUrl,
        type: 'PUT',
        dataType: "JSON",
        success: function (data) {
          $activationLinkElm.addClass('sent disabled-link').replaceWith($('<span>' + I18n.t('js_translations.dynamic_banner.activation_email_sent_info') + '</span>'));
          toastr.success(I18n.t('js_translations.dynamic_banner.activation_email_banner_info', {reply_email: emailId}));
          jQuery('#LoggedOptions').addClass('hide');
        }
    });
  });

  jQuery(".get-demo").on("click", function(ev){
    var demoBtn = jQuery(this);
    demoBtn.addClass("loading");
    ev.preventDefault(); // Send demo email
    jQuery.ajax({
      url: "/admin/account_additional_settings/demo_email",
      type: "POST",
      dataType: "JSON",
      success: function (response) {
        demoBtn.removeClass("loading");
        demoBtn.addClass("disabled");
        demoBtn.text(I18n.t("js_translations.user_onboarding.demo_req"));
        toastr.success(I18n.t('js_translations.user_onboarding.requested_msg'));
      },
      error: function(response) {
        demoBtn.removeClass("loading")
      }
    });
  });

  /*
    Takes care of removing/adding the beta feedback button in header
  */
  window.showHideBetaFeedbackBtn = function(targetURL) {
    var showBetaFeedbackBtn = Object.keys(window.BETA_FEATURES_HASH || {}).some(function(key){
      var betaFeature = window.BETA_FEATURES_HASH[key];
      var hasMatchedReg = ItilUtil && ItilUtil.checkIfURLMatchesRegex(betaFeature.urlRegexPatterns, targetURL);
      if(hasMatchedReg && betaFeature.hasFeature) {
        var isWLM = window.location.pathname.includes('a/workload');
        $('#custom-feedback-admin-pic').attr('src', isWLM ? '../../images/itil/shashank.jpg' : '../../images/itil/venkat.jpg').removeClass('custom-wlm-feedback default-beta-feedback').addClass(isWLM ? 'custom-wlm-feedback' : 'default-beta-feedback');
        $('#custom-feedback-intro').text(I18n.t(isWLM ? 'js_translations.workload_feedback.intro' : 'js_translations.beta_feedback.intro'));
        $('#custom-feedback-body').text(I18n.t(isWLM ? 'js_translations.workload_feedback.body' : 'js_translations.beta_feedback.body'));
        $('#beta-feedback-msg').attr("placeholder", I18n.t(isWLM ? 'js_translations.workload_feedback.placeholder' : 'js_translations.beta_feedback.placeholder'));
        jQuery('#beta-feedback-btn-container')
          .addClass('beta-fb-btn-shown')
          .attr('data-fb-subject', betaFeature.feedbackSubject)
          .attr('data-fb-mail-type', betaFeature.feedbackMailType);
        return true;
      }
    })

    if(!showBetaFeedbackBtn){
      jQuery('#beta-feedback-btn-container.beta-fb-btn-shown').removeClass('beta-fb-btn-shown');
    }
  };

  /**
   * Window load event hook
   */
  jQuery(window).load(function () {

    // Beta feedback button handler code
    var disableSubmit,
      $betaFBBox = jQuery("#beta-feedback-box"),
      $betaFBMsg = jQuery("#beta-feedback-msg"),
      $betaFBSubmitBtn = jQuery("#beta-feedback-submit-btn"),
      $betaFBSentBox = jQuery("#beta-feedback-sent-box"),
      $betaFBBbtnCont = jQuery('#beta-feedback-btn-container'),
      $document = jQuery(document);

    if(!window.appLoadedInModernPage) {
      window.showHideBetaFeedbackBtn(window.location.pathname);
    }

    //event bindings
    jQuery("#beta-feedback-btn").on("click", toggleFeedback);
    jQuery("#beta-feedback-cancel-btn").on("click", hideFeedback);
    $betaFBSubmitBtn.on("click", sendFeedback);
    $betaFBMsg.on("input propertychange", toggleFeedbackSend);

    // For closing feedback on Escape key
    $betaFBBox.keydown(function (e) {
      e.stopPropagation();
      if (e.key === 'Escape') {
        hideFeedback();
      }
    });

    function toggleFeedback(e) {
      e.stopPropagation();
      $betaFBBox.hasClass('hide') ? showFeedback() : hideFeedback();
    }

    function showFeedback() {
      $betaFBMsg.val("");
      $betaFBBox.removeClass("hide");
      toggleFeedbackSend();
      $betaFBMsg.focus();

      $document.on('click.betaFBEvent', function (e) {
        if (!(jQuery(e.target).parents('#beta-feedback-box').length != 0) && !$betaFBBox.hasClass('hide')) {
          $betaFBBox.addClass("hide");
          $document.off('click.betaFBEvent');
        }
      });
    }

    function hideFeedback() {
      $betaFBBox.addClass("hide");
      $document.off('click.betaFBEvent');
    }

    function toggleFeedbackSend() {
      disableSubmit = !($betaFBMsg.val().trim() !== "");
      $betaFBSubmitBtn.toggleClass("disabled", disableSubmit).attr('disabled', disableSubmit);
    }

    function sendFeedback() {
      jQuery.ajax({
        type: "POST",
        url: "/feedback",
        data: {
          "feedback_msg": $betaFBMsg.val().trim(),
          "feedback_subject": $betaFBBbtnCont.attr('data-fb-subject'),
          "feedback_mail_type": $betaFBBbtnCont.attr('data-fb-mail-type')
        },
        success: function (response) {
          hideFeedback();
          $betaFBSentBox.removeClass("hide");
          setTimeout(function () { $betaFBSentBox.addClass("hide") }, 2000);
        },
        error: function (response) {
          hideFeedback();
          ItilUtil.showToastr(I18n.t("js_translations.common.something_went_wrong"), "error");
        }
      });
    }

    // beta feedback button handler ends    
    
    setAutoAssignInfo();
  });
  
  $(document).on('shown.bs.modal', '#manage-availability-modal', function() {
      var mode = agentAvailabilityMode;
      var $modal = $('#manage-availability-modal');
      if ($modal.length && $modal.is(':visible')) {
        var $input = $modal.find('input[name="availability_mode"][value="' + mode + '"]');
        $input.prop('checked', true);
        $modal.find('#manage-availability-modal-submit').addClass('disabled');
      }
  });
  
  $(document).on('change', '#manage-availability-modal input[name="availability_mode"]', function() {
      var $submitBtn = $('#manage-availability-modal-submit');
      if ($submitBtn.hasClass('disabled')) {
        $submitBtn.removeClass('disabled');
      }
  });
  

  $(document).on('click', '#manage-availability-modal #manage-availability-modal-submit',  function() {
    var selectedType = $('#manage-availability-modal input[name="availability_mode"]:checked').val();
    var userId = window.current_user_id;
    var toasterOptions = { target: jQuery('body').hasClass('ember-application-body') ? '#ember-body-content' : '#body-container', timeOut: 5000 };
    privateApiAjax({
      type: 'PATCH',
      data: ItilUtil.protoJSONStringify({availability_mode : +selectedType}),
      dataType: "json",
      url: API_V2_PATH + '/agents/'+ userId +'/update_availability_mode',
      success: function (response) {
        agentAvailabilityMode = response.availability_mode;
        setAutoAssignInfo();
        $('#availabilty_toggle').prop('checked', response.available);
        $('#header-profile-avatar .availability').toggleClass('available', response.available);
        $('#availabilty_toggle').next('.toggle-button').toggleClass('active', response.available);
        toastr.success(I18n.t("js_translations.agent_auto_assign.auto_assign_type_success_msg"), '', toasterOptions);
      },
      error: function() {
        toastr.error(I18n.t("js_translations.agent_auto_assign.auto_assign_type_error_msg"), '', toasterOptions);
      } 
    });
    $('#manage-availability-modal').modal('hide');
  });
  
  function setAutoAssignInfo() {
    var $autoAssignInfo = $('.auto-assign-info .auto-assign-info-text');
    var infoMsg = agentAvailabilityMode === 1 ? 'js_translations.agent_auto_assign.assign_tickets_manually_info' 
                  : 'js_translations.agent_auto_assign.assign_tickets_automatically_info';
    $autoAssignInfo.text(I18n.t(infoMsg));
  }

})(jQuery);