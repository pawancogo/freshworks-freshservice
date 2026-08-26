jQuery(function syncStatus($) {

  var data = [];
  var integrations = [];
  var statusCounts = {};
  var filterSelected = 'all_status';
  var searchFilterSelected = 'all_integrations';
  var timerId = null;
  var queue = [];

  // Constants
  var POLLING_TIME = 5 * 60 * 1000;

  var STATUS_CONSTANTS = {
    ALL_STATUS: 'all_status',
    SUCCESS: 'success',
    IN_PROGRESS: 'in_progress',
    INCOMPLETE: 'incomplete',
    FAILED: 'failed',
  };

  var ALL_INTEGRATIONS = 'all_integrations';

  var PAGE_NAV_IDS = {
    SAAS_INTEGRATION: 'saas_integrations',
    SYNC_STATUS: 'sync_status',
  };

  var SYNC_ACTIONS = {
    SYNC_NOW: 'sync_now',
    RETRY: 'retry',
  };

  var STEPS = [
    'credential_verification',
    'app_sync_status',
    'app_user_sync_status',
    'app_user_usage_sync_status'];

  var NOT_STARTED = 'not_started';

  var STATUS_MAP = {
    [STATUS_CONSTANTS.SUCCESS]: {
      string: I18n.t('js_translations.saas_management.status.success'),
      className: 'success',
      iconClass: 'ficon-success',
      sync_step_key: 'success',
    },
    [STATUS_CONSTANTS.IN_PROGRESS]: {
      string: I18n.t('js_translations.saas_management.status.in_progress'),
      className: 'inprogress',
      iconClass: 'ficon-progress',
      sync_step_key: 'in_progress',
    },
    [STATUS_CONSTANTS.INCOMPLETE]: {
      string: I18n.t('js_translations.saas_management.status.incomplete'),
      className: 'incomplete',
      iconClass: 'ficon-exclamation-outline',
      sync_step_key: 'general',
    },
    [STATUS_CONSTANTS.FAILED]: {
      string: I18n.t('js_translations.saas_management.status.failed'),
      className: 'failed',
      iconClass: 'ficon-circle-cross',
      sync_step_key: 'failed',
    },
    [NOT_STARTED]: {
      string: I18n.t('js_translations.saas_management.status.not_started'),
      className: 'incomplete',
      iconClass: 'ficon-exclamation-outline',
      sync_step_key: 'general',
    },
  };

  var SELECTORS = {
    STATUS_CARDS_CONTAINER: {
      container: '.status-cards-container',
      CARD_CONTAINER: '.status-card-container',
      NULL_RESULTS: '.null-results',
      FILTER_BUTTON: '.filter-button',
      TRIANGLE_ICON: '.ficon-triangle',
      FILTER_BAR: '.sync-status-integrations .filter-bar-container',
      SYNC_STATUS_INTEGRATIONS: '.sync-status-integrations',
      STEPPER_STEPS: '.stepper-steps',
      STEPPER_COLLAPSED: '.stepper-collapsed',
      ALL_STATUS_FILTER: '.filter-button[data-filter="all_status"]',
    },
    NAV: {
      SAAS_APP_GALLERY: '.saas-app-gallery',
      SYNC_STATUS_CONTAINER: '.sync-status-container',
      SYNC_STATUS_NAVBAR: '#sync_status_navbar',
      SYNC_STATUS_SUBITEM: {
        SAAS_INTEGRATION: '.sync_status-navitem[data-nav-id=' +
            PAGE_NAV_IDS.SAAS_INTEGRATION + ']',
        SYNC_STATUS: '.sync_status-navitem[data-nav-id=' +
            PAGE_NAV_IDS.SYNC_STATUS + ']',
      },
    },
  };

  var CSV_REPORT_STATES = {
    SUCCESS: 'success',
    TRIGGERED: 'triggered',
    IN_PROGRESS: 'in_progress',
    FAILED: 'failed',
    NOT_AVAILABLE: 'not_available',
  };

  var CRED_VERIFICATION_STATES = {
    SUCCESS: 'SUCCESS',
    TRIGGERED: 'TRIGGERED',
    IN_PROGRESS: 'IN_PROGRESS',
    FAILED: 'FAILED',
    NOT_AVAILABLE: 'NOT_AVAILABLE',
  };

  // helpers
  function scheduleRefetch(time = 0) {
    $('.status-cards-container').
        removeClass(SELECTORS.STATUS_CARDS_CONTAINER.NULL_RESULTS.slice(1));
    clearTimeout(timerId);
    timerId = setTimeout(fetchData, time);
  }

  function toggleShimmer(force = false) {
    $(SELECTORS.NAV.SYNC_STATUS_CONTAINER).
        toggleClass('shimmer-loading', force);
  }

  function toggleLoading(force = false) {
    $(SELECTORS.NAV.SYNC_STATUS_CONTAINER).toggleClass('full-load', force);
  }

  function selectNavItem(navId) {
    $(SELECTORS.NAV.SAAS_APP_GALLERY).
        toggleClass('hide', navId !== PAGE_NAV_IDS.SAAS_INTEGRATION);
    $(SELECTORS.NAV.SYNC_STATUS_CONTAINER).
        toggleClass('show-tab', navId === PAGE_NAV_IDS.SYNC_STATUS);
    $(SELECTORS.NAV.SYNC_STATUS_SUBITEM.SAAS_INTEGRATION).
        toggleClass('selected', navId === PAGE_NAV_IDS.SAAS_INTEGRATION);
    $(SELECTORS.NAV.SYNC_STATUS_SUBITEM.SYNC_STATUS).
        toggleClass('selected', navId === PAGE_NAV_IDS.SYNC_STATUS);
  }

  function getIntegrationOptions() {
    var mySetObj = {};
    var result = integrations.reduce(function(acc, integrationObj) {
      if (!mySetObj[integrationObj.id]) {
        mySetObj[integrationObj.id] = true;
        acc.push({
          id: integrationObj.id,
          text: integrationObj.display_name,
        });
      }
      return acc;
    }, []);
    result.unshift({
      id: ALL_INTEGRATIONS,
      text: I18n.t('js_translations.all_integrations'),
    });
    return result;
  }

  function getTotalStatus(status_count = {}) {
    return Object.values(STATUS_CONSTANTS).reduce(function(acc, currStatus) {
      if (currStatus !== STATUS_CONSTANTS.ALL_STATUS) {
        return acc + (status_count[currStatus] || 0);
      }
      return acc;
    }, 0);
  }

  function getIconClass(status = 'success') {
    if (status === STATUS_CONSTANTS.SUCCESS) {
      return 'ficon-success success';
    }
    if (status === STATUS_CONSTANTS.FAILED) {
      return 'ficon-circle-cross failed';
    }
    if (status === STATUS_CONSTANTS.INCOMPLETE) {
      return 'ficon-exclamation-outline incomplete';
    }
    return 'ficon-bangle other';
  }

  function getTextClass(status = STATUS_CONSTANTS.SUCCESS) {
    if (status === STATUS_CONSTANTS.FAILED) {
      return STATUS_CONSTANTS.FAILED;
    }
    if (status === STATUS_CONSTANTS.INCOMPLETE) {
      return STATUS_CONSTANTS.INCOMPLETE;
    }
    return null;
  }

  function constructStepObject(id, key, integrationObj = {}) {
    var step_status = (integrationObj[key] || 'failed').toLowerCase();
    var status_key = STATUS_MAP[step_status].sync_step_key;
    var reason = integrationObj[key] &&
        (step_status === STATUS_CONSTANTS.FAILED ?
            integrationObj.error_message :
            '');

    var step_label = I18n.t('js_translations.saas_management.saas_sync.step', {
      number: id,
    });

    var step_info = I18n.t(
        'js_translations.saas_management.saas_sync.' + key + '.' +
        status_key, { reason });

    var text = '<strong class="step-label">' + step_label + '</strong>' +
        step_info;

    return {
      id,
      text: text,
      reason: reason,
      status: step_status,
      iconClass: getIconClass(step_status),
      textClass: getTextClass(step_status),
    };
  }

  function constructStepsObject(integrationObj) {
    var steps = STEPS.map(function(step, index) {
      return constructStepObject(index + 1, step, integrationObj);
    });

    for (var i = 1; i < steps.length; i++) {
      steps[i - 1].next_status = steps[i].status ||
          STATUS_CONSTANTS.INCOMPLETE;
    }
    if (integrationObj.overall_status ===
        STATUS_CONSTANTS.IN_PROGRESS) {
      steps[STEPS.indexOf(integrationObj.current_step) -
      1].next_status = STATUS_CONSTANTS.SUCCESS;
    }
    return steps;
  }

  // UI element components
  function createSearchDropdown() {
    $('#integrations_filter').select2({
      data: [],
    });
    addSearchDropdownListener();
  }

  function getMessageKey(key, hours) {
    var time_format = 'hours';
    if (hours > 23 && hours < 48) {
      time_format = 'days_singular';
    } else if (hours >= 48) {
      time_format = 'days_plural';
    }
    return 'js_translations.saas_management.saas_sync.messages.' + key + '_' +
        time_format;
  }

  function getErrorCsvMessage(
      error_report_state = CSV_REPORT_STATES.FAILED, csv_path = null) {
    switch (error_report_state.toLowerCase()) {
      case CSV_REPORT_STATES.SUCCESS:
        return I18n.t(
            'js_translations.saas_management.saas_sync.csv_error_report.success',
            {
              csv_url: csv_path,
              know_more_link: 'https://support.freshservice.com/en/support/solutions/articles/50000004764',
            });
      case CSV_REPORT_STATES.TRIGGERED:
      case CSV_REPORT_STATES.IN_PROGRESS:
        return I18n.t(
            'js_translations.saas_management.saas_sync.csv_error_report.in_progress',
            {
              know_more_link: 'https://support.freshservice.com/en/support/solutions/articles/50000004764',
            });
      case CSV_REPORT_STATES.FAILED:
      case CSV_REPORT_STATES.NOT_AVAILABLE:
      default:
        return I18n.t(
            'js_translations.saas_management.saas_sync.csv_error_report.failed',
            {
              know_more_link: 'https://support.freshservice.com/en/support/solutions/articles/50000004764',
            });
    }
  }

  function getFailedCredBannerMessage(integrationObj) {
    let integrationIds = getIntegrationIds(integrationObj.integration_id);
    let orchIntegrationId = integrationIds.orch_integration_id
    let saasIntegrationId = integrationIds.saas_integration_id
    let orchRegex =  new RegExp(`^${orchIntegrationId}$`);
    let saasRegex =  new RegExp(`^${saasIntegrationId}$`);
    if(window.saasAppList && integrationObj){
      integrationObj = window.saasAppList.find((app) => orchRegex.test(app.name) || saasRegex.test(app.name));
    }
    return I18n.t(
        'js_translations.saas_management.saas_sync.messages.failed_cred_banner',
        {
          anchor_class: 'fplugs-box',
          data_view: 'saas',
          ext_id: integrationObj ? integrationObj.id : ''
        });
  }

  function getIntegrationIds(integration_id){
    let integrationIds = {};

    if (integration_id === 'dropbox_business') {
      integrationIds = {
        orch_integration_id: `${integration_id.split("_")[0]}_-_orch`,
        saas_integration_id: `${integration_id.split("_")[0]}_-_saas_management`
      }
    } else {
      integrationIds = {
        orch_integration_id: `${integration_id}_-_orch`,
        saas_integration_id: `${integration_id}_-_saas_management`
      }
    }
    return integrationIds;
  }

  function getBannerContent(integrationObj) {
    if (integrationObj.credential_verification === CRED_VERIFICATION_STATES.FAILED) {
      return getFailedCredBannerMessage(integrationObj);
    } else if (integrationObj.error_report_available) {
      return getErrorCsvMessage(integrationObj.error_report_status, integrationObj.error_csv_path);
    }
  }

  function constructStatusCardMeta(integrationObj) {
    var integration = integrationObj.integration_id;
    var integration_name = integrationObj.integration_display_name;
    var status = (integrationObj.overall_status || 'failed').toLowerCase();
    var config_name = integrationObj.config_name;
    var steps = constructStepsObject(integrationObj);
    var current_step = integrationObj.current_step || STEPS[0];
    var message = '';

    if (status === STATUS_CONSTANTS.IN_PROGRESS) {
      var hours = integrationObj.usage_sync_period * 24;
      var key = getMessageKey('syncing_status', hours === 24 ? 23 : hours);
      message = I18n.t(key, {
        hours: hours,
        days: Math.floor(hours / 24),
      });
    } else {
      var hours_passed = Math.round(Math.floor(
          new Date() - new Date(integrationObj.last_sync_time)) / 36e5);
      message = I18n.t(getMessageKey('last_sync', hours_passed), {
        hours: hours_passed,
        days: Math.floor(hours_passed / 24),
      });
    }

    var subText = '';
    if (status === STATUS_CONSTANTS.IN_PROGRESS) {
      subText = I18n.t(
          'js_translations.saas_management.saas_sync.messages.software_synced',
          {
            number: integrationObj.success_app_count,
            total: integrationObj.total_app_count,
          });
    }

    var _dObj = new Date(integrationObj.next_scheduled_time);
    var timezoneShort = _dObj.toLocaleTimeString([], {
      hourCycle: 'h23',
      timeZoneName: 'short',
      hour: '2-digit',
      minute: '2-digit',
    }).slice(6);
    var timezoneLong = _dObj.toLocaleTimeString([], {
      hourCycle: 'h23',
      timeZoneName: 'long',
      hour: '2-digit',
      minute: '2-digit',
    }).slice(6);
    var time24h = _dObj.toLocaleTimeString([],
        { timeStyle: 'short', hourCycle: 'h23' });

    var nextSyncTime = time24h;
    var timeZoneString = ' ' + timezoneShort + ' (' + timezoneLong + ')';
    var current_step_no = STEPS.indexOf(current_step) + 1;
    var current_step_status = steps[current_step_no - 1].status;
    var current_step_reason = steps[current_step_no - 1].reason;
    var step_status_key = current_step_status === STATUS_CONSTANTS.FAILED ?
        'failed' :
        'general';

    var stepper = {
      steps: steps,
      step_class: STATUS_MAP[status].className,
      current_step_no: current_step_no,
      current_step_text: I18n.t(
          'js_translations.saas_management.saas_sync.' + current_step + '.' +
          step_status_key, { current_step_reason }),
      is_collapsed: integrationObj.credential_verification !== CRED_VERIFICATION_STATES.FAILED,
    };
    var action = '';
    if ([
      STATUS_CONSTANTS.SUCCESS,
      STATUS_CONSTANTS.INCOMPLETE,
      STATUS_CONSTANTS.FAILED].indexOf(status) > -1) {
      action = SYNC_ACTIONS.SYNC_NOW;
    }

    return {
      key: integrationObj.config_id,
      integration: integration,
      header: {
        profile: {
          url: integrationObj.image_url || '',
          title: config_name,
          subtitle: integration_name,
        },
        statusSubText: subText,
        status: status,
        badge: {
          className: STATUS_MAP[status].className,
          status: STATUS_MAP[status].string,
          iconClass: STATUS_MAP[status].iconClass,
        },
      },
      body: {
        hasWarningBanner: integrationObj.credential_verification === CRED_VERIFICATION_STATES.FAILED ? true : integrationObj.error_report_available,
        bannerContent: getBannerContent(integrationObj),
        hasStepperView: integrationObj.overall_status.toLowerCase() !==
            STATUS_CONSTANTS.SUCCESS,
        stepper: stepper,
        showNextSyncInfo: status === STATUS_CONSTANTS.SUCCESS || status ===
            STATUS_CONSTANTS.INCOMPLETE || status === STATUS_CONSTANTS.FAILED,
        nextSyncMessage: I18n.t(
            'js_translations.saas_management.saas_sync.messages.next_sync_info',
            {
              nextSyncTime: nextSyncTime,
              timezone: timeZoneString,
            }),
      },
      footer: {
        info: {
          info: message,
          customClass: status === STATUS_CONSTANTS.IN_PROGRESS ?
              '' :
              'ficon-reload',
        },
        hasActionBtn: status !== STATUS_CONSTANTS.IN_PROGRESS,
        action: action,
        buttonText: I18n.t('js_translations.sync_now'),
      },
    };
  }

  // Establish UI elements

  function establishNavbar() {

    function handleOnNavbarClick(e) {
      var targetObject = null;
      if (e.target.classList.contains('sync_status-navanchor')) {
        targetObject = e.target.parentElement;
      } else {
        targetObject = e.target;
      }

      if (!targetObject.classList.contains('sync_status-navitem')) {
        return;
      }

      var navId = targetObject.dataset.navId;
      selectNavItem(navId);
      if (navId === PAGE_NAV_IDS.SYNC_STATUS) {
        filterSelected = STATUS_CONSTANTS.ALL_STATUS;
        searchFilterSelected = ALL_INTEGRATIONS;
        toggleSelected();
        $(SELECTORS.STATUS_CARDS_CONTAINER.ALL_STATUS_FILTER).
            toggleClass('selected');
        updateIcon();
        scheduleRefetch();
      } else {
        clearTimeout(timerId);
      }
    }

    $(SELECTORS.NAV.SYNC_STATUS_NAVBAR).click(handleOnNavbarClick);
  }

  function establishButtonFilters() {
    var filters = HBSUtils.getTemplate('saas_management/filter_bar')({
      filters: Object.values(STATUS_CONSTANTS).map(function(filter) {
        return {
          filter: filter,
          number: 0,
          label: I18n.t('js_translations.saas_management.status.' + filter),
        };
      }),
    });
    $(SELECTORS.STATUS_CARDS_CONTAINER.FILTER_BAR).append(filters);
    $(SELECTORS.STATUS_CARDS_CONTAINER.FILTER_BUTTON +
        '[data-filter="' + filterSelected + '"]').addClass('selected');
    $(SELECTORS.STATUS_CARDS_CONTAINER.FILTER_BUTTON + '.selected').
        after('<span class="ficon-triangle"></span>');
  }

  function establishCardShimmers(count = 10) {
    var els = HBSUtils.getTemplate(
        'shimmers/card-detailed-list')({
      count: Math.min(count, 10),
    });
    $(SELECTORS.STATUS_CARDS_CONTAINER.container).empty().append(els);
  }

  function toggleSelected() {
    $(SELECTORS.STATUS_CARDS_CONTAINER.FILTER_BUTTON + '.selected').
        toggleClass('selected');
  }

  function updateIcon() {
    $('.ficon-triangle').remove();
    $(SELECTORS.STATUS_CARDS_CONTAINER.FILTER_BUTTON + '.selected').
        after('<span class="ficon-triangle"></span>');
  }

  function addFilterButtonListeners() {

    function handleOnFilterClicked(e) {
      if (e.target.className === 'filter-bar-container') return;
      var closestBtn = e.target.closest('button');
      var filterId = closestBtn.dataset.filter;
      toggleSelected();
      e.target.closest('button').classList.toggle('selected');
      updateIcon();
      filterSelected = filterId;
      scheduleRefetch();
    }

    $(SELECTORS.STATUS_CARDS_CONTAINER.FILTER_BAR).click(handleOnFilterClicked);
  }

  function addStepViewListener() {

    function handleOnStepperClicked(e) {
      if (!e.target.classList.contains('stepper-collapse-button')) return;

      var stepComponent = e.target.parentElement.querySelector(
          SELECTORS.STATUS_CARDS_CONTAINER.STEPPER_STEPS);
      var collapsedComponent = e.target.parentElement.querySelector(
          SELECTORS.STATUS_CARDS_CONTAINER.STEPPER_COLLAPSED);

      stepComponent.
          classList.
          toggle('collapsed');
      collapsedComponent.
          classList.
          toggle('collapsed');

      e.target.dataset.stepperView = e.target.dataset.stepperView === 'steps' ?
          'collapsed' :
          'steps';

      if (e.target.dataset.stepperView === 'steps') {
        e.target.innerHTML = I18n.t('js_translations.view_less_steps') +
            ' <i class="ficon-caret-up" />';
        stepComponent.classList.add('show-true');
        collapsedComponent.classList.remove('show-true');
      } else {
        e.target.innerHTML = I18n.t('js_translations.view_more_steps') +
            ' <i class="ficon-caret-down" />';
        collapsedComponent.classList.add('show-true');
        stepComponent.classList.remove('show-true');
      }
    }

    $('.status-cards-container').on('click', handleOnStepperClicked);
  }

  function addSearchDropdownListener() {
    $('#integrations_filter').on('change', function(e) {
      searchFilterSelected = e.target.value;
      toggleLoading(true);
      scheduleRefetch();
    });
  }

  function addModifySyncBtnListener() {
    function handleOnModifyClicked(e) {
      if (!e.target.classList.contains('modify-sync-btn')) {
        return;
      }
      var action = e.target.dataset.action;
      var card = e.target.closest(
          SELECTORS.STATUS_CARDS_CONTAINER.CARD_CONTAINER).dataset;

      if (action === SYNC_ACTIONS.SYNC_NOW) {
        doSync(card.integration, card.key);
      }
    }

    $(SELECTORS.STATUS_CARDS_CONTAINER.container).
        on('click', handleOnModifyClicked);
  }

  function renderFilter() {
    var integrationOptions = getIntegrationOptions();
    $('#integrations_filter').select2({
      data: integrationOptions,
    });
    $('#integrations_filter').select2('val', searchFilterSelected);
  }

  function renderStatusFilter(statusCounts) {
    Object.values(STATUS_CONSTANTS).forEach(function(filter) {
      $('button[data-filter="' + filter + '"] .filter-button-number').
          text(statusCounts[filter] || 0);
    });
  }

  function render() {
    renderStatusFilter(statusCounts);

    if (!data.length) {
      $(SELECTORS.STATUS_CARDS_CONTAINER.container).
          empty().
          append(HBSUtils.getTemplate('saas_management/noitems')({
            text: I18n.t(
                'js_translations.saas_management.saas_sync.messages.noitems_stage'),
          }));
      return;
    }

    var cardsMeta = data.map(constructStatusCardMeta);
    var cards = HBSUtils.getTemplate('saas_management/sync_status_cards')({
      cards: cardsMeta,
    });
    $(SELECTORS.STATUS_CARDS_CONTAINER.container).
        empty().
        append(cards);
  }

  function initPage() {
    toggleLoading(true);
    scheduleRefetch();
  }

  // API calls
  function fetchData() {
    var url = API_V2_PATH + '/saas-discovery';
    var dataParams = {};
    if (searchFilterSelected !== ALL_INTEGRATIONS) {
      dataParams.integration = searchFilterSelected;
    }
    if (filterSelected !== STATUS_CONSTANTS.ALL_STATUS) {
      dataParams.status = filterSelected.toUpperCase();
    }

    toggleShimmer(true);
    establishCardShimmers(statusCounts[filterSelected]);
    privateApiAjax({
      url: url,
      type: 'GET',
      data: dataParams,
      dataType: 'JSON',
      success: function(response) {
        integrations = response.meta.integrations || [];
        statusCounts = response.meta.status_count || {};
        statusCounts[STATUS_CONSTANTS.ALL_STATUS] = getTotalStatus(
            statusCounts);
        data = response.sync_statuses;
        render();
        if(queue.length) {
          var action = queue.shift();
          if(action.actionType === 'fn') {
            action.perform();
          }
        }
        renderFilter();
        toggleShimmer(false);
        toggleLoading(false);
        scheduleRefetch(POLLING_TIME);
      },
      error: function() {
        toggleShimmer(false);
        toggleLoading(false);
        $(SELECTORS.STATUS_CARDS_CONTAINER.container).
            empty().
            append(HBSUtils.getTemplate('saas_management/noitems')({
              text: I18n.t('js_translations.common.please_reload'),
            }));
        ItilUtil.showToastr(
            I18n.t('js_translations.common.something_went_wrong'), 'error');
      },
    });
  }

  function doSync(integration, config_id) {
    if (!integration || !config_id) {
      throw new Error('integration or config id not passed');
    }
    privateApiAjax({
      url: API_V2_PATH + '/saas-discovery/sync-now',
      type: 'POST',
      contentType: 'application/json',
      dataType: 'json',
      data: ItilUtil.protoJSONStringify({
        'integration': integration,
        'config_id': config_id,
      }),
      success: function() {
        scheduleRefetch();
      },
      error: function() {
        scheduleRefetch();
        ItilUtil.showToastr(
            I18n.t('js_translations.common.something_went_wrong'), 'error');
      },
    });
  }

  function init() {
    var navId = (location.hash || '#saas_integrations').slice(1);

    if (navId === 'sync_status') {
      var searchParams = new URLSearchParams(location.search);
      if (searchParams.size > 0) {
        filterSelected = searchParams.get('status');
        searchFilterSelected = searchParams.get('integration');
        var configSelectedForScroll = searchParams.get('config');
        if(configSelectedForScroll) {
          queue.push({
            actionType: 'fn',
            perform: () => {
              setTimeout(
                  () => jQuery('.sync_status-navitem')[0].scrollIntoView(), 0);
              var card = jQuery(
                  'div[data-key="' + configSelectedForScroll + '"]')[0];
              if (card) {
                setTimeout(() => card.scrollIntoView(), 0);
              }
            }
          });
        }
      }
      history.replaceState({}, document.title,
          '/admin/saas_management#sync_status');
    }

    selectNavItem(navId);
    $('#Pagearea').addClass('sync-status-page');
    establishNavbar();
    establishButtonFilters();
    establishCardShimmers();
    createSearchDropdown();
    addFilterButtonListeners();
    addStepViewListener();
    addModifySyncBtnListener();
    initPage();
  }

  init();
});
