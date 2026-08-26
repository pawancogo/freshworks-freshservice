var changeWindowData = {};
var ScheduleMaintenanceFormPanel;
(function($){
    ScheduleMaintenanceFormPanel = function(opts) {
        this.iframeManager;
        this.config = {
            URL: window.location.origin + "/a/schedule-maintenance?",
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
                url: this.getIframeUrl(opts.maintenanceWindowId),
                eagerLoad: true,
                eventChannel: this.config.eventChannel,
                eventActions: {
                    [this.config.eventActions.CLOSE]: this.onModalClose.bind(this),
                    [this.config.eventActions.COMPONENT_LOADED]: this.onIframeReady.bind(this),
                    [this.config.eventActions.UPDATED]: this.onIFrameUpdateEvents.bind(this)
                }
            });
        },

        getIframeUrl: function(maintenanceWindowId) {
            return this.config.URL + `maintenanceWindowId=${maintenanceWindowId}`;
        },

        onModalClose: function() {
            this.iframeManager.toggleIframe(false);
        },

        onIframeReady: function() {
            jQuery('#render-status-page-banner').removeClass('hide');
        },

        showIframePanel: function(eventData) {
            this.iframeManager.toggleIframe(true);
            this.iframeManager.triggerIframeEvent(this.config.eventActions.OPEN, eventData);
        },

        showDetailsModal: function() {
            this.iframeManager.toggleIframe(true);
            this.iframeManager.triggerIframeEvent(this.config.eventActions.OPEN, {
                eventType: this.config.eventActions.OPEN,
                channelType:  CHANGE_WINDOW_CONSTANTS.CHANNEL_TYPES.SCHEDULE_MAINTENANCE_DETAILS,
                workspaceId: changeWindowData.workspace_id,
                id: changeWindowData.statusMaintenanceId,
                currentStatusPageId: changeWindowData.statusPageId
            });
        },

        showUpdateModal: function () {
            this.showIframePanel({
                eventType: this.config.eventActions.OPEN,
                channelType:  CHANGE_WINDOW_CONSTANTS.CHANNEL_TYPES.SCHEDULE_MAINTENANCE_POST_UPDATES,
                id: changeWindowData.statusMaintenanceId,
                currentStatusPageId: changeWindowData.statusPageId
            });
        },

        showStatusPagesList: function() {
            // Multiple status pages - open Ember side modal via iframe
            this.showIframePanel({
                eventType: this.config.eventActions.OPEN,
                channelType: CHANGE_WINDOW_CONSTANTS.CHANNEL_TYPES.STATUS_PAGES_LIST,
                workspaceId: changeWindowData.workspace_id,
                maintenanceWindowId: changeWindowData.window_id
            });
        },

        showDisruptionsList: function (listMode) {
            this.showIframePanel({
                eventType: this.config.eventActions.OPEN,
                channelType: CHANGE_WINDOW_CONSTANTS.CHANNEL_TYPES.SCHEDULE_MAINTENANCE_LIST,
                workspaceId: changeWindowData.workspace_id,
                listMode: listMode || 'details'
            });
        },

        onIFrameUpdateEvents: function (eventData) {
            if(eventData.channelType === CHANGE_WINDOW_CONSTANTS.CHANNEL_TYPES.SCHEDULE_MAINTENANCE_CREATE) {
                // Multiple status pages flow: reload full banner to show all maintenances
                changeWindowMethods.renderStatusPageBanner();
            } else if(eventData.channelType === CHANGE_WINDOW_CONSTANTS.CHANNEL_TYPES.SCHEDULE_MAINTENANCE_DELETE) {
                changeWindowData.statusMaintenanceId = null;
                changeWindowData.status_page_ref_id = null;
                // Reload full banner to show updated state
                changeWindowMethods.renderStatusPageBanner();
            }
        },

        onDestroyEvent: function() {
            //TODO:ITOM:SM: Add code to destroy iframe events
        }
    };
})(jQuery);

