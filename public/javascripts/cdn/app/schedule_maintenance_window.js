//= require ../../schedule_maintenance

// Created a global variable to use it across multiple files (change_summary and change_management_validation)
var maintenanceWindowData = {};

/**
 * Used to render maintenance window side widget
 */
function renderMaintenanceWindowSideWidget() {
    updateMWDateTime();
    maintenanceWindowData.isAddSMDisabled = !(maintenanceWindowData.hasStatusMaintenanceTempFeature && 
        (maintenanceWindowData.id || maintenanceWindowData.canUpsertScheduledMaintenance))
    if(window.HBSUtils) {
        jQuery('#maintenance-window-side-widget-wrapper').html(HBSUtils.getTemplate('change_summary/maintenance_window_widget')(maintenanceWindowData));
    }
    renderStatusPageWidget();
}

/**
 * Used to render the status page widget if associated with maintenance window
 */
function renderStatusPageWidget() {
    if(maintenanceWindowData.hasScheduleMaintenanceViewFeature && maintenanceWindowData.isITWorkspaceType) {
        privateApiAjax({
            url: SCHEDULE_MAINTENANCE_CONSTANTS.API_URL_LIST.STATUS_PAGES.replace('{workspaceId}', maintenanceWindowData.changeWorkspaceId || maintenanceWindowData.primary_ws_id),
            type: 'get',
            success: function(res) {
                maintenanceWindowData.statusPageId = (res.status_pages && res.status_pages[0] && res.status_pages[0].id) || '';
                if(maintenanceWindowData.statusPageId && maintenanceWindowData.statusPageRefId) {
                    privateApiAjax({
                        url: SCHEDULE_MAINTENANCE_CONSTANTS.API_URL_LIST.STATUS_MAINTENANCE.replace(/{(changeId|statusPageId|statusPageRefId)}/g, (_, key) => {
                            return maintenanceWindowData[key];
                          }),
                        type: 'get',
                        success: function(res) {
                            var maintenance = res.maintenance;
                            var date_format = jQuery('html').data('dateFormat');
                            date_format = DATE_FORMATS[date_format]['filter_format'];
                            var dateFormatted = I18n.t('js_translations.common.moment_format', {
                                date: date_format,
                                time: (window.current_user_time_format.fs_time_format == '12h' ? 'h:mm A' : 'H:mm')
                            });
                            maintenanceWindowData.statusMaintenanceId = maintenance.id;
                            maintenanceWindowData.statusMaintenanceDisplayId = maintenance.human_display_id;
                            maintenanceWindowData.statusMaintenancetitle = maintenance.title;
                            maintenanceWindowData.statusMaintenanceCreatedOn = maintenance.created_at && moment(maintenance.created_at).utcOffset(userTimeZone).format(dateFormatted);
                            maintenanceWindowData.statusMaintenanceUpdatedOn = maintenance.updated_at && moment(maintenance.updated_at).utcOffset(userTimeZone).format(dateFormatted);
                            maintenanceWindowData.isStatusMaintenanceUpdated = !moment(maintenance.created_at).isSame(moment(maintenance.updated_at));
                            maintenanceWindowData.statusMaintenanceStatus = I18n.t(SCHEDULE_MAINTENANCE_CONSTANTS.STATUS_MAINTENANCE_STATUS[maintenance.status]);
                            maintenanceWindowData.statusMaintenanceStatusClass = SCHEDULE_MAINTENANCE_CONSTANTS.STATUS_MAINTENANCE_STATUS_CLASS[maintenance.status];
                            jQuery('#maintenance-window-side-widget-wrapper').html(HBSUtils.getTemplate('change_summary/maintenance_window_widget')(maintenanceWindowData));
                        },
                        error: function() {
                            // overriding default error callback to avoid 404 route change
                        }
                    });
                } else if (maintenanceWindowData.statusPageId) {
                    jQuery('#maintenance-window-side-widget-wrapper').html(HBSUtils.getTemplate('change_summary/maintenance_window_widget')(maintenanceWindowData));
                }
            },
            error: function() {
                // overriding default error callback to avoid 404 route change
            }
        });
    }
}

/**
 * Used to update maintenance window start time and end time in user's preferred format
 */
function updateMWDateTime() {
    var dateFormatted = I18n.t('js_translations.common.moment_date_time_format', {
        date: 'DD MMM',
        time: (window.current_user_time_format.fs_time_format == '12h' ? 'h:mm A' : 'H:mm')
    });
    maintenanceWindowData.startTime = maintenanceWindowData.startTime && moment(maintenanceWindowData.startTime).format(dateFormatted);
    maintenanceWindowData.endTime = maintenanceWindowData.endTime && moment(maintenanceWindowData.endTime).format(dateFormatted);
}

/**
 * Created IIFE to create the iframe, and trigger and handle all the configured iframe events
 */
(function($){  
    ScheduleMaintenanceFormPanel = function(opts) {
        this.iframeManager;
        this.config = {
            URL: window.location.origin + "/a/change-legacy?",
            eventChannel: 'scheduleMaintenance',
            eventActions: {
                OPEN: 'open',
                CLOSE: 'close',
                COMPONENT_LOADED: "component-loaded",
                UPDATED: 'updated'
            }
        };

        this.initIframe(opts);
        this.onDestroyEvent();
    };

    ScheduleMaintenanceFormPanel.prototype = {

        initIframe(opts) {
            this.iframeManager = new IframeManager({
                iframeId: opts.iframeId,
                appendToCont: opts.appendToCont,
                url: this.getIframeUrl(opts.changeId),
                eagerLoad: true,
                eventChannel: this.config.eventChannel,
                eventActions: {
                    [this.config.eventActions.CLOSE]: this.onModalClose.bind(this),
                    [this.config.eventActions.COMPONENT_LOADED]: this.onIframeReady.bind(this),
                    [this.config.eventActions.UPDATED]: this.onIFrameUpdateEvents.bind(this)
                }
            });
        },

        getIframeUrl: function(changeId) {
            return this.config.URL + `changeId=${changeId}`;
        },

        onModalClose: function() {
            this.iframeManager.toggleIframe(false);
            $("body").removeClass("modal-in-iframe");
        },

        onIframeReady: function() {
            maintenanceWindowData.isLoaded = true;
            renderMaintenanceWindowSideWidget();
        },

        showIframePanel: function(eventData) {
            this.iframeManager.toggleIframe(true);
            $("body").addClass("modal-in-iframe");
            this.iframeManager.triggerIframeEvent(this.config.eventActions.OPEN, eventData);
        },

        /**
         * 
         * @param {Object} eventData 
         * @description action is called when iframe update event is triggered
         */
        onIFrameUpdateEvents: function(eventData) {
        if(eventData.channelType === SCHEDULE_MAINTENANCE_CONSTANTS.CHANNEL_TYPES.ASSOCIATE_MAINTENANCE_WINDOW 
            && eventData.maintenanceWindow && eventData.maintenanceWindow.id) {
            maintenanceWindowData.id = eventData.maintenanceWindow.id;
            maintenanceWindowData.name = eventData.maintenanceWindow.name;
            maintenanceWindowData.startTime = moment(eventData.maintenanceWindow.startTime).utcOffset(userTimeZone);
            maintenanceWindowData.endTime = moment(eventData.maintenanceWindow.endTime).utcOffset(userTimeZone);
            maintenanceWindowData.statusPageRefId = eventData.maintenanceWindow.statusPageRefId;
            maintenanceWindowData.noMisMatchError = true;
            renderMaintenanceWindowSideWidget();
        } else if(eventData.channelType === SCHEDULE_MAINTENANCE_CONSTANTS.CHANNEL_TYPES.SCHEDULE_MAINTENANCE_CREATE && eventData.data) {
            var data = eventData.data;
            var date_format = jQuery('html').data('dateFormat');
            date_format = DATE_FORMATS[date_format]['filter_format'];
            var dateFormatted = I18n.t('js_translations.common.moment_format', {
                date: date_format,
                time: (window.current_user_time_format.fs_time_format == '12h' ? 'h:mm A' : 'H:mm')
            });
            if(data.id) {
                maintenanceWindowData.id = data.id;
                maintenanceWindowData.name = data.name;
                maintenanceWindowData.startTime = moment(data.startTime).utcOffset(userTimeZone);
                maintenanceWindowData.endTime = moment(data.endTime).utcOffset(userTimeZone);
                maintenanceWindowData.noMisMatchError = true;
                updateMWDateTime();
            }
            maintenanceWindowData.statusPageRefId = data.statusMaintenanceId;
            maintenanceWindowData.statusMaintenanceId = data.statusMaintenanceId;
            maintenanceWindowData.statusMaintenanceDisplayId = data.statusMaintenanceDisplayId;
            maintenanceWindowData.statusMaintenanceCreatedOn = data.statusMaintenanceCreatedOn && moment(data.statusMaintenanceCreatedOn).utcOffset(userTimeZone).format(dateFormatted);
            maintenanceWindowData.statusMaintenanceUpdatedOn = data.statusMaintenanceUpdatedOn && moment(data.statusMaintenanceUpdatedOn).utcOffset(userTimeZone).format(dateFormatted);
            maintenanceWindowData.isStatusMaintenanceUpdated = !moment(data.statusMaintenanceCreatedOn).isSame(moment(data.statusMaintenanceUpdatedOn));
            maintenanceWindowData.statusMaintenancetitle = data.statusMaintenancetitle;
            maintenanceWindowData.statusMaintenanceStatus = data.statusMaintenanceStatus;
            maintenanceWindowData.statusMaintenanceStatusClass = data.statusMaintenanceStatusClass;
            jQuery('#maintenance-window-side-widget-wrapper').html(HBSUtils.getTemplate('change_summary/maintenance_window_widget')(maintenanceWindowData));
        } else if(eventData.channelType === SCHEDULE_MAINTENANCE_CONSTANTS.CHANNEL_TYPES.SCHEDULE_MAINTENANCE_DELETE) {
            maintenanceWindowData.statusPageRefId = null;
            maintenanceWindowData.statusMaintenanceId = null;
            jQuery('#maintenance-window-side-widget-wrapper').html(HBSUtils.getTemplate('change_summary/maintenance_window_widget')(maintenanceWindowData));
        }
        },

        onDestroyEvent: function() {
        //TODO:ITOM:SM: Add code to destroy iframe events
        }
    };

    $LAB.script(LAB_URL_LIST.iframe_manager).wait(function(){
    var scheduleMaintenanceFormPanel = new ScheduleMaintenanceFormPanel({
        appendToCont: $('body'),
        iframeId: "change_sm_form",
        changeId: change_id || context // change_id -> item.display_id; context -> item.id; if display_id not exists then fallbacks to id 
    });

    $(document).on("click.maintenance-window-side-widget", "#associate-maintenance-window", function() {
        scheduleMaintenanceFormPanel.showIframePanel.call(scheduleMaintenanceFormPanel, {
            eventType: 'open',
            workspaceId: maintenanceWindowData.changeWorkspaceId,
            channelType: SCHEDULE_MAINTENANCE_CONSTANTS.CHANNEL_TYPES.ASSOCIATE_MAINTENANCE_WINDOW
        });
    });

    $(document).on("click.maintenance-window-side-widget", "#publish-maintenance-window", function() {
        scheduleMaintenanceFormPanel.showIframePanel.call(scheduleMaintenanceFormPanel, {
            eventType: 'open',
            channelType: SCHEDULE_MAINTENANCE_CONSTANTS.CHANNEL_TYPES.SCHEDULE_MAINTENANCE_CREATE,
            maintenanceWindowId: jQuery("#maintenance-window-details").attr('data-value')
        });
    });

    $(document).on("click.maintenance-window-side-widget", "#change-sm-details-button", function() {
        scheduleMaintenanceFormPanel.showIframePanel.call(scheduleMaintenanceFormPanel, {
            eventType: 'open',
            channelType: SCHEDULE_MAINTENANCE_CONSTANTS.CHANNEL_TYPES.SCHEDULE_MAINTENANCE_DETAILS,
            id: maintenanceWindowData.statusMaintenanceId,
            maintenanceWindowId: jQuery("#maintenance-window-details").attr('data-value')
        });
    });

    $(document).on("click.maintenance-window-side-widget", "#change-sm-post-update", function() {
        scheduleMaintenanceFormPanel.showIframePanel.call(scheduleMaintenanceFormPanel, {
            eventType: 'open',
            channelType: SCHEDULE_MAINTENANCE_CONSTANTS.CHANNEL_TYPES.SCHEDULE_MAINTENANCE_POST_UPDATES,
            id: maintenanceWindowData.statusMaintenanceId,
            maintenanceWindowId: jQuery("#maintenance-window-details").attr('data-value')
        });
    });
});

})(jQuery);

jQuery(document).ready(function($){
    $(document).on("click.maintenance-window-side-widget", "#remove-maintenance-window", function() {
        var url = API_V2_PATH + "/changes/"+maintenanceWindowData.changeId,
        data_json = ItilUtil.jsonStringifyWrapper({maintenance_window: {id: null}});
        updateChangeWindowID(url, data_json);
    });
});