var changeWindowMethods = (function($){

    var methods = {};

    /**
     * public
     * 
     * It is recommended to invoke this method inside document.ready or in a $LAB.script callback, so that handlebars can load in the meanwhile
     */
    methods.renderForm = function (data) {
        var templatesList = HBSUtils.getTemplates('change_management/change_window');

        data.action_type = (data.window_id ? 'update': 'create');

        new renderForm({
            el: "#render-hbs",
            data: data,
            compiledTemplateFn: (data.window_type == "cab_meetings") ? templatesList['cab'] : templatesList['form']
        });

        changeWindowData.new_page = true;
        changeWindowData.office_calendar = data.office_calendar;
        changeWindowData.google_calendar = data.google_calendar;
        changeWindowData.isD42Enabled = data.isD42Enabled;
        changeWindowMethods.getChangeFields();
        if (data.window_type == "cab_meetings") {
            $('.no-changes-added').removeClass('hide');
        }
    };

    // Template functions
    function renderForm(options) {        
        HBSComponent.apply(this, arguments);
        
        window.sticky = new SetupSticky();

        if(changeWindowData.single_worksapce_mode){
            changeWindowData.workspace_id = changeWindowData.primary_ws_id; 
        }
        
        if(changeWindowData.window_type == "cab_meetings"){
            $(document).off('.cab_meetings');

            var cab_nav = $('.cab-nav');
            $(window).on('scroll.cab_meetings', function(){ // Fixed nav
                if($(this).scrollTop() > cab_nav.offset().top - 60)
                    cab_nav.addClass('fixed-nav');
                else
                    cab_nav.removeClass('fixed-nav');
            });
            $('body').scrollspy({target: ".cab-nav", offset: -120});

            jQuery(document).ready(function () {
                invokeRedactor('invite_redactor', 'wf-cnt-fwd');
            });

            var attendees_list = options.data.user_list && (options.data.user_list.cab || []).concat(options.data.user_list.user || []) || [];

            $('#attendees').val(attendees_list).select2({
                closeOnSelect: false,
                multiple: true,
                minimumInputLength: 1,
                allowClear: true,
                ajax: {
                    type: 'get',
                    url: CHANGE_WINDOW_CONSTANTS.API_URL_LIST.ATTENDEES_LIST,
                    dataType: 'json',
                    contentType: "json",
                    data: function (term) {
                        return {
                            q: term,
                            include_cab: true
                        }
                    },
                    results: function (data) {
                        return {results: data};
                    }
                },
                initSelection : function (element, callback) {
                    user_data = options.data.user_list.user;
                    cab_data = options.data.user_list.cab;
                    
                    var attendees_obj = [];
                    user_data && _.filter(changeWindowData.meta.user_info, function(item){
                        if(user_data.indexOf(item.id) != -1){
                            attendees_obj.push({'id': item.id, 'name': item.name, 'email': item.email });
                        }
                    });

                    cab_data && _.filter(changeWindowData.meta.cab_info, function(item){
                        if(cab_data.indexOf(item.id) != -1){
                            attendees_obj.push({'id': item.id, 'name': item.name });
                        }
                    });
                    
                    if(attendees_obj.length){
                        callback(attendees_obj);
                    }
                },
                formatResult: changeWindowMethods.formatAttendees,
                formatSelection: changeWindowMethods.formatAttendees,
                specialFormatting: true,
                escapeMarkup: function(m) { return m; }
            });

            // Set criteria rules inside associate changes modal
            $(document).on('shown.bs.modal', '#associate_changes', function(){
                var container = $('#associate_changes-content'),
                    filter_list = $('#search-criteria .filter-list');
                $('#associate_changes-submit').addClass('disabled');
                container.find('.change-list').html('');
                container.find('.select-all').hide().prop('checked', false);
                container.find('.no-data').hide();

                filter_list.find('.select2-container').remove();
                filter_list.find('select').select2();
                if(filter_list.find('.filter-row').length == 0){
                    $('#search-criteria_btn').trigger('click');
                }
            });

            $(document).on('hide.bs.modal',"#associate_changes", function() {
                $('#associate_changes-content .filter-list').empty()
            });

            $(document).on('click', '#link_placeholder', function(ev){
                ev.preventDefault();
                $('#place-dialog').stick_in_parent({offset_top: ev.target.getBoundingClientRect().top})
                active_email_body = $('#invite_redactor'); // for placeholder
                $('#cab_invite .redactor_editor').trigger('click');
                jQuery('#place-dialog').slideDown('fast');
            });

            $(document).on('click.cab_meetings', '#reorder-changes', function(){
                changeWindowData.change_items = $('.linked_change_list').html();
                $(this).addClass('hide');
                $('#save-reorder, #cancel-reorder').removeClass('hide');
                $('.linked_change_list').addClass('ui-sortable').sortable({
                    handle: '.ficon-rearrange'
                });
                $('#associate-changes').addClass('disabled');
            });
            
            $(document).on('click.cab_meetings', '#save-reorder, #cancel-reorder', function(){
                $('#reorder-changes').removeClass('hide');
                $('#save-reorder, #cancel-reorder').addClass('hide');
                $('#associate-changes').removeClass('disabled');
                $('.linked_change_list').removeClass('ui-sortable');
            });

            $(document).on('click.cab_meetings', '#show_desc_link', function(e){
                e.preventDefault();
                $(this).remove();
                $('#show_desc_field').removeClass('hide');
            });

            $(document).on('blur.cab_meetings', '#window_name', function(event) {
                $('#invite_subject').val($(this).val());
            });

            $(document).on('input.cab_meetings', '#window_desc', function(event) {
                changeWindowMethods.getDescriptionCharCount($(this), $('.desc_counter'));
            });

            changeWindowMethods.getDescriptionCharCount($("#window_desc"), $('.desc_counter'));
        }

        changeWindowMethods.setMinDate('#duration_start_date, #duration_end_date');
        
        $('#suppress-alert input').itoggle();
        
        // when multi workspace, choose the first selected workspace from dropdown
        if (!changeWindowData.workspace_id) {
            changeWindowData.workspace_id = $("#visibility-select-workspaces").val();
        }
        
        changeWindowMethods.updateSuppressAlertToggleVisibility();
    };
    
    methods.updateSuppressAlertToggleVisibility = function() {
        var isAmsEnabledWS = changeWindowData.amsEnabledWorkspaces.includes(+changeWindowData.workspace_id);
        if (isAmsEnabledWS) {
            changeWindowData.isAlertSuppressionEnabled = true;
            $('#suppress-alert').show();
        } else {
            changeWindowData.isAlertSuppressionEnabled = false;
            $('#suppress-alert').hide();
        }
    }

    /**
     * 
     * @param {object} params - changeWindowData
     * @description this method is used to render impacted services of the changes that are associated to the maintenance window 
     * when page is loaded
     */
    methods.renderImpactedServicesOnPageLoad = function(params) {
        var impactedServicesPromise = methods.getImpactedServices(params);
        var assetPromise = methods.getAssetSubtypes();
        Promise.all([impactedServicesPromise, assetPromise])
        .then(function([{impactedServices, isNextPageExist}, assetTypes])  {
            if(assetTypes && assetTypes.length) {
                //serviceAssetTypeId will be asset type of the  "services" type
                // "services" type will always have parent_asset_type_id as null
                var serviceAssetType = assetTypes.find(function (assetType) {
                    return assetType.parent_asset_type_id === null;
                });
                changeWindowData.serviceTypeId = serviceAssetType && serviceAssetType.id;
            }
            changeWindowMethods.updateAssociatedImpactedServices(impactedServices, isNextPageExist);
        });
    }

    /**
     * 
     * @param {Object} params - changeWindowData
     * @description This method is used to fetch the impacted services list 
     */
    methods.getImpactedServices = function(params) {
        var url = CHANGE_WINDOW_CONSTANTS.API_URL_LIST.IMPACTED_SERVICES_LIST.replace('{id}', params.window_id);
        return new Promise(function (resolve, reject) {
            privateApiAjax({
                url: url,
                type: 'get',
                success: function(res){
                    var meta = res.meta;
                    resolve({
                        impactedServices: res.impacted_services, 
                        isNextPageExist: !!(meta && meta.current_page < meta.total_pages)
                    });
                },
                error: function() {
                    reject();
                }
            });
        });
    };

    /**
     * 
     * @param {Object} params - changeWindowData
     * @description This method is used to render impacted services of the changes that are associated to the maintenance window 
     * when a change is added / deleted from the maintenance window
     */
    methods.renderImpactedServices = function (params) {
        changeWindowMethods.getImpactedServices(params)
        .then(({impactedServices, isNextPageExist}) => {
            changeWindowMethods.updateAssociatedImpactedServices(impactedServices, isNextPageExist);
        });
    };

    /**
     * public
     * 
     * It is recommended to invoke this method inside document.ready or in a $LAB.script callback, so that handlebars can load in the meanwhile
     */
    methods.renderEditOrShowPage = function (params) {
        var templatesList = HBSUtils.getTemplates('change_management/change_window');

        privateApiAjax({
            url: CHANGE_WINDOW_CONSTANTS.API_URL_LIST.SHOW.replace('{type}', params.window_type).replace('{id}', params.window_id),
            type: 'get',
            success: function(res){
                var response = res[(params.window_type).substring(0, (params.window_type).length - 1)];
                response.name = unescapeHtml(response.name);
                response.description = unescapeHtml(response.description);
                changeWindowData.repeatInfo = response.change_event.additional_info.repeat_info;
                changeWindowData.window_id = params.window_id;
                changeWindowData.window_type = params.window_type;
                changeWindowData.name = response.name;
                changeWindowData.description = response.description;
                changeWindowData.startDate = ItilUtil.getDateOrTime(response.start_time);
                changeWindowData.endDate = ItilUtil.getDateOrTime(response.end_time);
                changeWindowData.startTime = ItilUtil.getDateOrTime(response.start_time, true);
                changeWindowData.endTime = ItilUtil.getDateOrTime(response.end_time, true);
                changeWindowData.updateType = "";
                changeWindowData.meta = res.meta;
                changeWindowData.status_page_ref_id = response.status_page_ref_id;
                changeWindowData.workspace_id = response.workspace_id;
                changeWindowData.isD42Enabled = params.isD42Enabled;

                params.action_type = (params.window_id ? 'update': 'create');

                new renderForm({
                    el: "#render-hbs",
                    data: $.extend(params, response),
                    compiledTemplateFn: (params.window_type == "cab_meetings") ? templatesList['cab'] : templatesList['form']
                });

                if(params.window_type === CHANGE_WINDOW_CONSTANTS.WINDOW_TYPES.MAINTENANCE_WINDOWS
                    && params.show_page
                    && changeWindowData.hasScheduleMaintenanceViewFeature) {
                        if(changeWindowData.isITWorkspaceType) {
                            changeWindowMethods.renderStatusPageBanner();
                        }
                }              
                if(params.window_type == "cab_meetings"){
                    changeWindowData.reminderInfo = response.change_event.reminder_info.meeting_reminder.description;
                    changeWindowData.google_calendar = params.google_calendar;
                    changeWindowData.office_calendar = params.office_calendar;
                    if(params.cab_agenda && params.cab_agenda.length <= 1){
                        $('#reorder-changes').addClass('hide');
                    }
                    if(params.cab_agenda && params.cab_agenda.length === 0){
                        $('.no-changes-added').removeClass('hide');
                    }

                    if(params.description == ''){
                        $('#show_desc_link').removeClass('hide');
                        $('#show_desc_field').addClass('hide');
                    }
                }

                changeWindowMethods.getChangeFields(response.change_event.criteria, res.meta);

                // Set Date and time
                $('#duration_start_date').val(changeWindowData.startDate);
                $('#duration_end_date').val(changeWindowData.endDate);
                $('#duration_start_time').val(changeWindowData.startTime);
                $('#duration_end_time').val(changeWindowData.endTime);

                if(params.show_page){ // Disable all fields
                    $('.change-window-form').find('input, select, textarea').prop('disabled', true).addClass('disabled');
                    $('#add-entry-criteria').hide();
                    $('#freeze-window input').itoggle();
                    
                    if(params.window_type == "cab_meetings"){
                        $('.linked_change_list').find('.remove-change, textarea').addClass('disabled')
                                        .end().find('.ficon-rearrange').remove();
                        $('.redactor_box, #invite_subject').addClass('disabled');
                    } 
                }

                if(changeWindowData.repeatInfo && changeWindowData.repeatInfo.ends_on){
                    var ends_on = ItilUtil.getDateOrTime(changeWindowData.repeatInfo.ends_on);
                    $('#repeat_ends_on_date').val(ends_on);
                    changeWindowData.repeatInfo.ends_on = ends_on;
                    $('#repeat_every_div .count').val(1).prop('disabled', true);
                }
                else{
                    $('#repeat_ends_on_date').prop('disabled', true);
                }
                if(response.itil_changes) {
                    changeWindowMethods.updateAssociatedChanges(response.itil_changes)
                }
                ItilUtil.redefineWsSelect2("#visibility-select-workspaces");
                if(isMultiWs){
                    $("#visibility-select-workspaces").select2('val', changeWindowData.workspace_id);
                }

                if(params.edit_page){
                    if(params.window_type === "cab_meetings" && $(".linked_change_list .change-card").length === 0) {
                        $("#run-meeting").addClass("disabled");
                    }
                    // Select Duration END value based on Duration START value
                    datetime_pair_automation('#duration_start_date', '#duration_start_time', '#duration_end_date', '#duration_end_time');
                }
            }
        });
    };

    methods.initScheduleMaintenanceFormPanel = function() {
        if(changeWindowData.scheduleMaintenanceFormPanel) return;
        privateApiAjax({
            url: CHANGE_WINDOW_CONSTANTS.API_URL_LIST.AGENTS_GROUPS,
            type: 'get',
            success: function(res) {
                changeWindowData.agents = res.agents || [];
            },
            error: function() {
                // overriding default error callback to avoid 404 route change
            }
        });
        $LAB.script(LAB_URL_LIST.iframe_manager).wait(function(){
            if(!isNaN(changeWindowData.window_id) && changeWindowData.hasScheduleMaintenanceViewFeature) {
                var scheduleMaintenanceFormPanel = new ScheduleMaintenanceFormPanel({
                    appendToCont: $('body'),
                    iframeId: "schedule_maintenance_new_form",
                    maintenanceWindowId: changeWindowData.window_id
                });
                changeWindowData.scheduleMaintenanceFormPanel = scheduleMaintenanceFormPanel;
    
                $(document).on("click.maintenance_calender", "#publish-maintenance-window-btn", function() {
                    var panel = changeWindowData.scheduleMaintenanceFormPanel;
                    if (panel && panel.showStatusPagesList) {
                        panel.showStatusPagesList.call(panel);
                    } else {
                        console.error('scheduleMaintenanceFormPanel or showStatusPagesList not available', panel);
                    }
                });
            
                $(document).on("click.maintenance_calender", "#post-update-btn", function(event) {
                    event.preventDefault();
                    var panel = changeWindowData.scheduleMaintenanceFormPanel;
                    if (panel && panel.showDisruptionsList) {
                        panel.showDisruptionsList.call(panel, 'update');
                    } else {
                        console.error('scheduleMaintenanceFormPanel or showDisruptionsList not available', panel);
                    }
                });

                $(document).on("click.maintenance_calender", "#publish-maintenance-btn", function(event) {
                    event.preventDefault();
                    // Check if limit is reached
                    if ($(this).hasClass('disabled')) {
                        return false;
                    }
                    var panel = changeWindowData.scheduleMaintenanceFormPanel;
                    if (panel && panel.showStatusPagesList) {
                        panel.showStatusPagesList.call(panel);
                    } else {
                        console.error('scheduleMaintenanceFormPanel or showStatusPagesList not available', panel);
                    }
                });

                $(document).on("click.maintenance_calender", ".schedule-maintenance-details-link", function(event) {

                    event.preventDefault();
                    var maintenanceId = $(this).data('maintenance-id');
                    var currentStatusPageId = $(this).data('status-page-id');
                    changeWindowData.statusMaintenanceId = maintenanceId;
                    changeWindowData.statusPageId = currentStatusPageId || changeWindowData.statusPageId;
                    var panel = changeWindowData.scheduleMaintenanceFormPanel;
                    if (panel && panel.showDetailsModal) {
                        panel.showDetailsModal.call(panel);
                    } else {
                        console.error('scheduleMaintenanceFormPanel or showDetailsModal not available', panel);
                    }
                });

                $(document).on("click.maintenance_calender", "#show-more-maintenances-btn", function(event) {
                    event.preventDefault();
                    var panel = changeWindowData.scheduleMaintenanceFormPanel;
                    if (panel && panel.showDisruptionsList) {
                        panel.showDisruptionsList.call(panel, 'details');
                    } else {
                        console.error('scheduleMaintenanceFormPanel or showDisruptionsList not available', panel);
                    }
                });
            }
        });
    }

    methods.renderStatusPageBanner = function() {
        changeWindowMethods.initScheduleMaintenanceFormPanel();
        privateApiAjax({
            url: CHANGE_WINDOW_CONSTANTS.API_URL_LIST.STATUS_PAGES.replace('{workspaceId}', changeWindowData.workspace_id || changeWindowData.primary_ws_id),
            type: 'get',
            success: function(res) {
                // Store all status pages for later filtering
                changeWindowData.allStatusPages = res.status_pages || [];
                changeWindowData.statusPageId = res.status_pages && res.status_pages[0] && res.status_pages[0].id;
                // For multiple status pages, we don't need status_page_ref_id
                if (changeWindowData.statusPageId) {
                    const urlTemplate = CHANGE_WINDOW_CONSTANTS.API_URL_LIST.STATUS_MAINTENANCES;
                    privateApiAjax({
                        url: urlTemplate.replace(/{(window_id|statusPageId|status_page_ref_id)}/g, (_, key) => {
                            return changeWindowData[key];
                        }),
                        type: 'get',
                        success: function (res) {
                            // Multiple status pages endpoint returns array
                            var scheduleMaintenances = res.maintenances || [];

                            var formattedMaintenances = [];
                            var date_format = jQuery('html').data('dateFormat');
                            date_format = DATE_FORMATS[date_format]['filter_format'];
                            var dateFormatted = I18n.t('js_translations.common.moment_format', {
                                date: date_format,
                                time: (window.current_user_time_format.fs_time_format == '12h' ? 'h:mm A' : 'H:mm')
                            });

                            // Process each maintenance
                            formattedMaintenances = scheduleMaintenances.map(function (maintenance, index) {
                                var statusPage = changeWindowData.allStatusPages.find(function (sp) {
                                    return sp.id === maintenance.status_page_id;
                                });
                                var formattedMaintenance = {
                                    statusMaintenanceId: maintenance.id,
                                    statusMaintenanceDisplayId: maintenance.human_display_id,
                                    statusPageId: maintenance.status_page_id,
                                    canUpsertScheduledMaintenance: changeWindowData.canUpsertScheduledMaintenance,
                                    statusMaintenanceTitle: maintenance.title,
                                    statusPageName: statusPage ? statusPage.name : ''
                                };                                
                                formattedMaintenance.statusMaintenanceCreatedOn = maintenance.created_at && moment(maintenance.created_at).utcOffset(userTimeZone).format(dateFormatted);
                                formattedMaintenance.statusMaintenanceUpdatedOn = maintenance.updated_at && moment(maintenance.updated_at).utcOffset(userTimeZone).format(dateFormatted);
                                formattedMaintenance.statusMaintenanceStatus = I18n.t(CHANGE_WINDOW_CONSTANTS.STATUS_MAINTENANCE_STATUS[maintenance.status]);
                                formattedMaintenance.statusMaintenanceStatusClass = CHANGE_WINDOW_CONSTANTS.STATUS_MAINTENANCE_STATUS_CLASS[maintenance.status];

                                // Update user data for the first maintenance (primary) or if user exists
                                if (maintenance.user_id && changeWindowData.agents) {
                                    changeWindowMethods.updateStatusMaintenanceCreatedUserData(maintenance.user_id, formattedMaintenance);
                                }

                                return formattedMaintenance;
                            });

                            // Store raw scheduleMaintenances for Ember
                            changeWindowData.statusMaintenancesArray = scheduleMaintenances;
                            
                            // Calculate available status pages (ones without maintenance)
                            if (changeWindowData.allStatusPages) {
                                var statusPageIdsWithMaintenance = scheduleMaintenances.map(function(m) {
                                    return m.status_page_id;
                                });
                                changeWindowData.statusPagesWithoutMaintenance = changeWindowData.allStatusPages.filter(function(sp) {
                                    return statusPageIdsWithMaintenance.indexOf(sp.id) === -1;
                                });
                            } else {
                                changeWindowData.statusPagesWithoutMaintenance = changeWindowData.allStatusPages || [];
                            }

                            // Calculate limit reached (one maintenance per status page max)
                            var totalStatusPages = changeWindowData.allStatusPages ? changeWindowData.allStatusPages.length : 0;
                            var isLimitReached = formattedMaintenances.length >= totalStatusPages;

                            // Widget display logic: show only first 2 maintenances
                            var countToShow = 2;
                            var visibleMaintenances = formattedMaintenances.slice(0, countToShow);
                            var showMoreButton = formattedMaintenances.length > countToShow;
                            var remainingCount = formattedMaintenances.length - countToShow;
                            var hasMaintenancesNotCompleted = scheduleMaintenances.some(m => m.status !== CHANGE_WINDOW_CONSTANTS.STATUS_MAINTENANCE_STATUS_COMPLETED);
                            
                            jQuery('#render-status-page-banner').html(HBSUtils.getTemplate('status-page/banner')({
                                statusMaintenanceId: formattedMaintenances.length > 0 ? formattedMaintenances[0].statusMaintenanceId : null,
                                maintenanceWindowLabel: changeWindowData.maintenanceWindowLabel,
                                statusMaintenances: formattedMaintenances,  // Full list for data
                                visibleMaintenances: visibleMaintenances,    // Visible in widget
                                showMoreButton: showMoreButton,
                                remainingCount: remainingCount,
                                isLimitReached: isLimitReached,
                                canUpsertScheduledMaintenance: changeWindowData.canUpsertScheduledMaintenance || true,
                                hasMaintenancesNotCompleted
                            }));
                        },
                        error: function() {
                            // overriding default error callback to avoid 404 route change
                        }
                    });
                } else if (changeWindowData.statusPageId) {
                    // For cases without maintenance data, all status pages are available
                    changeWindowData.statusPagesWithoutMaintenance = changeWindowData.allStatusPages || [];
                    
                    // Pass empty maintenances array
                    jQuery('#render-status-page-banner').html(HBSUtils.getTemplate('status-page/banner')({
                        statusMaintenanceId: null,
                        statusMaintenances: [],
                        maintenanceWindowLabel: changeWindowData.maintenanceWindowLabel,
                        canUpsertScheduledMaintenance: changeWindowData.canUpsertScheduledMaintenance
                    }));
                }
            },
            error: function() {
                // overriding default error callback to avoid 404 route change
            }
        });
    }

    methods.updateStatusMaintenanceCreatedUserData = function(userId, statusMaintenance) {
        var user = changeWindowData.agents.find(function(agent){
            return agent.id == userId;
        }) || { name: I18n.t('js_translations.change_windows.forgotten_user'), email: '' };
        statusMaintenance.statusMaintenanceUserName = user.name || `${user.first_name || ''} ${user.last_name || ''}`;
        if(userId === window.current_user_id) {
			statusMaintenance.statusMaintenanceUserName += ` (${I18n.t('js_translations.change_windows.me')})`;
		}
        if(user.deleted) {
            statusMaintenance.statusMaintenanceUserName = `${statusMaintenance.statusMaintenanceUserName} (${I18n.t('js_translations.deactivation.deactivated')})`
        }
        statusMaintenance.statusMaintenanceUserEmail = user.email || user.primary_email;
    }

    // Create maintenance window
    methods.createAndUpdateWindow = function(formdata){
        if(changeWindowData.window_id){
            var type = 'put',
                url = CHANGE_WINDOW_CONSTANTS.API_URL_LIST.SHOW.replace('{type}', changeWindowData.window_type).replace('{id}', changeWindowData.window_id);
        }
        else{
            var type = 'post',
                url = CHANGE_WINDOW_CONSTANTS.API_URL_LIST.CREATE.replace('{type}', changeWindowData.window_type);
        }

        privateApiAjax({
            url: url,
            type: type,
            dataType: "json",
            data: formdata,
            success: function(res){
                var action_type = (type == 'put' ? 'update' : 'create');

                toastr.success(I18n.t('js_translations.change_windows.'+action_type+'_msg.'+changeWindowData.window_type));
                
                setTimeout(function(){
                    if(changeWindowData.window_id)
                        window.location = "/itil/"+changeWindowData.window_type+'/'+changeWindowData.window_id;
                    else if(changeWindowData.window_type === CHANGE_WINDOW_CONSTANTS.WINDOW_TYPES.MAINTENANCE_WINDOWS)
                        window.location = "/itil/"+changeWindowData.window_type+'/'+ res.maintenance_window.id;
                    else
                        window.location = "/itil/calendar?type=change";
                }, 2000);
            }
        });
    };

    // Get all change fields for entry critera
    methods.getChangeFields = function(criteria_data, meta_data){
        var current_workspace_id = changeWindowData.workspace_id || $("#visibility-select-workspaces").val();
        var url = CHANGE_WINDOW_CONSTANTS.API_URL_LIST.CHANGE_FIELDS + "?workspace_id=" +current_workspace_id;
        privateApiAjax({
            url: url,
            type: 'get',
            success: function(res){
                var change_fields = res.change_fields,
                    // For translations
                    ignore_fields = ['custom_checkbox', 'nested_field', 'custom_date', 'custom_dropdown', 'custom_text', 'custom_paragraph', 'custom_number', 'custom_decimal', 'custom_multi_select_dropdown', 'custom_content', 'custom_lookup', 'custom_multi_lookup'],
                    default_searchable_fields = ['agent', 'owner_id', 'department', 'department_id', 'asset', 'config_items', 'impacted_service_ids'];
                    var lookup_fields = {};
                _.filter(change_fields, function(obj){ // Translate api fields label text
                    if(ignore_fields.indexOf(obj.field_type) == -1){
                        if (changeWindowData.get_change_window_condition_label[obj.name]) {
                            obj.label = changeWindowData.get_change_window_condition_label[obj.name];
                        } else {
                            obj.label = I18n.t('js_translations.api_form_fields.change.'+obj.name);
                        }
                    }
                    if(obj.name == 'group'){ // Add group choices
                        obj.choices = {};
                        obj.name = 'group_id';
                        $.each(raw_store_data.group, function(){
                            obj.choices[this.id] = this.name;
                        });
                    }
                    else if(obj.name == 'agent'){
                        obj.name = 'owner_id';
                    }
                    else if(obj.name == 'department'){
                        if(changeWindowData.isMSP){
                            obj.label = I18n.t('js_translations.api_form_fields.change.'+obj.name+'_msp');
                        }
                        obj.name = 'department_id';
                    } else if(obj.field_type == 'custom_lookup' || obj.field_type == 'custom_multi_lookup') {
                        obj.module_name = 'change';
                        obj.name = obj.column_name;
                        obj.dom_type = 'dropdown_blank';
                        lookup_fields[obj.name] = obj.data_source;
                    }
                });

                var isD42Enabled = (changeWindowData.isD42Enabled === true || changeWindowData.isD42Enabled === 'true');

                // Add asset field
                change_fields.push({"name": "config_items",
                    "label": I18n.t('js_translations.api_form_fields.change.asset'),
                    "field_type": "default_asset",
                    "choices": [],
                    "nested_fields": []
                });

                // Show impacted services field for:
                // - CAB meetings: Never show (excluded from impacted services)
                // - Maintenance windows: Only show when ITAM flag (isD42Enabled) is OFF
                var shouldShowImpactedServices = changeWindowData.window_type !== "cab_meetings" && 
                    (changeWindowData.window_type !== "maintenance_windows" || !isD42Enabled);
                
                if(shouldShowImpactedServices) {
                    var impactedServicesLabel = isD42Enabled
                        ? I18n.t('js_translations.api_form_fields.change.impacted_business_services')
                        : I18n.t('js_translations.api_form_fields.change.impacted_services');

                    change_fields.push({"name": "impacted_service_ids",
                        "label": impactedServicesLabel,
                        "field_type": 'multiselect_choicelist',
                        "choices": [],
                        "nested_fields": []
                    });
                }

                var ignore_field_types = ['default_change_window', 'default_planned_start_date', 'default_planned_end_date', 'default_planned_effort', 'custom_date', 'default_requester', 'default_subject', 'default_description', 'custom_text', 'custom_paragraph', 'custom_content'];

                changeWindowData.change_fields = change_fields;
                if(meta_data){
                     meta_data['lookupFields'] = lookup_fields;
                }
                $('#condition-criteria').conditionFilter({
                    'ignore_field_types': ignore_field_types,
                    'ops_list' : {
                            'choicelist': ['is', 'is_not'],
                            'checkbox': ['is'],
                            'nestedlist': ['is'],
                            'numeric': ["is", "is_not", "greater_than", "less_than"],
                            'date': ["between"],
                            'multiselect_choicelist': ['is_empty', 'is_not_empty', 'includes_any', 'does_not_include']
                    },
                    'fieldsJSON': change_fields,
                    'unique_selection': true,
                    'searchable_fields': default_searchable_fields.concat(Object.keys(lookup_fields || {})),
                    'set_data': changeWindowMethods.processFilterData(criteria_data, true) || [],
                    'meta_data': meta_data || [],
                    'lookup_fields': ["custom_lookup_bigint", "custom_multi_lookup", "custom_lookup"],
                    'services_ci_type': changeWindowData.servicesCiType
                });

                if(changeWindowData.window_type == "cab_meetings"){
                    ignore_field_types = ['default_change_window', 'default_requester', 'default_subject', 'default_description', 'custom_text', 'custom_paragraph', 'default_asset', 'custom_content', 'default_planned_effort'];

                    $('#search-criteria').conditionFilter({
                        'ignore_field_types': ignore_field_types,
                        'ops_list' : {
                            'choicelist': ['is', 'is_not', 'includes', 'does_not_include'],
                            'checkbox': ['is'],
                            'nestedlist': ['is'],
                            'numeric': ["is", "is_not", "greater_than", "less_than"],
                            'date': ["between"],
                            'multiselect_choicelist': ['is_empty', 'is_not_empty', 'includes_any', 'does_not_include']
                        },
                        'fieldsJSON': change_fields,
                        'unique_selection': true,
                        'searchable_fields': default_searchable_fields.concat(Object.keys(lookup_fields || {})),
                        'set_data': [],
                        'meta_data': meta_data || []
                    });
                }

                if(changeWindowData.new_page && changeWindowData.window_type != "cab_meetings"){
                    $('#condition-criteria_btn').trigger('click');
                    $('.filter-autosuggest').trigger('blur');
                }
            }
        });
    };

    methods.getRepeatInfo = function() {
        var repeatJson = {};
        if($("#repeat_every_checkbox").prop("checked")){
            var $repeatDiv = $('#repeat_every_div');

            repeatJson["interval"] = parseInt($("#interval").val());
            repeatJson["frequency"] = $("#frequency").val();
            if($("#frequency").val() == CHANGE_WINDOW_CONSTANTS.WEEKLY) {
                var dayList = [];
                $('[name="day-selector"]:checked').each(function() {
                    dayList.push(parseInt($(this).val()));
                });
                repeatJson["day_list"] = dayList;
            }
            if ($('input[name="end-meeting"]:checked').val() == "on_date") {
                repeatJson["ends_on"] = $repeatDiv.find("#repeat_ends_on_date").val();
            } else {
                repeatJson["occurrence_count"] = parseInt($repeatDiv.find(".end-select").find(".count").val());
            }
            return repeatJson;
        }
    };

    methods.getReminderInfo = function() {
        return { "meeting_reminder": {"subject": $("#invite_subject").val(), "description": $("#invite_redactor").val()},
                 "agenda_reminder": {} // {"description": ""}
                };
    };

    methods.setMinDate = function(elm){
        $(elm).datepicker({
            'dateFormat': getDateFormat("form_datepicker"),
            'minDate' : new Date($('#todayDate').val())
        });
    };

    methods.hasDateTime = function(){
        var start = $('#duration_start_date').valid(),
              end = $('#duration_end_date').valid();

        return start && end;
    };

    methods.getCriteriaJSON = function(){
        var fields_list = $('#filter-criteria-list li'), li_json = {};

        $.each(fields_list, function(){
            var values = $(this).find('select').val();
            values && (li_json[$(this).attr('data-field')] = values);
        });
        return li_json;
    };

    methods.processFilterData = function(criteria_data, set_data){
        var filter_rules = criteria_data || $('#condition-criteria').conditionFilter({
                                'get_data': true,
                                'fieldsJSON': changeWindowData.change_fields });

        return changeWindowMethods.parseAssetRules(filter_rules, set_data);
    };

    methods.parseAssetRules = function(filter_rules, set_data){
        var asset_rules = filter_rules.length && _.filter(filter_rules, function(obj){ return obj.name == 'config_items'; });

        if(asset_rules.length){
            $.each(asset_rules, function(){
                if(set_data)
                    this.operator = (this.operator == 'includes') ? 'is' : 'is_not';
                else
                    this.operator = (this.operator == 'is') ? 'includes' : 'does_not_include';
            });
        }

        changeWindowData.criteria_data = filter_rules;
        
        return filter_rules;
    };

    methods.getStartDate = function() {
        return new Date(moment($("#duration_start_date").val(), getDateFormat('datetime_placeholder')));
    };

    methods.validateFields = function($form) {
        var resp = true, invite = true;

        if($('#repeat_every_checkbox').is(':checked') &&
            ($("select.frequency").val() == CHANGE_WINDOW_CONSTANTS.WEEKLY) && $("[name='day-selector']:checked").length == 0) {
            $("#days-error-msg").show();
            resp = false;
        }
        else if(!$('#condition-criteria').conditionFilter('validate')){
            $('html, body').animate({
                scrollTop: $('.filter-error').eq(-1).closest('.filter-row').offset().top - 70
            }, 500);
            resp = false;
        }
        else {
            $("#days-error-msg").hide();
            resp = true;
        }

        if(changeWindowData.window_type == 'cab_meetings'){
            invite = $('#invite_subject').valid();
        }

        if($('#render-hbs .filter-error').length == 0 && $('#render-hbs .required.error').length){
            $('html, body').animate({
                scrollTop: $('#render-hbs .required.error').eq(0).offset().top - 90
            }, 500);
        }

        return $form.find('.required').valid() && invite && resp;
    };

    methods.deleteWindow = function() {
        var url = CHANGE_WINDOW_CONSTANTS.API_URL_LIST.SHOW.replace('{type}', changeWindowData.window_type).replace('{id}', changeWindowData.window_id);
        privateApiAjax({
            url: url+"?delete_type"+"="+$("[name='delete-type']:checked").val(),
            type: 'delete',
            dataType: "json",
            success: function(res){
                toastr.success(I18n.t('js_translations.change_windows.delete_msg.'+changeWindowData.window_type));
                setTimeout(function(){
                    window.location = "/itil/calendar?type=change";
                }, 2000);
            }
        });
    };

    methods.getChangesList = function(){
        var duration = $("#selected-duration").val();
        var type = 'get',
            url = CHANGE_WINDOW_CONSTANTS.API_URL_LIST.CHANGE_SEARCH + "?term="+$(".search-subject").val() + "&duration="+duration;
        jQuery.ajax({
            url: url,
            type: type,
            dataType: "json",
            success: function(res) {
                $(".change-list").html("");
                if(res.results.length > 0) {
                    $(".select-all").show();
                    $(".no-data").hide();
                } else {
                    $(".no-data").show();
                    $(".select-all").hide();
                }
                var itemList = [];
                $.each(res.results, function (i, value) {
                    var item = $('#change-search-card li').clone();
                    item.find("div input").val(value["id"]);
                    item.find("div a").html(value["subject"]).removeClass("match").attr("href", value["itil_module_path"]);
                    item.find("div span.disp-id").html("#"+value["itil_module_display_id"]).addClass("muted");
                    item.find("div p").html(value["itil_module_info"]);
                    itemList.push(item);
                });
                $(".change-list").append(itemList);
            }
        });
    };

    /**
     * @description: fetches asset subtypes for the service type
     */
    methods.getAssetSubtypes = function() {
        var serviceRefTypeId = CHANGE_WINDOW_CONSTANTS.SERVICE_REF_TYPE_ID;
        var url = CHANGE_WINDOW_CONSTANTS.API_URL_LIST.ASSET_SUBTYPES + "?ref_id="+serviceRefTypeId;
        return new Promise(function(resolve, reject) {
            privateApiAjax({
                url: url,
                type: 'GET',
                dataType: "json",
                success: function(res) {
                    resolve(res.asset_types);
                },
                error: function() {
                    reject();
                }
            });
        });
    }

    methods.getChangesForPlayMode = function() {
        privateApiAjax({
            url: CHANGE_WINDOW_CONSTANTS.API_URL_LIST.MEETING_CHANGE_LIST.replace('{id}', changeWindowData.window_id),
            type: 'get',
            dataType: "json",
            success: function(res){
                if(Object.keys(res || {}).length == 0) {
                    toastr.error(I18n.t('js_translations.change_windows.no_change_cab'));
                } else {
                    window.location = "/a/changes/" + res["itil_changes"][0].id + "?current_tab=details&meeting_id=" + changeWindowData.window_id;
                }
            }
        });
    };

    methods.getChangesForCab = function() {
        var url = CHANGE_WINDOW_CONSTANTS.API_URL_LIST.CAB_CHANGES_SEARCH,
            data_hash = [],
            change_ids = [],
            change_list = $('.change-list'),
            details = jQuery('#search-criteria').conditionFilter({
                                                'get_data': true,
                                                'get_column_name': true,
                                                'get_workspace_id': isMultiWs,
                                                'fieldsJSON': changeWindowData.change_fields
                                            });

        details.each(function (val, i) {
            var defaultField = (val.field_type == undefined || val.field_type.startsWith("default_")),
                isMultiSelectField = (val.field_type === 'custom_multi_select_dropdown' || val.field_type === 'custom_multi_lookup'),
                isLookup = val.field_type === 'custom_lookup';
            if(val.rule_type === "nested_rule") {
                val.nested_rules.each(function(nest, i) {
                    if(nest.value != ''){
                        var column_name = defaultField ? nest.column_name : "itil_change_cust_fields."+nest.column_name;
                        data_hash.push({"condition": column_name, "operator": val.operator, "value": nest.value, 'is_default': defaultField, 'column_name': nest.column_name});
                    }
                });
            }
            var is_global = ((val.workspace_id == changeWindowData.global_workspace_id) ? true : false);
            var column_name = (defaultField || isMultiSelectField || isLookup)  ? val.column_name : (is_global ? "itil_change_additional_data."+val.column_name : "itil_change_cust_fields."+val.column_name);
            data_hash.push({"condition": column_name, "operator": val.operator, "value": val.value, 'is_multiselect': isMultiSelectField, 'is_lookup': isLookup, 'is_default': defaultField, 'column_name': val.column_name , 'is_global': is_global});
        });

        $('.linked_change_list input[class="change-id"]').each(function(){
            change_ids.push($(this).val());
        });

        var data_json = {"data_hash": data_hash.fs_toJSON(), changes_except: change_ids};
        if(changeWindowData.single_worksapce_mode){
            data_json["workspace_id"] = changeWindowData.primary_ws_id;
        }else {
            data_json["workspace_id"] = $("#visibility-select-workspaces").val();
        }
        jQuery.ajax({
            url: url, type: 'get', dataType: "json", data: data_json,
            success: function(res) {
                change_list.html("");
                if(res.length > 0) {
                    $(".select-all").show();
                    $(".no-data").hide();
                    $('#associate_changes-submit').removeClass('disabled');
                } else {
                    $(".no-data").show();
                    $(".select-all").hide();
                    $('#associate_changes-submit').addClass('disabled');
                }

                change_list.append(changeWindowMethods.changeItems(res));

                change_list.pageless({
                    url: url,
                    currentPage: 1,
                    distance: 300,
                    container: "#associate_changes-content",
                    dataType: "json",
                    params: data_json,
                    complete: function(res){
                        if(res.length == 0){
                            $('#pageless-loader').remove();
                            change_list.off('.pageless');
                        }
                        else{
                            change_list.append(changeWindowMethods.changeItems(res));
                        }
                        changeWindowMethods.handleCheckboxState();
                    }
                });
            }
        });
    };

    methods.changeItems = function(res){
        var itemList = [];
        $.each(res, function (i, val) {
            var item = $('#change-search-card li').clone();
            item.find("div input").val(val.id);
            item.find("div a").attr('href', '/itil/changes/'+val.display_id).html(val.subject);
            item.find("div span.disp-id").html("#" + val.human_display_id);
            var createInfo = I18n.t("js_translations.change_windows.list_changes_created_at", {
                name: val.requester.name, date: val.created_at
            });
            item.find("div p").html(createInfo);
            itemList.push(item);
        });
        return itemList;
    };

    /**
     * @param {Array} impactedServices 
     * @description this method is used to create the template to render the impacted services
     */
    methods.updateAssociatedImpactedServices =  function(impactedServices, isNextPageExist) {
        var impacted_services_list = jQuery(".impacted-services-list-pane");
        impacted_services_list.off('.pageless');
        impacted_services_list.scrollTop(0);
        if(!(impactedServices && impactedServices.length)) {
            $("#impacted-services-empty-message").removeClass('hide');
        } else {
            $("#impacted-services-empty-message").addClass('hide');
        }
        var impactedServicesList = changeWindowMethods.createImpactedServiceCards(impactedServices);
        $("#impacted_services_list").empty();
        $("#impacted_services_list").append(impactedServicesList);

        if(isNextPageExist) {
            impacted_services_list.pageless({
                url: CHANGE_WINDOW_CONSTANTS.API_URL_LIST.IMPACTED_SERVICES_LIST.replace('{id}', changeWindowData.window_id),
                currentPage: 1,
                distance: 20,
                container: jQuery(".impacted-services-list-pane"),
                dataType: "json",
                beforeSend: function(jqXHR, settings){
                    settings.xhrFields = { withCredentials: true }
                  },
                complete: function (res) {
                    var services = res.impacted_services;
                    var meta = res.meta;
                    if(services && services.length) {
                        var impactedServicesList = changeWindowMethods.createImpactedServiceCards(services);
                        $("#impacted_services_list").append(impactedServicesList);
                    }
                    if(!(services && services.length && meta && meta.current_page < meta.total_pages)) {
                        impacted_services_list.off('.pageless');
                    }
                }
            });
        }
    }

    /**
     * 
     * @param {Array<Object>} impactedServices 
     * @returns {Array<DOM Element>}
     * @descrition This method is used to create list of impacted service cards
     */
    methods.createImpactedServiceCards = function(impactedServices) {
        var impactedServicesList = [];
        $.each(impactedServices, function(index, impactedService) {
            var status = impactedService.type_fields && impactedService.type_fields["health_" + changeWindowData.serviceTypeId] || 'Operational';
            var statusKey = status === 'Operational' ? 'operational' : 'needs_attention';
            var translatedStatus = I18n.t("js_translations.change_windows.impacted_services.impacted_service_status."+statusKey);

            var agentName = impactedService.agent_name ? impactedService.agent_name : '--';
            var groupName = impactedService.group_name ? impactedService.group_name:  '--';

            var impactedServiceCard = $('#clone-impacted-service-card li').clone();

            var link = CHANGE_WINDOW_CONSTANTS.API_URL_LIST.SERVICE_LINK.replace("{id}", impactedService["display_id"]);

            impactedServiceCard.find("div a").html(impactedService["name"]).attr("href", link);
            var serviceAgentGroupEl = impactedServiceCard.find("div #impacted-service-agent-group");
            serviceAgentGroupEl.find("#impacted-service-agent span").html(`${agentName},`);
            serviceAgentGroupEl.find("#impacted-service-group span").html(groupName);
            impactedServiceCard.find("#impacted-service-status").html(translatedStatus).addClass(statusKey);
            impactedServicesList.push(impactedServiceCard);
        });
        return impactedServicesList;
    }

    methods.updateAssociatedChanges = function(changes) {
        var itemList = [];
        $.each(changes, function (i, value) {
            var item = $('#clone-change-card li').clone();
            item.find("div input").val(value["id"]);
            var link = CHANGE_WINDOW_CONSTANTS.API_URL_LIST.CHANGE_LINK.replace("{id}", value["display_id"]);
            item.find("div a").html(value["subject"]).attr("href", link);
            item.find("div span.disp-id").html("#"+value["human_display_id"]).addClass("muted");
            item.find("div p").html(I18n.t("js_translations.change_windows.list_changes_created_at",
                {name: value["requester"]["name"], date: value["created_at"]}));
            item.find("span.remove-change").siblings("input.mapped-change").val(value["id"]);
            itemList.push(item);
        });
        $(".linked_change_list").append(itemList);
        
        if($('#freeze-window input').is(':checked')){
            $(".linked_change_list .remove-change").addClass('disabled');
        }
    };

    // Check overlapping blackout window
    methods.checkOverlappingWindows = function(){
        var start_date = $("#duration_start_date").val(),
            end_date = $("#duration_end_date").val(), 
            start_time = $("#duration_start_time").val(),
            end_time = $("#duration_end_time").val();

        if(changeWindowData.single_worksapce_mode){
            var workspace_id = changeWindowData.primary_ws_id;
        }else{
            var workspace_id = $("#visibility-select-workspaces").val();
        }

        if(start_date && start_time && end_date && end_time){
            privateApiAjax({
                url: CHANGE_WINDOW_CONSTANTS.API_URL_LIST.OVERLAP,
                type: 'post',
                contentType: "application/json",
                data: ItilUtil.jsonStringifyWrapper({
                    "type": (changeWindowData.window_type == "maintenance_windows") ? "blackout_events" : "maintenance_events",
                    "start_date": start_date,
                    "start_time": start_time,
                    "end_date"  : end_date,
                    "end_time"  : end_time,
                    "criteria": changeWindowMethods.processFilterData(false, false),
                    "workspace_id": workspace_id
                }),
                success: function(res){
                    if(res.match_found){
                        $('#trigger_duplicate_window').trigger('click');
                    }
                    else{
                        $('.change-window-form').submit();
                    }
                }
            });
        }
    };

    methods.assignChangeToAgenda = function() {
        $(".modal .close").click();
        $(".no-changes-added").addClass("hide");
        var itemList = [], list = $(".linked_change_list");

        $(".change-card-checkbox:checked").each(function () {
            var item = $('#clone-change-card li').clone(),
                saved_item = list.find('.change-id[value="'+this.value+'"]').closest('li');
            item.find("div input.change-id").val(parseInt(this.value));
            item.find("div.change-details").html($(this).parent().siblings("div.change-info-card").html());
            
            if(saved_item.length){ // Remove duplicates
                item.find('.cab-comments').val(saved_item.find('.cab-comments').val());
                saved_item.remove();
            }
            itemList.push(item);
        });
        list.append(itemList);
        $("#run-meeting").addClass("disabled");
        toastr.success(I18n.t('js_translations.change_windows.changes_associated_msg'));

        if(list.find('li').length <= 1)
            $('#reorder-changes').addClass('hide');
        else
            $('#reorder-changes').removeClass('hide');
    };

    methods.assignChangeToWindow = function() {
        var window_id = changeWindowData.window_id;
        var changeIds = [];
        $(".change-card-checkbox:checked").each(function () {
            changeIds.push(parseInt(this.value));
        });
        var url = CHANGE_WINDOW_CONSTANTS.API_URL_LIST.MAP_CHANGES,
            data_json = ItilUtil.jsonStringifyWrapper({window_id: window_id, change_list: changeIds});
        privateApiAjax({
            url: url,
            type: 'post',
            dataType: "json",
            data: data_json,
            success: function(res) {
                var success = []
                var failure = []
                if(changeWindowData.window_type == CHANGE_WINDOW_CONSTANTS.WINDOW_TYPES.MAINTENANCE_WINDOWS) {
                    changeWindowMethods.renderImpactedServices(changeWindowData);
                }
                $.each(res.changes,  function (index, value) {
                    if (value.status === 200) {
                        success.push(value.data);
                    }else {
                        failure.push(value);
                    }
                });
                $.each(failure, function (index, value) {
                    toastr.error(value.data.human_display_id + ":"+value.errors[0].message, "", {timeOut : 6000 });
                });
                changeWindowMethods.updateAssociatedChanges(success);
                if(success.length > 0) {
                    toastr.success(success.length + " " + I18n.t("js_translations.change_windows.assign_success"), "", {timeOut : 6000 });
                }
                if(failure.length === 0){
                    jQuery(".modal .close").click();
                    $(".change-list").empty();
                    $(".select-all").hide();
                }
            },
            error: function (error) {
                toastr.error(I18n.t("js_translations.change_windows.assign_failure"));
            }
        });
    };

    methods.getCabAgenda = function() {
        var agenda = [];
        jQuery(".linked_change_list .change-card").each(function(index){
            var data = new Object();
            var agendaId = $(this).find("input.agenda-id").val();
            var changeId = $(this).find("input.change-id").val();
            var comments = $(this).find(".cab-comments").val();
            data["id"] = (agendaId === "") ? null : parseInt(agendaId);
            data["change_id"] = parseInt(changeId);
            data["comments"] = comments;
            data["position"] = index + 1;
            agenda.push(data);
        });
        return agenda;
    };

    methods.formatAttendees = function(state){
        if(state.sep){
            return '<span class="muted">'+ state.text + '</span>';
        }
        if(!state.id) {
            return '<span class="cursor-default">'+ state.text + '</span>';
        }
        else {
            return state.name + (state.email ? ' &lt;' + state.email + '&gt;' : '');
        }
    };

    methods.handleCheckboxState = function(){
        var list = jQuery('#associate_changes .change-search-results'),
            cb_select_all = list.find('input.select-all'),
            cb_items = list.find('.change-list input:checkbox'),
            cb_items_count = cb_items.length,
            cb_checked_count = cb_items.filter(':checked').length;

        if(cb_items_count != cb_checked_count)
            cb_select_all.prop({ 'indeterminate': (cb_checked_count != 0), 'checked': (cb_checked_count != 0) });
        else
            cb_select_all.prop('indeterminate', false);
    };
    methods.updateChangePanel = function($this) {
        if(jQuery(".linked_change_list .change-card").length > 0) {
            ItilUtil.createConfirmModal({
                classes: 'itil_new_dialog cab-removal-modal modal-medium',
                content: "<p>"+I18n.t("js_translations.change_windows.remove_change_msg")+"</p>",
                submit_label: I18n.t("js_translations.proceed"),
                confirmCallback: function() {
                    jQuery(".linked_change_list").html("");
                    jQuery(".no-changes-added").removeClass('hide');
                    jQuery('#reorder-changes').addClass('hide');
                    jQuery(".change_message").html(I18n.t("js_translations.change_windows.new_cab_repeat_msg"));
                },
                cancelCallback: function() {
                    $this.prop('checked', false).trigger('change');
                }
            });
        } else {
            jQuery(".change_message").html(I18n.t("js_translations.change_windows.new_cab_repeat_msg"));
        }
    };

    methods.getDescriptionCharCount = function(descEle, counterEle) {
        descEle.val().length == 0 ? counterEle.text('1000') : counterEle.text(1000 - descEle.val().length);
    };

    return methods;
})(jQuery);


jQuery(document).ready(function($){
    $(document).off('.maintenance_calender');

    // Set duration end date as start date
    $(document).on('change.maintenance_calender', '#duration_start_date', function(){
        $('#duration_end_date').val($(this).val());
    });

    $(document).on("click.maintenance_calender", ".remove-change", function() {
        if(changeWindowData.window_type === CHANGE_WINDOW_CONSTANTS.WINDOW_TYPES.CAB_MEETINGS) {
            if($(this).closest('ul').find('li').length <= 2)
                $('#reorder-changes').addClass('hide');
            else
                $('#reorder-changes').removeClass('hide');

            $(this).closest(".change-card").remove();
            if ($(".linked_change_list .change-card").length === 0) {
                $('.no-changes-added').removeClass('hide');
            }
        } else {
            var element = $(this).siblings("input.mapped-change");
            var url = CHANGE_WINDOW_CONSTANTS.API_URL_LIST.MAP_CHANGES,
                data_json = ItilUtil.jsonStringifyWrapper({window_id: null, change_list: element.val()});
            privateApiAjax({
                url: url,
                type: 'post',
                dataType: "json",
                data: data_json,
                success: function (res) {
                    if(changeWindowData.window_type == CHANGE_WINDOW_CONSTANTS.WINDOW_TYPES.MAINTENANCE_WINDOWS) {
                        changeWindowMethods.renderImpactedServices(changeWindowData);
                    }
                    // Taking only first element, since we can de-associate only one element in a request.
                    var response = res.changes[0]
                    if (response.status !== 200) {
                        toastr.error(response.data.human_display_id + ":"+response.errors[0].message, "", {timeOut : 6000 })
                    } else {
                        element.closest(".change-card").hide("slide", {direction: "left"}, 500);
                        toastr.success(I18n.t("js_translations.change_windows.remove_success"));
                    }
                },
                error: function (error) {
                    toastr.success(I18n.t("js_translations.change_windows.remove_failure"));
                }
            });
        }
    });

    $(document).on("click.maintenance_calender", 'input[name="end-meeting"]', function() {
        var element = $('#repeat_every_div .end-select');

        element.find('label.error').remove();

        if ($(this).val() === "on_date") {
            element.find('.datepair').removeAttr("disabled").addClass('required');
            element.find('.count').prop("disabled", true).removeClass('required error');
            var startDate = moment($("#duration_start_date").val(), getDateFormat('datetime_placeholder'));
            $('#repeat_ends_on_date').removeClass("hasDatepicker").datepicker({
                'dateFormat': getDateFormat("form_datepicker"),
                minDate: new Date(startDate.add(1, 'days')),
                maxDate: new Date(startDate.add(6, 'months'))
            });
        } else {
            element.find('.count').removeAttr("disabled").addClass('required');
            element.find(".datepair").prop("disabled", true).removeClass('required error');
        }
    });

    $(document).on("change.maintenance_calender", 'select.frequency', function() {
        ($(this).val() == "weekly") ? $(".day-select").show() : $(".day-select").hide();
    });

    $(document).on('change.maintenance_calender', '#repeat_every_checkbox', function(){
        var $this = $(this);
        if(!changeWindowMethods.hasDateTime()) {
            $this.prop("checked", false);
            return false;
        }
        var state = $this.prop("checked");
        if(state) {
            $('#repeat_every_div').show().find('#interval').addClass('required');
            $("select.frequency").val(CHANGE_WINDOW_CONSTANTS.WEEKLY).trigger('change');
            var day = changeWindowMethods.getStartDate().getDay();
            $(".day-select").find("[name='day-selector']").prop("checked", false);
            $(".day-select").find("[name='day-selector'][value="+day+"]").prop("checked", true);
            $('input[name="end-meeting"]').eq(0).trigger('click');
        } else {
            $('#repeat_every_div').hide().find('#interval').removeClass('required');
            $(".day-select").find("[name='day-selector']").prop("checked", false);
        }

        if(changeWindowData.window_type == 'cab_meetings'){
            $(".repeat-add-change-message").toggle(state);
            if(changeWindowData.new_page){
                if(state) {
                    changeWindowMethods.updateChangePanel($this);
                } else {
                    $(".change_message").html(I18n.t("js_translations.change_windows.no_change_cab"));
                }
                $("#associate-changes").toggleClass("disabled", state);
            }
        }
    });
    $(document).on('click.maintenance_calender', '#invite-alert-warning-submit', function(){
        changeWindowData.sendEmail = true;
        $('#invite-alert-warning').modal('hide');
        $('#create-window-btn').click();
    });

    $(document).on('click.maintenance_calender', '#invite-alert-warning-cancel', function(){
        changeWindowData.sendEmail = false;
        $('#create-window-btn').click();
    });
    $(document).on('click.maintenance_calender', '#create-window-btn', function(data){
        var $form = $('.change-window-form');
        var isValid = changeWindowMethods.validateFields($form);
        changeWindowData.isGoogleCalendar = $("#calendar_integration").is(":checked");
        var isCalIntegration = changeWindowData.google_calendar ? !(changeWindowData.google_calendar && changeWindowData.isGoogleCalendar) : !changeWindowData.office_calendar
        if(isValid && changeWindowData.sendEmail === undefined && isCalIntegration &&
            changeWindowData.window_type === CHANGE_WINDOW_CONSTANTS.WINDOW_TYPES.CAB_MEETINGS && $('#attendees').select2('val').length > 0) {
            $('#trigger-email-alert').click();
            return false;
        }
        if(changeWindowData.single_worksapce_mode){
            var workspace_id = changeWindowData.primary_ws_id;
        }else {
            var workspace_id = $("#visibility-select-workspaces").val();
        }
        if(isValid && changeWindowData.window_id !== undefined) {
            var name = $('#window_name').val(), desc = $('#window_desc').val(),
                start_date = $("#duration_start_date").val(), end_date = $("#duration_end_date").val(),
                start_time = $("#duration_start_time").val(), end_time = $("#duration_end_time").val();

            var conditions_arr = $('#condition-criteria').conditionFilter({
                                    'get_data': true,
                                    'fieldsJSON': changeWindowData.change_fields
                                });
            if(changeWindowData.startDate != start_date || changeWindowData.endDate != end_date) {
                $('#current-event-message').click();
                changeWindowData.updateType = "curr_event";
                isValid = false;
            }
            else if(!_.isEqual(conditions_arr, changeWindowData.criteria_data) && $('#repeat_every_checkbox').is(':checked')) {
                $('#trigger-conditions-warning').click();
                isValid = false;
            }
            else if(!_.isEqual(changeWindowMethods.getRepeatInfo(), changeWindowData.repeatInfo)) {
                $('#trigger-event-warning').click();
                changeWindowData.updateType = "all_events";
                isValid = false;
            }
            else if((changeWindowData.startTime != start_time || changeWindowData.endTime != end_time || changeWindowData.name != name || changeWindowData.description != desc) && $('#repeat_every_checkbox').is(':checked')) {
                $('#trigger-confirm-update').click();
                changeWindowData.updateType = $("[name='delete-type']:checked").val();
                isValid = false;
            }
        }

        if(isValid) {
            changeWindowData.workspace_id = workspace_id;
            if(changeWindowData.window_type !== CHANGE_WINDOW_CONSTANTS.WINDOW_TYPES.CAB_MEETINGS) {
                changeWindowMethods.checkOverlappingWindows();
            } else {
                $('.change-window-form').submit();
            }
        }
    });

    $(document).on('click.maintenance_calender', "#confirm-update-submit", function() {
        changeWindowData.updateType = $("[name='update-type']:checked").val();
        $('.change-window-form').submit();
    });

    $(document).on('click.maintenance_calender', "#event-warning-submit, #current-event-submit, #conditions-warning-submit", function() {
        $('.change-window-form').submit();
    });

    $(document).on("click.maintenance_calender", "#delete-window", function() {
        if($("#repeat_every_checkbox").prop("checked") == false) {
            // TODO [CLEANUP_CLASSIC_UI]: Remove width from the modal config below
            ItilUtil.createConfirmModal({
                width: "500px",
                title: I18n.t("js_translations.change_windows.delete_window." + changeWindowData.window_type),
                classes: "auto-height modal-medium",
                content: "<p>"+ I18n.t("js_translations.change_windows.delete_event_warning_"+ changeWindowData.window_type) + "</p>",
                submit_label: I18n.t("js_translations.delete"),
                confirmCallback: function(){
                    changeWindowMethods.deleteWindow();
                }
            });
        } else {
            $('#trigger-confirm-delete').click();
        }
    });

    $(document).on("click.maintenance_calender", "#run-meeting", function() {
        changeWindowMethods.getChangesForPlayMode();
    });

    $(document).on("click.maintenance_calender", "#confirm-repeat-submit", function() {
        changeWindowMethods.deleteWindow();
    });

    $(document).on("click.maintenance_calender", ".edit-window", function(event) {
        event.preventDefault();
        window.location = changeWindowData.window_id+"/edit";
    });

    $(document).on('submit.maintenance_calender', '.change-window-form', function(event){
        event.preventDefault();

        var name = $('#window_name').val(),
            desc = $('#window_desc').val(),
            start_date = $("#duration_start_date").val(),
            end_date = $("#duration_end_date").val(),
            start_time = $("#duration_start_time").val(),
            end_time = $("#duration_end_time").val();

        var data = {
            "change_window": {
                "name": name,
                "description": desc,
                "start_date" : start_date,
                "start_time" : start_time,
                "end_date"   : end_date,
                "end_time"   : end_time,
                "change_event": {
                    "additional_info": { "repeat_info": changeWindowMethods.getRepeatInfo() },
                    "criteria": changeWindowMethods.processFilterData(false, false)
                },
                "update_type" : changeWindowData.updateType,
                "workspace_id" : changeWindowData.workspace_id
            }
        };

        if(changeWindowData.window_type === CHANGE_WINDOW_CONSTANTS.WINDOW_TYPES.CAB_MEETINGS) {
            var user_list = [], cab_list = [],
                attendees = $('#attendees').select2('data');

            for(var i = 0; i < attendees.length; i++){
                if(attendees[i].email)
                    user_list.push(attendees[i].id);
                else
                    cab_list.push(attendees[i].id);
            }
            data["change_window"]["user_list"] = {cab: cab_list, user: user_list};
            data["change_window"]["change_event"]["reminder_info"] = changeWindowMethods.getReminderInfo();
            data["change_window"]["cab_agenda"] = changeWindowMethods.getCabAgenda();
            data["change_window"]["send_email"] = changeWindowData.sendEmail;
            data["change_window"]["change_event"]["additional_info"]["add_to_gcal"] = changeWindowData.isGoogleCalendar;
        }

        if (changeWindowData.isAlertSuppressionEnabled
                && changeWindowData.window_type === CHANGE_WINDOW_CONSTANTS.WINDOW_TYPES.MAINTENANCE_WINDOWS) {
            data["change_window"]["alert_suppression"] = $('#suppress-alert input').is(':checked');
        }

        changeWindowMethods.createAndUpdateWindow(ItilUtil.jsonStringifyWrapper(data));
    });

    $(document).on("click.maintenance_calender", ".duration-select", function() {
        $(".fd-menu").hide();
        $(".duration-value").html($(this).html());
        $("#selected-duration").val($(this).attr("data-tab-name"))
    });

    $(document).on("change.maintenance_calender", "input.select-all", function() {
        $(".change-list .change-card-checkbox").prop("checked", this.checked);
    });

    $(document).on("change.maintenance_calender", "#visibility-select-workspaces", function() {
        changeWindowData.workspace_id = $(this).val();
        $('.linked_change_list').html(''); 
        changeWindowMethods.getChangeFields([], changeWindowData.meta_data);
        changeWindowMethods.updateSuppressAlertToggleVisibility();
    });

    $(document).on("change.cab_meetings", "#visibility-select-workspaces", function() {
        changeWindowData.workspace_id = $(this).val();
        $('.linked_change_list').html('');
        changeWindowMethods.getChangeFields([], changeWindowData.meta_data);
    });

    $(document).on('change.maintenance_calender', '#associate_changes input:checkbox', function(){
        changeWindowMethods.handleCheckboxState();
    });

    $(document).on("click.maintenance_calender", "#associate_changes-submit", function () {
        if(jQuery(".change-card-checkbox:checked").length < 1) {
            toastr.error(I18n.t("js_translations.change_windows.empty_message"));
            return false;
        }
        if(changeWindowData.window_type == CHANGE_WINDOW_CONSTANTS.WINDOW_TYPES.CAB_MEETINGS) {
            changeWindowMethods.assignChangeToAgenda();
        } else {
            changeWindowMethods.assignChangeToWindow();
        }
    });

    $(document).on("keyup.maintenance_calender", ".search-subject", function(event){
        if (event.keyCode == 13)
            changeWindowMethods.getChangesList();
    });


    $(document).on("click.maintenance_calender", ".filter-data", function() {
        if (changeWindowData.window_type == CHANGE_WINDOW_CONSTANTS.WINDOW_TYPES.CAB_MEETINGS) {
            if($('#search-criteria .filter-list').children().length == 0){
                $(".change-list").html("");
                $(".no-data").show();
                $(".select-all").hide();
                $('#associate_changes-submit').addClass('disabled');
            }
            else if($('#search-criteria').conditionFilter('validate')){
                changeWindowMethods.getChangesForCab();
            }
        } else {
            changeWindowMethods.getChangesList();
        }
    });

    $(document).on("click.maintenance_calender", ".section-container .section-head", function() {
        $(this).parent('.section-container').toggleClass('active');
    });

    $(document).on("click.maintenance_calender", "#freeze-window", function(event) {
        event.stopPropagation();
        var elm = $(this),
            locked = elm.find('input').is(":checked"),
            data = {
                "change_window": {
                    "locked": locked
                }
            };

        $('.linked_change_list .remove-change, #associate-change, #associate-change i').toggleClass('disabled',locked);
        
        privateApiAjax({
            url: CHANGE_WINDOW_CONSTANTS.API_URL_LIST.SHOW.replace('{type}', changeWindowData.window_type).replace('{id}', changeWindowData.window_id),
            type: 'put',
            dataType: "json",
            data: ItilUtil.jsonStringifyWrapper(data),
            success: function(res){
                elm.find('p').toggle(locked);
                toastr.success(I18n.t("js_translations.change_windows.freeze_success"));
            }, error: function (res) {
                toastr.error(I18n.t("js_translations.change_windows.freeze_failure"));
            }
        });
    });

    // Scroll to container
    $(document).on('click.maintenance_calender', '.tab-list-component a', function(event){
        event.preventDefault();
        var elm = $(this),
            offset_top = $(elm.attr('href')).offset().top;

        setTimeout(function(){
            elm.parent('li').addClass('active').siblings().removeClass('active');
        }, 500);

        $('html, body').animate({ scrollTop: offset_top - 50 }, 500);
    });

    // Trigger associate changes modal
    $(document).on('click.maintenance_calender', '.no-changes-added a', function(event){
        event.preventDefault();
        $('#associate-changes').trigger('click');
    });

    $(document).off('click.overlap').on("click.overlap", '#confirm-submit-submit', function(e){
        $('.change-window-form').submit();
    });

    $(document).on('click.maintenance_calender', '.toggle-details a', function(event){
        event.preventDefault();
        $('.change-window-form div[data-toggle-details]').toggleClass('hide');
        $(this).hide().siblings('a').show();
    });
});
