var changeCalendarData = {};
var date_format = 'YYYY-MM-DD HH:mm:ss';
var utc_date_format = 'YYYY-MM-DDTHH:mm:00[Z]';
var workspaceText = I18n.t('js_translations.calendar.oncall.workspace');
!(function($) {
    this.fullCal = function(options) {
        var globals = {
            baseURL: '/itil/calendar',
            changeWindowURL: API_V2_PATH + '/change_windows/calendar_data',
            onCallShiftEvents: API_V2_PATH + '/oncall/shift-events',
            changeExportIcsUrl: '/itil_export/export_ics',
            is_FR_linked: false,
            currGroup: '',
            currViewType: 'itil_tasks',
            currMode: 'user',
            calendarObj: {
                'start_date': '',
                'end_date': '',
                'agent_id': '',
                'module': 'all',
                'workspace_id': ''
            },
            moduleMapping: {
                'tickets': 'icon-ticket',
                'problems': 'icon-bug',
                'changes': 'icon-shield',
                'releases': 'icon-bolt',
                'delegates': 'itil_delegates',
                'projects': 'ficon-project_mgmt',
                'fr-item': 'ficon-freshrelease-rocket'
            },
            taskURLPre: '/itil/it_tasks/',
            taskURLPost: '/edit_my_task',
            isInit: false,
            dayPopoverFormat: {
                'oncall_shift_events': 'ddd, D MMM YYYY'
            },
            href_attr: {
                'itil_changes': '/itil/changes/',
                'change_window': {
                    'maintenance_window': '/itil/maintenance_windows/',
                    'blackout_window': '/itil/blackout_windows/',
                    'cab_meeting': '/itil/cab_meetings/'
                }
            },
            priority_map: {
                "1": 'Low',
                "2": 'Medium',
                "3": 'High',
                "4": 'Urgent'
            },
            priority_choices: {
                "1": changeCalendarData.getPriorityChoices[0][0],
                "2": changeCalendarData.getPriorityChoices[1][0],
                "3": changeCalendarData.getPriorityChoices[2][0],
                "4": changeCalendarData.getPriorityChoices[3][0]
            },
            defProfPic: PROFILE_BLANK_THUMB_PATH,
            calDom: '#global-calendar',
            calendarDateFormats: {
                "non_us": {
                    'day-titleFormat': 'MMM YYYY',
                    'day-columnFormat': 'ddd D',
                    'week-titleFormat': 'D MMM YYYY',
                    'week-columnFormat': 'ddd DD'
                },
                "us": {
                    'day-titleFormat': 'MMM YYYY',
                    'day-columnFormat': 'ddd D',
                    'week-titleFormat': 'MMM D YYYY',
                    'week-columnFormat': 'ddd DD'
                },
                "japan": {
                    'day-titleFormat': 'YYYY MMM',
                    'day-columnFormat': 'ddd D',
                    'week-titleFormat': 'YYYY MMM D',
                    'week-columnFormat': 'ddd DD'
                }
            },
            oncall_date_format: 'YYYY-MM-DDTHH:mm:ssZ',
            all_day_cont: "#all_day_cont",
            fetch_event_call: null,
            loading_div: "<div id='load_cont'><div class='sloading loading-circle-large'></div></div>",
            // mapping for user allowed projects to quick close tasks
            quickCloseProjects: {}
        };

        this.options = $.extend({}, globals, options);
        this.templates = HBSUtils.getSuffixedTemplates('calendar/change_calendar');
    }
    fullCal.prototype = {
        init: function() {
            this.initCalendar();
            this.attachEventHandlers();
            this.setTimeline();
            /* Removed window scroll for sticky changes
            setTimeout(function() {
                window.sticky = new SetupSticky();
            }, 1000); */
            $(".fc-toolbar").append('<b class="pull-left p12"></b>');
            $(".fc-toolbar > .fc-right > h2").hide();
            this.syncFcToolbarTitle();

            $('.fc-toolbar .fc-prev-button').before($('#fc-export-btn'));
            $('.fc-toolbar .fc-button-group').after($('#fc-filter-btn'));
            $('#global-calendar .fc-view-container').append($('#calendar-filter'));

            this.check_scroll_top();
            // $(this.options.all_day_cont).hide();
        },
        constructCalObject: function() {
            var dateObj = $(this.options.calDom).fullCalendar('getView'),
                startTime = new Date(dateObj.start),
                endTime = new Date(dateObj.end);
            this.options.isInit = true;
            this.options.calendarObj.start_date = startTime.getUTCFullYear() + "-" + (startTime.getUTCMonth() + 1) + "-" + startTime.getUTCDate() + " " + "00:00:00";
            this.options.calendarObj.end_date = endTime.getUTCFullYear() + "-" + (endTime.getUTCMonth() + 1) + "-" + endTime.getUTCDate() + " " + "00:00:00";
            this.options.calendarObj.module = this.options.currViewType;
            
            if (this.options.currMode == 'group') {
                this.options.calendarObj.group_id = this.options.currGroup;
                delete this.options.calendarObj.agent_id;
            } else {
                delete this.options.calendarObj.group_id;
                this.options.calendarObj.agent_id = this.options.currAgent;
            }

            if(this.options.calendarObj.module === 'itil_changes') {
                this.options.calendarObj.data_hash = this.getFilterData().fs_toJSON();
                delete this.options.calendarObj.agent_id;
                delete this.options.calendarObj.group_id;
            } else {
                delete this.options.calendarObj.data_hash;
            }

            if (this.options.fetch_event_call)
                this.options.fetch_event_call.abort();
            $(this.options.calDom).fullCalendar('refetchEvents');
            this.setTimeline();
            // window.sticky = new SetupSticky(); // Removed window scroll for sticky changes
            this.syncFcToolbarTitle();
        },
        /**
         * Keeps the visible toolbar title (beside fc-right) in sync with FullCalendar's range title.
         * On-call view also appends the browser timezone and UTC offset.
         */
        syncFcToolbarTitle: function() {
            var titleText = $(".fc-toolbar > .fc-right > h2").text();
            var $toolbarTitleEl = $(".fc-toolbar > b");
            if (this.options.currViewType === 'oncall_shift_events') {
                var parts = getBrowserTimezoneParts();
                var tzLabel = parts.tzName || 'Local';
                $toolbarTitleEl.empty();
                // dir="ltr" + flex row keeps date before timezone under RTL page direction (bidi)
                var $row = $('<span></span>').attr('dir', 'ltr');
                $row.append($('<span></span>').text(titleText));
                var $wrap = $('<span class="fc-browser-tz"></span>');
                $wrap.append($('<span class="fc-browser-tz-name"></span>').text(tzLabel));
                $wrap.append(
                    $('<span class="badge badge-info"></span>').text('GMT' + parts.utcOffset)
                );
                $row.append($wrap);
                $toolbarTitleEl.append($row);
            } else {
                $toolbarTitleEl.text(titleText);
            }
        },
        setTimeline: function() {
            var parentDiv = $(".fc-slats:visible").parent(),
                timeline = parentDiv.children(".timeline");
            if (timeline.length == 0) {
                timeline = $("<hr>").addClass("timeline");
                parentDiv.prepend(timeline);
            }
            var curTime = new Date(),
                curCalView = $(this.options.calDom).fullCalendar('getView');
            var hrTime = curTime,
                calStartTime = new Date(curCalView.intervalStart),
                calEndTime = new Date(curCalView.intervalEnd);
            if (calStartTime < hrTime && calEndTime > hrTime) {
                timeline.show();
            } else {
                timeline.hide();
                return;
            }
            var curSeconds = (hrTime.getHours() * 60 * 60) + (hrTime.getMinutes() * 60) + hrTime.getSeconds();
            var percentOfDay = curSeconds / 86400,
                topLoc = Math.floor(parentDiv.height() * percentOfDay) - 12;
            timeline.css("top", topLoc + "px");
            if (curCalView.name == "agendaWeek") {
                var dayCol = $("td.fc-today:visible");
                if (dayCol.length > 0) {
                    var left = dayCol.position().left + 1,
                        width = dayCol.width() - 2;
                    timeline.css({
                        left: left + "px",
                        width: width + 5 + "px"
                    });
                }
            }
            this.resizeCalendar();
        },
        injectEventType: function(event_data, injectVal) {
            var e_s,
                e_e,
                diff_time,
                curr_view = $(this.options.calDom).fullCalendar('getView'),
                new_event_1,
                new_event_2,
                self = this;
            if(injectVal == "oncall_shift_events" && event_data){
                var groupEvent = {}
                var groups = {};
                for(var event of event_data) {
                    var eventGrpKey =  'u-'+event.user.id  
                                + '_sc-' + event.schedule.id
                                + '_sh-' + event.shift.id
                                + '_' + event.roster_type 	
                                + '_' + event.overridden;
                    eventGrpKey = eventGrpKey + '_' + !!event.delegated_to;
                    if(self.options.currMode === 'user' && event.delegated_to) {
                        eventGrpKey = eventGrpKey + '_' + event.delegated_to.id;
                    } else if(self.options.currMode === 'group' && event.overridden) {
                        eventGrpKey = eventGrpKey + '_' + event.id;
                    }
                    var startTime = convertToLocalTime(event.event_start_date_time);
                    var endTime = convertToLocalTime(event.event_end_date_time);
                    (groups[eventGrpKey] = groups[eventGrpKey] || []).push([startTime, endTime]);
                    groupEvent[eventGrpKey] = event;
                }
                var eventsFinal = [];
                var shiftsPerDay = {};
                for(var eventGrpKey in groups){
                    var mergedGroupedEvents = mergeRanges(groups[eventGrpKey]);
                    for(var event of mergedGroupedEvents){
                        var originalEvent = groupEvent[eventGrpKey];
                        originalEvent.start = moment(event[0]).format(this.options.oncall_date_format);
                        originalEvent.end = moment(event[1]).format(this.options.oncall_date_format);
                        var startTime = moment(event[0]);
                        var endTime = moment(event[1]);
                        var daySplitEvents = splitDayFromRange(startTime, endTime);
                        for(var range of daySplitEvents){
                            var newEvent = Object.assign({}, originalEvent, 
                                            {start: moment(range[0]).format(this.options.oncall_date_format),
                                                end: moment(range[1]).format(this.options.oncall_date_format)});
                            var _startDate = moment(range[0]).format('DD-MM-YYYY');

                            var _shiftId = originalEvent.shift.id;
                            var _shifts = shiftsPerDay[_startDate];
                            if(injectVal === "oncall_shift_events" 
                                && curr_view.name === 'month' // only if month view
                                && (!_shifts || (_shifts.length !== 0 && !_shifts.includes(_shiftId)))
                            ){
                                if(_shifts == null){
                                    shiftsPerDay[_startDate] = [_shiftId]
                                } else{
                                    shiftsPerDay[_startDate].push(_shiftId)
                                }
                                var titleEvent = $.extend({}, originalEvent, 
                                    {
                                        start: moment(range[0]).startOf('day').format(this.options.oncall_date_format),
                                        end: moment(range[1]).startOf('day').format(this.options.oncall_date_format),
                                        isTitle: true,
                                        overridden: false
                                    });

                                eventsFinal.push(titleEvent)
                            }
                            
                            eventsFinal.push(newEvent)
                        }
                    }
                }
                event_data = eventsFinal;
            }
            $(event_data).each(function(index, entry) {
                if (entry.hover_required == undefined)
                    entry.hover_required = true
                entry.typeName = injectVal;
                if (entry.module_name == 'delegates')
                    entry.typeName += ' ' + entry.module_name;
                if (self.options.currViewType == "itil_changes"){
                    entry.original_event_title=entry.title;
                    entry.title += " - " + entry.subject;
                    if (entry.group_name)
                        entry.title = entry.group_name.toUpperCase()+ " : " +entry.title;
                }
                if (injectVal == "change_window"){
                    entry.original_event_title=entry.title;
                    entry.title = entry.subject;
                }
                if (self.options.currViewType == "itil_tasks"){
                    if (entry.group_name)
                        entry.title = entry.group_name.toUpperCase()+ " : " +entry.title;
                }
                if (injectVal == "oncall_shift_events"){
                    var colorIndex = getShiftTileColor(entry.user.name);
                    entry.className = 'shift-' + colorIndex;
                    if(self.options.currMode === 'group') {
                        entry.className = entry.className + (entry.overridden ? ' override' : '');
                    }
                    var timeFormat = window.current_user_time_format.fs_time_format === "12h" ? 'hh:mm A' : 'HH:mm';
                    
                    if(curr_view.name === "month"){
                        if(entry.isTitle) {
                            if(moment(entry.start).isBefore(moment().startOf('day'))){
                                entry.className += ' oncall-event-old_event_title';
                            }
                            entry.className += ' oncall-events-title';
                            entry.title = '<div class="oncall-event" data-event-id="'+entry.id+'" data-override="'+entry.overridden+'">'
                                            + '<div data-user-id="'+entry.user.id+'" data-schedule-id="'+entry.schedule.id+'" data-shift-id="'+entry.shift.id+'">'
                                            + I18n.t('js_translations.calendar.oncall.shift')
                                            + ': ' + escapeHtml(entry.shift.name)
                                            +'</div>'
                                            + '</div>';
                        }else {
                                if(moment(entry.start).isBefore(moment().startOf('day'))){
                                    entry.className += ' oncall-event-old_event';
                                }
                                entry.className += ' oncall-event-no_border';
                                entry.title = '<div class="oncall-event" data-event-id="'+entry.id+'" data-color-index="'+colorIndex+'" data-override="'+entry.overridden+'">'
                                        + '<div data-user-id="'+entry.user.id+'" data-schedule-id="'+entry.schedule.id+'" data-shift-id="'+entry.shift.id+'">'
                                            + moment(entry.start).format(timeFormat)+' - '+ moment(entry.end).format(timeFormat)
                                            + ' (<span class="roster-type">'+entry.roster_type.toLowerCase()+'</span>) '+entry.user.name
                                        +'</div>'
                                    + '</div>';

                                addShiftEventDelegationPill(self.options.currMode, entry, curr_view.name);
                        }
                    } else {
                        let workspaceName = getWorkspaceDetails(entry.schedule, workspaceText, injectVal, multi_workspace_mode, true);
                        let workspaceLabel = workspaceName ? ' ('+ workspaceName + ')' : '';
                        entry.title = '<div class="oncall-event day-info" data-event-id="'+entry.id+'" data-color-index="'+colorIndex+'" data-override="'+entry.overridden+'">'
                                        + '<div>'+ moment(entry.start).format(timeFormat)+' - '+ moment(entry.end).format(timeFormat) +'</div>'
                                        + '<div data-schedule-id="'+entry.schedule.id+'" data-shift-id="'+entry.shift.id+'">'+ escapeHtml(entry.schedule.name) +' / '+ escapeHtml(entry.shift.name) + escapeHtml(workspaceLabel) +'</div>'
                                        + '<div data-user-id="'+entry.user.id+'">(<span class="roster-type">'+entry.roster_type.toLowerCase()+'</span>) '+entry.user.name+'</div>'
                                    + '</div>';
                        addShiftEventDelegationPill(self.options.currMode, entry);
                    }
                    entry.original_event_title = entry.title;
                    entry.subject = entry.title;
                    entry.module_name = "oncall_shift_events";
                    entry.window_type = 'oncall_shift_events';
                }
                if (entry.start) {
                    // At first time the srart and end time is in the date object. 
                    // So on PJAX for some delay its throwing error in substring is not a function, due to the Object type.
                    // For safe here checking the object and assigining as a string.
                    if(typeof entry.start == "object") {
                        entry.start = entry.start._i;
                    }
                    if (entry.start.length > 20)
                        entry.start = entry.start.substring(0, entry.start.length - 6);
                    else
                        entry.start = entry.start.substring(0, entry.start.length - 1);
                }
                if (entry.end != null && entry.end) {
                    // At first time the srart and end time is in the date object. 
                    // So on PJAX for some delay its throwing error in substring is not a function, due to the Object type.
                    // For safe here checking the object and assigining as a string.
                    if(typeof entry.end == "object") {
                        entry.end = entry.end._i;
                    }
                    if (entry.end.length > 20)
                        entry.end = entry.end.substring(0, entry.end.length - 6);
                    else
                        entry.end = entry.end.substring(0, entry.end.length - 1);
                }
                if (!entry.end && entry.module_name == 'delegates') {
                    entry.no_end = true;
                    entry.end = moment(entry.start).years(moment(entry.start).get('years') + 10)
                }
                entry.e_sb = entry.start;
                entry.e_eb = entry.end;
                e_s = moment(entry.start);
                e_e = moment(entry.end);
                diff_time = moment.duration(e_e.diff(e_s));
                if (diff_time.asHours() >= 24 && curr_view.name != "month") {
                    if ((e_s.get('Hours') != 0 || (e_s.get('Hours') == 0 && e_s.get('Minutes') != 0)) && e_e.get('Hours') == 0 && e_e.get('Minutes') == 0) {
                        new_event_1 = jQuery.extend({}, entry);
                        new_event_1.end = moment(new_event_1.start).endOf('day');
                        new_event_1.start = moment(new_event_1.start);
                        event_data.push(new_event_1);
                        entry.start = e_s.endOf('day').hour(24);
                    }
                    if (e_s.get('Hours') == 0 && e_s.get('Minutes') == 0 && (e_e.get('Hours') != 0 || (e_e.get('Hours') == 0 && e_e.get('Minutes') != 0))) {
                        new_event_1 = jQuery.extend({}, entry);
                        new_event_1.start = moment(new_event_1.end).startOf('day');
                        new_event_1.end = moment(new_event_1.end);
                        event_data.push(new_event_1);
                        entry.end = e_e.startOf('day');
                    }
                    if ((e_s.get('Hours') != 0 || (e_s.get('Hours') == 0 && e_s.get('Minutes') != 0)) && (e_e.get('Hours') != 0 || (e_e.get('Hours') == 0 && e_e.get('Minutes') != 0))) {
                        new_event_1 = jQuery.extend({}, entry);
                        new_event_1.end = moment(new_event_1.start).endOf('day');
                        new_event_1.start = moment(new_event_1.start);
                        event_data.push(new_event_1);
                        entry.start = e_s.endOf('day').minutes(60).seconds(0);
                        new_event_2 = jQuery.extend({}, entry);
                        new_event_2.start = moment(new_event_2.end).startOf('day');
                        new_event_2.end = moment(new_event_2.end);
                        event_data.push(new_event_2);
                        entry.end = e_e.startOf('day');
                        if (Math.ceil(moment.duration(moment(entry.end).diff(moment(entry.start))).asHours()) < 24)
                            entry.skip_duration = true;
                    }
                    entry.allDay = true;
                }
                entry.start = e_s;
                entry.end = e_e;
                if (entry.module_name == 'delegates' && diff_time.asMinutes() == 15){
                    entry.typeName += ' min_event';
                }
                if (injectVal == "oncall_shift_events"){
                    entry.allDay = false;
                }
            });
            return event_data;
        },
        constructData: function(wholeData) {
            var events = [];
            if (this.options.currViewType != 'all'){
                if(this.options.currViewType == "itil_changes"){ // Show change windows events
                    if(wholeData.itil_changes && wholeData.itil_changes.length){
                        events = this.injectEventType(wholeData.itil_changes, this.options.currViewType);
                    }
                    if(wholeData.maintenance_window && wholeData.maintenance_window.length){
                        $.each(wholeData.maintenance_window, function(){
                            this.module_name = "change_window";
                            this.window_type = 'maintenance_window';
                        });
                        events = events.concat(this.injectEventType(wholeData.maintenance_window, 'change_window'));
                    }
                    if(wholeData.blackout_window && wholeData.blackout_window.length){
                        $.each(wholeData.blackout_window, function(){
                            this.module_name = "change_window";
                            this.window_type = 'blackout_window';
                        });
                        events = events.concat(this.injectEventType(wholeData.blackout_window, 'change_window'));
                    }
                    if(wholeData.cab_meeting && wholeData.cab_meeting.length){
                        $.each(wholeData.cab_meeting, function(){
                            this.module_name = "change_window";
                            this.window_type = 'cab_meeting';
                        });
                        events = events.concat(this.injectEventType(wholeData.cab_meeting, 'change_window'));
                    }
                }
                else if(this.options.currViewType == "oncall_shift_events"){
                    events = this.injectEventType(wholeData.shift_events, this.options.currViewType);
                }
                else{
                    events = this.injectEventType(wholeData, this.options.currViewType);
                }
            } else {
                var changeData = this.injectEventType(wholeData.itil_changes, "itil_changes"),
                    taskData = this.injectEventType(wholeData.itil_tasks, "itil_tasks");
                events = changeData.concat(taskData);
            }
            return events;
        },
        getCalendarDateFormat: function(module) {
            var date_format = jQuery('html').data('dateFormat');
            return this.options.calendarDateFormats[date_format][module];
        },
        getEventDesc: function(event) {
            var _desc = event.subject || event.title;
            var tm_format = current_user_time_format['moment'];
            if (event.profile_pic == null)
                event.profile_pic = this.options.defProfPic;

            // Show associated changes in change window events
            var changes_list = '', self = this;
            if(event.typeName == 'change_window' && event.window_type == "maintenance_window" && event.associated_changes){
                $.each(event.associated_changes, function(index){
                    changes_list += '#CHN '+ this.id + ' - ' + this.subject + '<br>';
                    if(index == event.associated_changes.length - 1){
                        changes_list += '<div class="mt5"><a href="'+self.options.href_attr[event.typeName][event.window_type] + event.id+'" target="_blank" class="mt5">'+I18n.t("js_translations.calendar.view_more")+'</a></div>';
                    }
                });
                changes_list = "<span class='agent_name'>"+I18n.t("js_translations.calendar.changes")+": <p class='sub_time'>"+(event.changes_count || 0)+"</p></span>"+
                    "<p class='sub_time'>"+changes_list+"</p>";
            }

            var fr_type_info = (this.options.is_FR_linked && event.item_type == 'fr-item') ? "<span class='agent_name'>"+I18n.t("js_translations.freshrelease.type")+": <p class='sub_time'>" + event.issue_type + " </p></span>" : '';

            var desc_obj = {
                "itil_changes": "<div><span class='pf-cont'>"+
                                    "<span class='title ellipsis'>" + event.title + "</span><img class='pf-pic pull-left' src='" + event.profile_pic + "'/>"+
                                    "<div class='pop_cnt pull-left'><span class='sub_time'>" + moment(event.e_sb).format("MMM DD, " + tm_format) + " - " + moment(event.e_eb).format("MMM DD, " + tm_format) + "</span>"+
                                    "<span class='agent_name'>"+changeCalendarData.get_change_calendar_label["priority"]+": "  + (event.priorityCls != null ? "<p class='sub_time priority "+self.options.priority_map[event.priorityCls]+"'>" +self.options.priority_choices[event.priorityCls]: "<p class='sub_time'>"+'--') + "</p></span>"+
                                    "<span class='agent_name'>"+I18n.t("js_translations.calendar.agent")+": <p class='sub_time'>"  + (event.agent_name != null ? event.agent_name : '--') + "</p></span>"+
                                    "<span class='agent_name'>"+changeCalendarData.get_change_calendar_label["status"]+": <p class='sub_time'>" + event.status + " </p></span>"+
                                "</div></span></div>",

                "change_window": "<div><span class='pf-cont'>"+
                                    "<span class='title ellipsis'>" + event.title + "</span><div class='pop_cnt pull-left'>"+
                                    "<span class='agent_name'>"+I18n.t("js_translations.calendar.duration")+": <p class='sub_time'>" + moment(event.e_sb).format("MMM DD, " + tm_format) + " - " + moment(event.e_eb).format("MMM DD, " + tm_format) + "</p></span>"+
                                    changes_list+
                                    "</div></span></div>",
                "itil_tasks": "<div><span class='pf-cont'><span class='title ellipsis'>" + event.title + "</span><img class='pf-pic pull-left' src='" + event.profile_pic + "'/><div class='pop_cnt pull-left'><span class='sub_time'>" + moment(event.e_sb).format("MMM DD, " + tm_format) + "</span><span class='agent_name'>"+I18n.t("js_translations.calendar.agent")+": <p class='sub_time'>" + (event.agent_name != null ? event.agent_name : '--') + "</p></span><span class='agent_name'>"+I18n.t("js_translations.calendar.status")+": <p class='sub_time'>" + event.status + " </p></span>"+fr_type_info+"</div></span></div>",
                "itil_tasks delegates": "<div><span class='pf-cont'><img class='pf-pic pull-left' src='" + event.profile_pic + "'/><div class='pop_cnt pull-left'><span class='title'>" + escapeHtml(event.title) + "</span><span class='sub_time'>" + (!event.no_end ? (moment(event.e_sb).format("MMM DD YYYY, " + tm_format) + " - " + moment(event.e_eb).format("MMM DD YYYY, " + tm_format)) : (this.options.from_date + moment(event.e_sb).format("MMM DD YYYY, " + tm_format))) + "</span><span class='agent_name pull-left'>" + event.subject + " </span></div></span></div>",
                "itil_tasks delegates min_event": "<div><span class='pf-cont'><img class='pf-pic pull-left' src='" + event.profile_pic + "'/><div class='pop_cnt pull-left'><span class='title'>" + escapeHtml(event.title) + "</span><span class='sub_time'>" + (!event.no_end ? (moment(event.e_sb).format("MMM DD YYYY, " + tm_format) + " - " + moment(event.e_eb).format("MMM DD YYYY, " + tm_format)) : (this.options.from_date + moment(event.e_sb).format("MMM DD YYYY, " + tm_format))) + "</span><span class='agent_name pull-left'>" + event.subject + " </span></div></span></div>"
            }
            return desc_obj[event.typeName];
        },
        getScrollTime: function() {
            return moment().format("HH:mm:ss");
        },
        /**
         * 
         * @param {*} evt1 
         * @param {*} evt2 
         * 
         * For grouping the events in below order
         * 1. Shift id - Compare return value(-1 or 1)
         * 2. Ordering title to top -Compare return value(-1 or 1)
         * 3. Roster type - Compare return value(-1 or 1)
         * 4. Shift start time - This is taken care by fullcalender.js if we didn't send 0 on compare.
         * 
         */
        customCompareSegs: function(evt1, evt2) {
            if(this.view.type === 'month' && evt1.event.typeName === 'oncall_shift_events'){
                if(evt1.event.shift.id !== evt2.event.shift.id)
                    return evt1.event.shift.id - evt2.event.shift.id; // earlier shifts go first
                if(evt1.event.isTitle) return -1; // if event 1 is a title, goes first
                if(evt2.event.isTitle) return 1; // // if event 2 is a title, goes first
                if(evt1.event.roster_type !== evt2.event.roster_type) 
                    return evt1.event.roster_type < evt2.event.roster_type ? -1 : 1; // sorts by roaster_type
            }
        },
        createPopup: function(info, event, popUp, imageUrl, allAgents) {
            var timeFormat = window.current_user_time_format.fs_time_format === "12h" ? 'hh:mm A' : 'HH:mm';
            var rosterType = {
                'PRIMARY': I18n.t('js_translations.calendar.oncall.rosters.primary.card_info'),
                'SECONDARY': I18n.t('js_translations.calendar.oncall.rosters.secondary.card_info'),
                'TERTIARY': I18n.t('js_translations.calendar.oncall.rosters.tertiary.card_info')
            }
            var hasSchedulePermission = this.options.loggedInUserScheduleIds.some(function (scheduleId) {
                return scheduleId === info.schedule.id
            });
            var canDelegateShift = hasSchedulePermission && !moment(info.e_eb).isBefore(moment());
            var cardInfo = {
                scheduleName: info.schedule.name,
                scheduleLink: getScheduleLink(info.schedule),
                shiftName: info.shift.name,
                colorIndex: getShiftTileColor(info.user.name),
                rosterType: rosterType[info['roster_type']],
                agentName: info.user.name,
                agentId: info.user.product_user_id,
                workspace: getWorkspaceDetails(info.schedule, workspaceText, info.typeName, multi_workspace_mode),
                eventStartTime: moment(info.e_sb).format("MMM DD, YYYY, " + timeFormat),
                eventEndTime: moment(info.e_eb).format("MMM DD, YYYY, " + timeFormat),
                agents: allAgents,
                canDelegateShift: canDelegateShift,
                isEventDelegated: info.delegated_to || info.overridden,
                delegatedAgent: info.delegated_to && info.delegated_to.user.name
            };
            if(imageUrl && imageUrl.length) {
                cardInfo['isIcon'] = true;
                cardInfo['agentIcon'] = imageUrl;
            }
            else {
                cardInfo['uniqueCode'] = getShiftTileColor(info.user.name);
                cardInfo['name'] = info.user.name[0].toUpperCase();
            }
            popUp.removeClass('hide');
            popUp.css('top', (screen.height - event.clientY < 300) ? event.clientY - 300 : event.clientY - 100);
            popUp.css('left', (screen.width - event.clientX < 320) ? event.clientX - 320 : event.clientX);
            var popUpTemplate = 'oncall-calendar/shift-event-details-popup';
            popUp.find('.oncall-popup').html(HBSUtils.getTemplate(popUpTemplate)(cardInfo));
            if(event.type == 'click') {
                popUp.attr('data-click', true);
                popUp.find('.ficon-close').removeClass('hide');
            }
            if(event.type == 'mouseover' || event.type == 'mouseenter') {
                popUp.find('.ficon-close').addClass('hide');
            }
            if(event.type == 'mouseout' || event.type == 'mouseleave') {
                popUp.find('.ficon-close').removeClass('hide');
                popUp.addClass('hide');
            }
        },
        toggleOncallPopup: function(info, event, self) {
            var popUp = jQuery('.oncall-popup-wrapper');
            if(this.options.currViewType == 'oncall_shift_events' && !popUp.attr('data-click')) {
                var agents = window['agents-groups'] && window['agents-groups'].agents, selectedAgent = {};
                if(agents) {
                    for(var agent of agents) {
                        if(agent.id == info.user.product_user_id) {
                            selectedAgent = agent;
                            break;
                        }
                    }
                }
                this.options.shiftEventInfo = info;
                if(selectedAgent.avatar_url !== undefined) {
                    self.createPopup(info, event, popUp, selectedAgent.avatar_url, agents)
                }
                else {
                    privateApiAjax({
                        url: ItilUtil.profileImageUrl(info.user.product_user_id),
                        success: function(response) {
                            selectedAgent.avatar_url = response.image_url;
                            self.createPopup(info, event, popUp, response.image_url, agents)
                        }
                    });
                }
            }
        },
        initCalendar: function() {
            var self = this;
            var defaultView = self.options.change_window_id ? 'month' : 'agendaWeek'; // set default view as month if redirected to change calendar while running cab meeting
            $(self.options.calDom).fullCalendar({
                slotDuration: '00:30:00',
                defaultView: defaultView,
                now: new Date(),
                weekMode: "variable",
                lazyFetching: false,
                allDayText: "All-Day",
                scrollTime: self.getScrollTime(),
                getCurrentViewType: function() {
                    return self.options.currViewType
                },
                dayPopoverFormat: self.options.dayPopoverFormat[self.options.currViewType] || 'dddd D MMMM YYYY',
                customCompareSegs: self.customCompareSegs,
                smallTimeFormat: current_user_time_format['moment'],
                eventClick: function(info, event) {
                    self.toggleOncallPopup(info, event, self);
                },
                eventMouseover: function(info, event) {
                    self.toggleOncallPopup(info, event, self);
                },
                eventMouseout: function(info, event) {
                    self.toggleOncallPopup(info, event, self);
                },
                header: {
                    left: 'Calendar',
                    center: '',
                    right: 'title prev next agendaDay,agendaWeek,month'
                },
                eventLimitText: function(evCnt) {
                    return "+" + evCnt + " more"
                },
                views: {
                    month: {
                        columnFormat: 'ddd',
                        titleFormat: 'MMMM YYYY',
                        eventLimit: 4
                    },
                    day: {
                        titleFormat: 'MMMM YYYY',
                        columnFormat: self.getCalendarDateFormat("day-columnFormat"),
                        eventLimit: 3

                    },
                    week: {
                        titleFormat: self.getCalendarDateFormat("week-titleFormat"),
                        columnFormat: self.getCalendarDateFormat("week-columnFormat"),
                        eventLimit: 3
                    }
                },
            eventSources: [ // using this, as we have multiple data sources
            {
                events: function(start, end, timezone, callback) {
                    $('#calendarAlertContainer').addClass('hide');
                    var events = [];
                    if (!self.options.isInit) {
                        events = self.constructData(self.options.initData);
                        callback(events);
                    } else {
                        if ($("#global-calendar #load_cont").length)
                            $("#load_cont").show();
                        else
                            $("#global-calendar").append($(self.options.loading_div));

                        $("#load_cont").css("top", $(".fc-toolbar").offset().top - $(window).scrollTop() + 45 + 'px')

                        if(self.options.currViewType == 'oncall_shift_events'){
                            //Convert the time to UTC
                            var params = {
                                start_time: moment(self.options.calendarObj.start_date, date_format).utc().format(utc_date_format),
                                end_time: moment(self.options.calendarObj.end_date, date_format).utc().format(utc_date_format)
                            }
                            var shiftId = $('#oncall_schedule_shift_val').data('shift-id');
                            var scheduleId;
                            if($('#userSelectOptionOncall').hasClass('hide')){
                                var scheduleData = $('#groupSelectOptionOncall').select2('data');
                                scheduleId = (scheduleData && scheduleData.ocs_schedule_id) || -1;
                            } else {
                                scheduleId = $('#oncall_schedule_shift_val').data('schedule-id');
                            }
                            var userId = $('#userSelectOptionOncall').val();
                            if(shiftId !== 'all'){
                                params.shift_id = shiftId;
                            }
                            if(scheduleId !== 'all' && scheduleId !== -1 ){
                                params.schedule_id = scheduleId;
                            }
                            if(self.options.currMode === 'user') {
                                params.user_id = userId;
                            }
                            if(self.options.currRoster != 'ALL') {
                                params.roster_type = self.options.currRoster;
                            }
                            var showOncallAlert = function(){
                                $('#calendarAlertContainer .content-text').addClass('hide');
                                $('#calendarAlertContainer .'+self.options.currMode+'-text').removeClass('hide');
                                $('#calendarAlertContainer').removeClass('hide');
                            }
                            if(scheduleId === -1){
                                eventSuccessCallback({shift_events: []});
                                showOncallAlert();
                            } else {
                                self.options.fetch_event_call = privateApiAjax({
                                        url: self.options.onCallShiftEvents,
                                        type: 'GET',
                                        async: false,
                                        data: params,
                                        success: function(data) {
                                            data.shift_events.forEach(function(event) {
                                                if(event.delegated_to) {
                                                    event.user = event.delegated_to.user;
                                                }
                                            });
                                            eventSuccessCallback(data);
                                            if(!data.shift_events || !data.shift_events.length){
                                                showOncallAlert();
                                            }
                                        }
                                });
                            }
                        } 
                        else if(self.options.currViewType == 'itil_changes'){
                            self.options.calendarObj.filter = 'itil_changes';
                            if(multi_workspace_mode == true && parseInt($('#workspace_id').val()) != global_workspace_id){
                                self.options.calendarObj.workspace_id = parseInt($('#workspace_id').val());
                            }else if(single_workspace_mode == true){
                                self.options.calendarObj.workspace_id = primary_workspace_id;
                            }else{
                              delete self.options.calendarObj['workspace_id'];
                            }                            
                            self.options.calendarObj.change_window_id = self.options.change_window_id;
                            if(self.options.change_window_id) {
                                delete self.options.calendarObj.data_hash;
                                self.options.fetch_event_call = privateApiAjax({
                                    url: API_V2_PATH + '/cab_meetings/'+ self.options.change_window_id +'/associated_changes?calendar_view=true',
                                    type: 'GET',
                                    success: function(data) {
                                        eventSuccessCallback(data);
                                    }
                                });
                            } else {
                                self.options.calendarObj.filter = changewindow_filters;
                                self.options.fetch_event_call = privateApiAjax({
                                    url: self.options.changeWindowURL,
                                    dataType: 'json',
                                    type: 'POST',
                                    data: ItilUtil.protoJSONStringify(self.options.calendarObj),
                                    success: function(data) {
                                        eventSuccessCallback(data);
                                    }
                                });
                            }
                        }
                        else{
                            self.options.fetch_event_call = $.ajax({
                                url: self.options.baseURL,
                                dataType: 'json',
                                data: self.options.calendarObj,
                                success: function(data) {
                                    eventSuccessCallback(data);
                                }
                            });
                        }

                        function eventSuccessCallback(data){
                            events = self.constructData(data);
                            callback(events);
                            self.check_scroll_top();
                            
                            if(!self.options.is_FR_linked)
                                $("#load_cont").hide();

                            self.resizeCalendar();
                        }
                    }
                }
            },
            {
                events: function(start, end, timezone, callback){
                    self.getFREvents(callback);
                }
            }
            ],
                eventAfterRender: function(event, element, view) {
                    if (event.allDay) {}
                },
                eventRender: function(event, element, view) {
                    if (event.skip_duration)
                        return false;
                    var iconClassName = self.options.moduleMapping[event.module_name];
                    if(event.module_name == "fr-item") {
                        iconClassName = self.options.fr_options.has_v3_pm ? 'ficon-project_mgmt' : 'ficon-freshrelease-rocket';
                    }
                    element.find('.fc-content').addClass(iconClassName);
                    element.addClass(event.typeName).addClass(self.options.priority_map[event.priorityCls]);

                    if(event.typeName == "change_window"){
                        element.addClass(event.window_type);
                    }

                    if (event.hover_required)
                        element.find('.fc-content').qtip({
                            content: {
                                text: self.getEventDesc(event)
                            },
                            position: {
                                my: 'top center',
                                at: 'bottom left',
                                viewport: $(window),
                                adjust: {
                                    method: 'none shift'
                                }
                            },
                            style: {
                                classes: 'ui-tooltip-ticket ui-tooltip-rounded calendar-qtip ' + (event.typeName == "change_window" ? event.window_type : self.options.currViewType) + " " + event.module_name
                            },
                            show: {
                                solo: true,
                                delay: 200,
                                effect: function(offset) {
                                    jQuery(this).show("fade", 200); // "this" refers to the tooltip
                                }
                            },
                            hide: {
                                when: {
                                    event: 'unfocus'
                                },
                                fixed: true,
                                delay: 100
                            },
                            events: {
                                show: function(event, api) {
                                    if (!api.elements.target.closest('.fc-more-popover').length)
                                        $("div.fc-popover.fc-more-popover").hide().remove();
                                }
                            }
                        });
                    if (event.module_name != 'delegates'){
                        var url = (event.module_name === 'projects') ? ('/projects/' + event.module_display_id + '/tasks/' + event.task_id) : (self.options.taskURLPre + event.task_id + self.options.taskURLPost);
                        
                        var href = '';
                        if(event.typeName == 'itil_tasks'){
                            href = url;
                        }
                        else if(event.typeName == 'itil_changes'){
                            href = self.options.href_attr[event.typeName] + event.id;
                        }
                        else if(event.typeName == 'change_window'){
                            href = self.options.href_attr[event.typeName][event.window_type] + event.id;
                        }
                        else if(event.typeName == 'oncall_shift_events'){
                            href = 'javascript:void(0)';
                        }
                        element.attr('href', href);

                        if(event.item_type == "fr-item"){
                            element.attr({
                                'class': element.attr('class') + ' fr-item',
                                'href' : '#',
                                'data-frentity-key': event.fr_key,
                                'data-frentity-type': 'issue',
                                'rel': 'freshdialog',
                                'data-target': '#frentity-details',
                                'data-classes': 'side-modal associate-modal'
                            })
                        }
                    }
                    if (event.typeName == 'itil_tasks' && event.item_type != "fr-item") {
                        
                        /* Modal dialog */
                        // element.attr({
                        //     'data-target': '#edit-my-task-dialog',
                        //     'rel': 'freshdialog',
                        //     'data-submit-label': 'Update',
                        //     'data-reset-on-close': true,
                        //     'data-destroy-on-close': true,
                        //     'data-submit-loading': 'Updating...'
                        // });

                       /* Slide pane */ 
                        element.off('click').on('click', function(e){
                            e.preventDefault();
                            var url = (event.module_name === 'projects')
                                        ? ItilUtil.createUrl('projects', event.module_display_id, 'tasks', event.task_id)
                                        : ItilUtil.createUrl('itil', 'it_tasks', event.task_id, 'edit_my_task');
                            fetchSidePaneDataWithUrl('modal_task_container', url); 
                            jQuery("#modal_task_container").addClass('active');
                            return false;
                        });
                    }
                    if (event.typeName != 'itil_tasks' && event.typeName != 'change_window') {
                        element.attr({
                            'target': '_blank'
                        });
                    }
                    if (event.typeName == 'oncall_shift_events') {
                        element.removeAttr('target');
                    }
                    if (!event.edit_permission) {
                        element.attr({
                            'data-template-footer': '',
                        })
                    }
                }
            });
            jQuery('.oncall-popup-wrapper .ficon-close').on('click', function() {
                jQuery('.oncall-popup-wrapper').addClass('hide').removeAttr('data-click');
            });
        },
        check_scroll_top: function(_scroll) {
            /* Removed window scroll for sticky changes
            var scroll_ht = _scroll || $(window).scrollTop();
            var all_day_ht = $(this.options.all_day_cont).height();
            var more_cont;

            if ($(this.options.calDom).fullCalendar('getView').name != "month" && this.options.currViewType != "itil_tasks") {
                if (scroll_ht >= $("#global-calendar").offset().top + 60) {
                    more_cont = scroll_ht - $("#global-calendar").offset().top - 35;
                    $(this.options.all_day_cont).addClass('all_day_sticky');
                    $(".fc-time-grid-container").css('margin-top', all_day_ht + 95 + 'px');
                    if ($(".fc-popover.fc-more-popover").length)
                        $(".fc-popover.fc-more-popover").css('top', more_cont + 1 + 'px');
                }
                if (scroll_ht < $("#global-calendar").offset().top + 60) {
                    $(this.options.all_day_cont).removeClass('all_day_sticky');
                    $(".fc-time-grid-container").css('margin-top', 0);
                    if ($(".fc-popover.fc-more-popover").length)
                        $(".fc-popover.fc-more-popover").css('top', '-38px');
                }
            } */
        },

        // Get FR Tasks data and push it to calendar events
        getFREvents: function(callback) {
            var self = this,
                cal_user_id = (self.options.currMode === 'user' && self.options.calendarObj.agent_id === '') ? self.options.currAgent : self.options.calendarObj.agent_id;

            function pushCalEvents(events_arr) {
                callback(self.constructData(events_arr));

                self.check_scroll_top();

                if (self.options.is_FR_linked) {
                    $("#load_cont").hide();
                    self.resizeCalendar();
                    setupFRTaskModal(fr_options, self.options.quickCloseProjects);
                }
            }

            function momentEndTime(value, addTime){
                if(addTime) {
                    if(window.hasUpdatedPlugins){
                        return moment(value).utcOffset(self.options.fr_options.timezone).add(30, 'Minutes').format(null);
                    }
                    return moment(value).zone(self.options.fr_options.timezone).add(30, 'Minutes').format(null);
                }

                if(window.hasUpdatedPlugins){
                    return moment(value).utcOffset(self.options.fr_options.timezone).format(null);
                }
                return moment(value).zone(self.options.fr_options.timezone).format(null);
            }

            function UTCDate(cal_date, format) {
                // given calendar date will be converted to utc date
                // ex: 2021-01-14 00:00:00 in GMT+0530 will become 2021-01-13 18:30:00
                var localDate = moment(cal_date).format(format);
                return moment(new Date(localDate).toUTCString()).utc().format(format)
            }

            function fetchFRIssues(){
                var cal_date_range = $(self.options.calDom).fullCalendar('getView'),
                    cal_start_date = UTCDate(cal_date_range.start, 'YYYY-MM-DD HH:mm:ss'),
                    cal_end_date = moment(cal_date_range.end).format('YYYY-MM-DD HH:mm:ss'),
                    fr_events = [],
                    userMapper = {},
                    fr_unassigned_user_id = "-999",
                    urlParams = {
                        "query_hash":
                            {
                                "0": {"condition": "owner_id", "operator": "is_in",
                                    "value": (cal_user_id !== '0') ? fr_options.users[cal_user_id].id : fr_unassigned_user_id
                                },
                                "1": {"condition": "due_by", "operator": "is_in_the_range",
                                    "value": [cal_start_date, cal_end_date].toString()        },
                                "2": {"condition": "resolved", "operator": "is", "value": "0" }
                            },
                            "per_page": 60,
                            "page" : 1
                    };

                function getIssuesByPages(page_num){
                    urlParams.page = page_num;

                    self.options.fetch_event_call = $.ajax({
                        url: "/api/_/freshrelease/settings/filter_issues",
                        dataType: 'json',
                        data: {'setting':urlParams},
                        success: function(responseData) {
                            if(responseData.body.issues.length != 0){
                                $.each(responseData.body.users, function(){
                                    if(userMapper[this.id] == undefined){
                                        userMapper[this.id] = { "name": this.name, "avatar_url": this.avatar_url };
                                    }
                                });

                                $.each(responseData.body.issues, function(){
                                    if(this.due_by != null && this.status_category != "Completed"){
                                        var issue_event = {
                                            "title": this.key + ' - ' + this.name,
                                            "agent_name": this.owner_id ? userMapper[this.owner_id].name : null,
                                            "profile_pic": this.owner_id ? userMapper[this.owner_id].avatar_url : null,
                                            "start": momentEndTime(this.due_by), 
                                            "end": momentEndTime(this.due_by, true),
                                            "status": this.status,
                                            "issue_type": this.issue_type,
                                            "module_name": "fr-item", 
                                            "item_type": "fr-item",
                                            "fr_key": this.key,
                                            "edit_permission": true
                                        }
                                        fr_events.push(issue_event);
                                    }
                                });
                            }

                            if(page_num < responseData.body.meta.total_pages){
                                getIssuesByPages(page_num + 1);
                            }
                            else{
                                pushCalEvents(fr_events);
                            }
                        },
                        error: function () {
                            pushCalEvents(fr_events);
                        }
                    });
                }

                getIssuesByPages(1);
            }

            if (self.options.is_FR_linked && self.options.fr_options.has_v3_pm) {
                var projectMembershipsUrl = '/api/_/freshrelease/settings/project_memberships';
                var allowedRoles = ['project_member', 'project_admin', 'account_admin']
                privateApiAjax({
                    url: projectMembershipsUrl,
                    success: function (response) {
                        var project_memberships = response.body.project_memberships, roles = response.body.roles;
                        var rolesMapping = {};
                        var quickCloseProjects = {};
                        $.each(roles, function (index, role) {
                            if (allowedRoles.indexOf(role.name) > -1) {
                                rolesMapping[role.id] = role.name
                            }
                        });
                        $.each(project_memberships, function (index, project) {
                            if (rolesMapping[project.role_id]) {
                                quickCloseProjects[project.project_id] = rolesMapping[project.role_id]
                            }
                        });
                        self.options.quickCloseProjects = quickCloseProjects;
                    }
                });
            }

            if (!self.options.is_FR_linked) {
                pushCalEvents([]);
            } else if (self.options.currViewType !== 'itil_tasks' ||
                (self.options.currViewType === 'itil_tasks' && self.options.currMode === 'group')) {
                pushCalEvents([]);
            } else if (cal_user_id != 0 && fr_options.users[cal_user_id] == undefined) {
                $.ajax({
                    url: "/api/_/freshrelease/settings/get_user_id",
                    data: {
                        "placeholder": {
                            "email": task_users[cal_user_id]
                        }
                    },
                    success: function (res) {
                        if (res.body.users.length) {
                            fr_options.users[cal_user_id] = res.body.users[0];
                            fetchFRIssues();
                        } else {
                            pushCalEvents([]);
                        }
                    },
                    error: function () {
                        pushCalEvents([]);
                    }
                });
            }
            else{
                fetchFRIssues();
            }
        },

        initNestedField: function (filterValues) {
            var self = this;
            $('#change_form_properties').find('.filter-row[data-container=nested_field]').each(function (index, fieldElm) {
                var fieldName = $(fieldElm).data('condition');
                var fieldJson = _.find(self.change_fields, function (obj) { return obj.name === fieldName });
                var category_id = fieldJson.id + "_category";
                var sub_category_id = fieldJson.id + "_sub_category";
                var sub_category_item_id = fieldJson.id + "_item_sub_category";
                var subCategoryFieldName = $(fieldElm).find('#' + sub_category_id).attr('name');
                var subCategoryItemFieldName = $(fieldElm).find('#' + sub_category_item_id).attr('name');
                jQuery('#'+category_id).nested_select_tag({
                    initValues: {
                        category_val: (filterValues[fieldName] && filterValues[fieldName]["value"]) || '',
                        subcategory_val: (filterValues[subCategoryFieldName] && filterValues[subCategoryFieldName]["value"]) || '',
                        item_val: (filterValues[subCategoryItemFieldName] && filterValues[subCategoryItemFieldName]["value"]) || ''     
                    },
                    include_blank: 'any',
                    data_tree: fieldJson.choices,
                    subcategory_id: sub_category_id,
                    item_id: sub_category_item_id
                });
                jQuery(document).on('click', '#s2id_'+ category_id, function(){
                    jQuery('#s2id_'+ sub_category_id).select2("enable");
                });
                jQuery(document).on('click', '#s2id_'+ sub_category_id, function(){
                    jQuery('#s2id_'+ sub_category_item_id).select2("enable");
                });
            })
        },

        initSelect2AutoComplete: function(filterValues) {
            var self = this;
            var select2_format = function(result, container, query) {
                return result.value;
            }
    
            var select2_results = function(result, container, query) {
                var name = result.value, detail,
                    display_result = "<b>"+ name + "</b>";
                if(result.info != undefined){
                var split_info = result.info.split(/<|\(/);
                detail = split_info[1] ? split_info[1].slice(0,-1) : result.info;
                if(detail.length > 25)
                    detail = split_info[1].substring(0,26)+ "...";
                display_result += "<br><span class='select2_list_detail'>" + detail + "</span>";
                }
                return display_result;
            }
            $('#change_form_properties').find('[data-container=autocomplete_select]').each(function(index, field) {
                var condition = $(field).data('condition');
                var max_limit = AUTOCOMPLETE_DEFAULTS[condition]['max_limit'] || 3;
                var url = AUTOCOMPLETE_DEFAULTS[condition]['url'];
                var filterKey = /** FIELD_NAME_ALIAS[condition] ||*/ condition;
                var placeholder = AUTOCOMPLETE_FIELD_PLACEHOLDER[condition+"_placeholder"] || '';
                var selectedValue = filterValues[filterKey]["value"].map(function(obj) {
                    return {
                        id: obj.id,
                        value: obj.name,
                        text: obj.name
                    };
                })
                
                jQuery('#' + condition + "_filter").select2({
                    placeholder: placeholder,
                    minimumInputLength: 2,
                    multiple: true,
                    allowClear: true,
                    maximumSelectionSize: max_limit,
                    data: selectedValue,
                    dropdownOffset: true,
                    ajax: { 
                        url: url,
                        dataType: 'json',
                        data: function (term) {
                            if(condition == 'software'){
                              return{
                               search_term: term,
                               filter: "managed",
                              };
                            }
                            else{
                                return { q: term, all_users: true };
                            }  
                        },
                        results: function (data) {
                          var results = [];
                          if(condition == 'software')
                          {
                            jQuery.each(data.applications,function(i,item){
                               results.push({id: item.id, value: item.name});
                            });
                          }
                          else{
                            jQuery.each(data.results, function(i, item){
                                results.push({id: item.id, value: escapeHtml(item.value), info: item.details});
                            });
                          }
                          return { results: results }
                        }
                    },
                    initSelection : function (element, callback) {
                      callback( selectedValue );
                    },
                    specialFormatting: true,
                    formatResult: select2_results,
                    formatSelection: select2_format,
                    formatNoMatches: function () { return I18n.t('js_translations.change_calendar_filter.select2_no_match', {condition: condition.fs_capitalize()})},
                    formatInputTooShort: function (input, min) { 
                        return I18n.t("js_translations.enter_characters", {char_count: (min - input.length)}); },
                    formatSelectionTooBig: function (limit) { 
                        return I18n.t('js_translations.change_windows.select2_maximum_limit', {limit: limit, condition: condition}); },
                });
                jQuery("#"+ condition +"_filter").select2("val",[]);
            }); 
        },

        initDateTypeFilterField: function () {
            var ACCOUNT_FORMAT = getDateFormat("filter_format");

            jQuery('.date_options').each(function(index, item){
                if (jQuery(item).data("selectedValue")!= undefined){
                  if(jQuery(item).data("selectedValue").toString().split("-").length ==2){
                    jQuery(item).next().find('.date_value').val(jQuery(item).data("selectedValue"));
                    jQuery(item).val("set_date").change();
                    jQuery(item).next().show();
          
                  }
                }
            });
            jQuery('.date_value_container').find('.date_value').each(function(index,item){
                //Set date value;
                if(jQuery(item).val() == "") {
                    // daterangepicker expects dates in default eng format
                    if(window.hasUpdatedPlugins) {
                        value = moment().locale('en').subtract(1,'month').format(ACCOUNT_FORMAT) + " - " + moment().locale('en').subtract(1,'day').format(ACCOUNT_FORMAT);
                    } else {
                        value = moment().lang('en').subtract(1,'month').format(ACCOUNT_FORMAT) + " - " + moment().lang('en').subtract(1,'day').format(ACCOUNT_FORMAT);
                    }
                    jQuery(item).val(value);
                } else {
                    // daterangepicker expects dates in default eng format
                    startDate = new Date(jQuery(item).val().split("-")[0]);
                    endDate = new Date(jQuery(item).val().split("-")[1]);
                    if(window.hasUpdatedPlugins) {
                        value = moment(startDate).locale('en').format(ACCOUNT_FORMAT) + " - " + moment(endDate).locale('en').format(ACCOUNT_FORMAT);
                    } else {
                        value = moment(startDate).lang('en').format(ACCOUNT_FORMAT) + " - " + moment(endDate).lang('en').format(ACCOUNT_FORMAT);
                    }
                    jQuery(item).val(value);
                }

                var options = {
                  ranges:{},
                  startDate: new Date(jQuery(item).val().split("-")[0]),
                  endDate: new Date(jQuery(item).val().split("-")[1]),
                  minDate: Date.parse('1/1/2010'),
                  format: getDateFormat("filter_format")
                };
                if(item.id == "created_date_range" )
                    options['maxDate'] = new Date();
                jQuery(item).bootstrapDaterangepicker(options);
            });
            jQuery(".range_inputs").hide();
            jQuery(".ranges").hide();
            jQuery('.date_value').on("show",function(){
                jQuery(".ranges .active").click();
            });
        },

        initChangeFieldAutoSearch: function(changeFields) {
            var self = this;
            filterFields = changeFields.filter(function(field) {
                return CHANGE_FIELD_DOM_TYPE_MAPPING[field.field_type] !== undefined;
            });
            jQuery("#change_filter_search").autocomplete({
                appendTo: "#calendar-filter",
                autoFocus: true,
                source: filterFields,
                select: function( event, ui ) {
                    event.preventDefault();
                    $.scrollTo('[data-condition="'+ui.item.name+'"]',{offset:200});
                    $('[data-condition="'+ui.item.name+'"]').animateHighlight();
                    $('[data-condition="'+ui.item.name+'"]').find("input:visible").focus();
                    $('#calendar-filter').find("#change_filter_search").val("");
                }
            });
            jQuery("#change_filter_search").on("blur", function(){
                $(this).val("");
            });
        },

        formatMaintenanceWindowResult: function (params) {
            function getDurationText(start_time, end_time){
                return ItilUtil.getDateOrTime(start_time, false) + ' '+ ItilUtil.getDateOrTime(start_time, true) + ' '+ I18n.t('js_translations.change_windows.to') + ' ' + ItilUtil.getDateOrTime(end_time, false) + ' '+ ItilUtil.getDateOrTime(end_time, true);
            }
            function formatWindowOptions(res){
                var $option = jQuery(res.element),
                    duration = (res.text == '...') ? '' : getDurationText($option.data('start-time'), $option.data('end-time'));
        
                return res.text + '<p class="change-window-duration muted">' + duration +'</p>';
            }
            if(jQuery('#change_form_properties .filter-row[data-condition=change_window').length){
                jQuery('#change_window')
                    .select2('destroy')
                    .select2({
                        formatResult: formatWindowOptions,
                        formatSelection: formatWindowOptions,
                        escapeMarkup: function(m) { return m; }
                    });
            }
        },
        
        renderChangeFilterTemplate: function() {
            new HBSComponent({
                el : $('#change_form_properties'),
                compiledTemplateFn: this.templates.filterTemplate,
                data: {
                    change_fields: this.change_fields,
                    changeFieldDomTypeMapping: CHANGE_FIELD_DOM_TYPE_MAPPING,
                    filterValue: this.formattedFilterValue,
                    fieldNameAlias : FIELD_NAME_ALIAS,
                }
            });
            this.initSelect2AutoComplete(this.formattedFilterValue);
            this.initNestedField(this.formattedFilterValue);
            this.initDateTypeFilterField();
            this.initChangeFieldAutoSearch(this.change_fields);
            this.formatMaintenanceWindowResult();
            LookupUtils.lookupAutocompleteChoices();
        },

        //return empty value if change filter checkbox is not checked
        getFilterData: function () {
            var self = this;
            var queryHash = [];
            var isChangeChecked = jQuery('#calendar-filter').find('input[name="itil_changes"]');
            var fieldToExclude = ['planned_start_date', 'planned_end_date', 'change_window_id'];
            
            if(!self.isApplyFilterBtnClicked && isChangeChecked) {
                var fields = JSON.parse(localStorage.getItem(changeFilterValueKey)) || [];
                fields = fields.filter(function (field) {
                    return fieldToExclude.indexOf(field.condition) == -1;
                });

                return fields.map(function (field) {
                    var condition, ff_name;
                    if(field.condition.indexOf('itil_change_cust_fields') > -1) {
                        condition = field.ff_name;
                        var index = condition.lastIndexOf("_");
                        if (index > 0) {
                            condition = condition.substring(0, index);
                        }
                        ff_name = 'custom_field';
                    }
                    return {
                        condition: condition || field.condition,
                        value: field.value,
                        type: ff_name || field.ff_name,
                        operator: field.operator
                    }
                });
            }

            if(isChangeChecked) {
                $('#change_form_properties').find('.filter-row').each(function () {
                    var $elm = $(this),
                        condition = $elm.data("condition"),
                        container = $elm.data("container"),
                        value, operator, ff_name;
                    if(container === 'autocomplete_select') {
                        value = $elm.find('#'+condition+'_filter').val() || '';
                    } else if(container === "nested_field" || container === 'sub-nested_field') {
                        value = $elm.find('select[name='+ condition +']').select2('val');
                    } else if(container == "multi_select" || container == "change_window") {
                        value = $elm.find('#'+condition).select2('val');
                    } else if(container == "single_select"){
                        if($elm.find('.date_options option:selected').val() != "any_time")
                            value = $elm.find('.date_options option:selected').val();
                        else {
                            value = $elm.find('#'+condition).select2('val');
                        }
                        if(value == "set_date") {
                            value = $elm.find('.date_value').val();
                        }
                    } else if(container == 'lookup') {
                        value = $elm.find('.filter_item:first').select2('data');
                    }

                    //check if alias is present corresponding to a condition
                    condition = FIELD_NAME_ALIAS[condition] || condition;
                    //Set operator and ff_name(type)
                    if(self.formattedFilterValue[condition] && self.formattedFilterValue[condition]["operator"]) {
                        operator = self.formattedFilterValue[condition]["operator"];
                        ff_name = self.formattedFilterValue[condition]["ff_name"]
                    } else if(CHANGE_CONDITION_HASH_FOR_DEFAULT_FIELDS[condition]) {
                        operator = CHANGE_CONDITION_HASH_FOR_DEFAULT_FIELDS[condition]["operator"];
                        ff_name = CHANGE_CONDITION_HASH_FOR_DEFAULT_FIELDS[condition]["type"]
                    }else {
                        //set custom field operator and ff_name(type)
                        switch(container) {
                            case 'nested_field':
                            case 'sub-nested_field':
                            case 'single_select':
                                operator = 'is'
                            case 'multi_select':
                            case 'lookup':
                                operator = 'is_in';    
                        }
                        ff_name = 'custom_field';
                    }
                    
                    value = container == 'lookup' ? value : value.toString();
                    if(((value && value.length) || (container == 'lookup' && value['value'])) && ((container != "nested_field") || (container == "nested_field" && value != "-1")) && ((container != "sub-nested_field") || (container == "sub-nested_field" && value != "-1"))) {
                        queryHash.push({
                            condition: condition,
                            operator: operator,
                            value: value,
                            type: ff_name
                        });
                    }
                });
            }
            return queryHash;
        },

        attachFilterEvents: function () {
            var self = this;
            $('#change_form_properties').on('change', '.select2', function (event) {
                if(this.classList.contains('date_options')){
                    if(jQuery(this).val() == "set_date"){
                        jQuery(this).next().show();
                        jQuery(this).next().children().focus();
                    }
                    else{
                        jQuery(this).next().hide();
                    }
                }
            });

            $('#calendar-filter').find('#reset-cal-filter').on('click', function() {
                var list = jQuery('#calendar-filter');
                jQuery('#change_form_properties').off();
                list.find('input[type="checkbox"]').prop('checked', true).trigger('change.change_calender');
                localStorage.removeItem(changeFilterValueKey); //clear stored filter value from local storage
                self.formattedFilterValue = self.transformFilterSelectedValue([], self.change_fields);
                self.isApplyFilterBtnClicked = false;
                self.renderChangeFilterTemplate();
                self.constructCalObject();
            });

            $('#apply-filter-btn').on('click', '.btn-primary', function (params) {
                self.isApplyFilterBtnClicked = true;
                self.constructCalObject();
            })
        },

        transformFilterSelectedValue: function(fields, change_fields) {
            var self = this;
            var result = {};
            fields.forEach(function(field) {
                var conditionName = field.condition;
                if(conditionName.indexOf('itil_change_cust_fields') > -1) {
                    conditionName = field.ff_name;
                    var index = field.ff_name.lastIndexOf("_");
                    if (index > 0) {
                        conditionName = field.ff_name.substring(0, index);
                    }
                    //set ff_name(type) to custom_field
                    field.ff_name = 'custom_field';
                } else if(field.field_type == 'multi_select') {
                    //covert string value into array
                    field.value = field.value.split(',');
                } else if(conditionName.indexOf('itil_change_additional_data') > -1) {
                    conditionName = field.ff_name;
                    var index = field.ff_name.lastIndexOf("_");
                    if (index > 0) {
                        conditionName = field.ff_name.substring(0, index);
                    }
                    if(field.value){
                        if(field.datasource == '1') {
                            field.value = field.value.map(function(l){ return l.id; });
                        }
                        field.value = field.value.fs_toJSON();
                    }
                }
                result[conditionName] = field;
            });

            change_fields.forEach(function(field) {
                var fName = field.name, operator, ff_name;
                if(result[FIELD_NAME_ALIAS[fName]]) {
                    result[fName] = result[FIELD_NAME_ALIAS[fName]];
                } else if(!result[fName]) {
                    if(CHANGE_FIELD_DOM_TYPE_MAPPING[field.field_type] === 'nested_field') {
                        var index = fName.lastIndexOf("_");
                        if(index > 0) {
                            result[fName] = result[fName.substring(0, index)];
                        }
                    } else {
                        value = [];
                        operator = CHANGE_CONDITION_HASH_FOR_DEFAULT_FIELDS[fName] ? CHANGE_CONDITION_HASH_FOR_DEFAULT_FIELDS[fName]["operator"] : '';
                        ff_name = CHANGE_CONDITION_HASH_FOR_DEFAULT_FIELDS[fName] ? CHANGE_CONDITION_HASH_FOR_DEFAULT_FIELDS[fName]["type"] : '';
                        if(field.field_type == 'custom_lookup') {
                            value = field.value ? ItilUtil.protoJSONStringify(field.value) : ItilUtil.protoJSONStringify([]);
                        }
                        result[fName] = {
                            operator: operator,
                            value: value,
                            ff_name: ff_name
                        };
                    }
                }
            })
            return result;
        },

        fetchAndRenderChangeFormFields: function(setWorkspace) {
            var self = this;
            var filterValues = JSON.parse(localStorage.getItem(changeFilterValueKey)) || [];
            var current_workspace_id = (single_workspace_mode ? primary_workspace_id : $("#workspace_id").val());
            if (setWorkspace) {
                var workspaceFilter = _.find(filterValues, function (filter) { return filter.condition === 'workspace_id'; });
                if (workspaceFilter && workspaceFilter.value !== current_workspace_id) {
                    current_workspace_id = workspaceFilter.value;
                    $("#workspace_id").val(current_workspace_id);
                }
            }
            //Set default value for agent and status fields if filter value is empty
            var getDefaultFilterSelectedValue = function (change_fields) {
                var defaultSelectedValue = [{condition: "owner_id", ff_name: "default", field_type: "multi_select", value: "0", operator: "is_in"}];
                var statusField = _.find(change_fields, function (field) { return field.name == 'status'; });
                var statusFieldVal = [];
                statusField.choices.forEach(function (choice) {
                    if(choice.id != 6) { //select all choices except closed
                        statusFieldVal.push(choice.id);
                    }
                });
                defaultSelectedValue.push({condition: "status", ff_name: "default", field_type: "multi_select", value: statusFieldVal.join(','), operator: "is_in"});
                localStorage.setItem(changeFilterValueKey, defaultSelectedValue.fs_toJSON());
                return defaultSelectedValue;
            }
            
            var setChoicesForDefaultFieldValue = function(change_fields) {
                change_fields.forEach(function(field) {
                    if(CHANGE_DEFAULT_FIELDS_CHOICES[field.name]) {
                        field.choices = field.choices.concat(CHANGE_DEFAULT_FIELDS_CHOICES[field.name]["choices"]);
                    } else if(CHANGE_DEFAULT_FIELDS_CHOICES[field.field_type]) {
                        field.choices = field.choices.concat(CHANGE_DEFAULT_FIELDS_CHOICES[field.field_type]["choices"]);
                    }
                })
                return change_fields;
            }

            privateApiAjax({
                url: API_V2_PATH + "/change_form_fields?array_format=true&workspace_id="+current_workspace_id,
                success: function (res) {
                    if(!filterValues.length) filterValues = getDefaultFilterSelectedValue(res.change_fields);
                    self.change_fields = setChoicesForDefaultFieldValue(DEFAULT_FIELDS.change_fields.concat(res.change_fields));
                    self.filterValues = filterValues;
                    self.formattedFilterValue = self.transformFilterSelectedValue(self.filterValues, self.change_fields);
                    self.constructCalObject();
                    self.renderChangeFilterTemplate();
                    self.attachFilterEvents();
                }
            });
        },

        attachEventHandlers: function() {
            var self = this;
            $('body').off('.fullCalendar');

            $("#groupSelectOption,#userSelectOption").select2('destroy');
            $("body").on("click.fullCalendar", ".fc-prev-button,.fc-next-button,.fc-agendaWeek-button,.fc-month-button,.fc-agendaDay-button", function() {
                if ($(this).hasClass("fc-agendaDay-button"))
                    $(self.options.calDom).fullCalendar('today');
                self.constructCalObject();
            });

            $('body').on('click.fullCalendar', '#user-icon, #users-icon', function() {
                if (self.options.currMode != $(this).data('user')) {
                    self.options.currMode = $(this).data('user');
                    $(this).toggleClass("fc-state-active");
                    $(this).siblings().toggleClass("fc-state-active");
                    $("#groupsCont,#usersCont").toggle();
                    $('.oncall-element, .user-group-element').addClass('hide');
                    $('#oncall_whos_container').addClass('hide');
                    if($('#selected_module').val() === 'oncall_shift_events'){
                        $('#oncall_whos_container').removeClass('hide');
                        if ($(this).data('user') == 'user'){
                            var defaultUserId = jQuery('#userSelectOptionOncall').data('default-user-id');
                            $("#userSelectOptionOncall").removeClass('hide').val(defaultUserId).trigger('change');
                        } else {
                            var defaultGroupId = jQuery('#groupSelectOptionOncall').data('default-group-id')
                            $("#groupSelectOptionOncall").removeClass('hide').val(defaultGroupId).trigger('change');
                        }
                    } else {
                        if ($(this).data('user') == 'user'){
                            $("#userSelectOption").removeClass('hide').select2().val($(this).children('option:first-child').val()).trigger('change');
                        } else {
                            $("#groupSelectOption").removeClass('hide').select2().val($(this).children('option:first-child').val()).trigger('change');
                        }
                    }
                }
            });
            $("#groupSelectOption,#userSelectOption").select2({
                minimumResultsForSearch: 10
            }).on('change', function() {
                self.options[$(this).data('seltype')] = $(this).select2("val");
                var selectedModule = jQuery('#selected_module').val();
                if(selectedModule !== 'oncall_shift_events') self.constructCalObject();
            }).select2("val", $(this).find('option:eq(1)').val());

            $("#userSelectOptionOncall, #groupSelectOptionOncall, #rosterSelectOptionOncall").on('change', function() {
                self.options[$(this).data('seltype')] = $(this).select2("val");
            });
            $("#oncall_schedule_shift_val, #rosterSelectOptionOncall").on('change', function() {
                self.constructCalObject();
            });

            $('body').on('change.fullCalendar', '#selected_module', function() {
                $('#calendarAlertContainer').addClass('hide');
                var seltype = $(this).data('seltype');
                self.options[seltype] = $(this).val();
                self.syncFcToolbarTitle();
            });
            $('#calendar-filter').on('change.fullCalendar', '#workspace_id', function() {
                $('#calendarAlertContainer').addClass('hide');
                self.fetchAndRenderChangeFormFields();
            });
            
            $("body").on('click.fullCalendar', '.fc-day-grid .fc-day-number,.fc-agendaWeek-view th.fc-day-header.fc-widget-header', function() {
                $(self.options.calDom).fullCalendar('changeView', 'agendaDay');
                $(self.options.calDom).fullCalendar('gotoDate', $(this).data('date'));
                self.constructCalObject();
            });
            jQuery('#modal_task_container').on('slideclose', function(){
              self.reload();           
            });
            // $("body").on("submit", "[rel=edit_my_task]", function(e) {
            //     e.preventDefault();
            //     var _this = $(this);
            //     if (_this.valid()) {
            //         $.ajax({
            //             url: _this.attr("action"),
            //             data: _this.serialize(),
            //             type: "PUT",
            //             success: function(data) {
            //                 $(".modal").modal("hide");
            //                 self.constructCalObject();
            //             }
            //         });
            //     }
            //     return false;
            // });
            $(document).on('loaded.bs.modal', "#edit-my-task-dialog", function() {
                var form = $(this).find('form')
                isEditable = $(this).find('.modal-footer').length > 0 ? true : false;
                if (!isEditable) {
                    $(form).find('textarea,input').attr('disabled', true);
                    setTimeout(function() {
                        $(form).children().find('select').select2('disable', true);
                    }, 200)
                }
            });

            $('#fc-export-btn').on('click', function (params) {
                var sidePanelElm = $('#change-cal-export-sidepanel');
                var filterList = self.options.calendarObj.filter || '';
                var list = '';
                if(filterList.length) {
                    filterList.split(',').forEach(function (filter) {
                        if(filter == 'maintenance_window' || filter == 'blackout_window') filter = filter + 's';
                        filter = filter == 'itil_changes' ? 'changes' : filter;
                        if(filter == 'maintenance_windows')
                            list += '<span>'+ changeCalendarData.get_change_calendar_label["change_window"] +'</span>';
                        else
                            list += '<span>'+ I18n.t('js_translations.change_windows.' + filter) +'</span>';
                    });
                }
                sidePanelElm.find('.filter-by .list').html(list); 
            });

            $("body").on('submit', '#export-filter-form', function (event) {
                event.preventDefault();
                var exportFilterForm = $('#export-filter-form'),
                    formData = exportFilterForm.serializeJSON(),
                    requestParam = Object.assign({}, self.options.calendarObj);
                requestParam.start_date = formData.start_date;
                requestParam.end_date = formData.end_date;
                if(formData.format == 'ics') {
                    requestParam.export_type = 'change';
                    $.ajax({
                        url: self.options.changeExportIcsUrl,
                        dataType: 'json',
                        type: 'POST',
                        data: requestParam,
                        success: function(data) {
                            $('#change-cal-export-sidepanel-cancel').trigger('click');
                        }
                    });
                } else {
                    var generatePdfFormElm =  $('#generate-pdf-form');
                    generatePdfFormElm.find('#start_date').val(requestParam.start_date);
                    generatePdfFormElm.find('#end_date').val(requestParam.end_date);
                    generatePdfFormElm.find('#filter').val(requestParam.filter);
                    generatePdfFormElm.find('#data_hash').val(requestParam.data_hash);
                    generatePdfFormElm.submit();
                }
            });
            
            $('body').on('click.fullCalendar', '#show-shift-delegate-form-btn', function() {
                $('.shift-delegate-form').removeClass('hide');
                $('.shift-event-details').addClass('hide');
                
                var agents = window['agents-groups'].agents.filter(function(agent) {
                    return agent.member_of.includes(self.options.shiftEventInfo.schedule.agent_group_id);
                });
                $('#agentSelectOptionOncall').select2({
                    placeholder: I18n.t('js_translations.calendar.oncall.type_search'),
                    data: agents,
                    formatResult: function (agent) {
                        return '<div title="'+agent.name+'">'+agent.name+'</div>';
                    },
                    formatSelection: function(agent) {
                        return agent.name;
                    },
                    matcher: function(term, undef, data){
                        if ($.trim(term) === '') {
                            return data;
                        }
                        if (typeof data === 'undefined' || data === 'undefined') { return null; }
                        var q = term.toLowerCase();
                        if (data.name.toLowerCase().indexOf(q) > -1) {
                            return $.extend({}, data, true);
                        }
                        return null;
                    }
                });
                $('#agentSelectOptionOncall').select2('val', self.options.shiftEventInfo.user.product_user_id);

                setDelegateShiftDateTimePickerRange(self.options.shiftEventInfo);
            });
            
            $('body').on('click.fullCalendar', '#save-delegate-btn, #delete-delegate-btn', function() {
                var eventInfo = self.options.shiftEventInfo;
                var action = $(this).data('action');
                var agent, productUserId, startDateTimeMomentObj, endDateTimeMomentObj;
                var isValidDateRange = true;

                if(action === "DESTROY") {
                    agent = eventInfo.user;
                    productUserId = agent.product_user_id;
                    startDateTimeMomentObj = moment(eventInfo.e_sb);
                    endDateTimeMomentObj = moment(eventInfo.e_eb);
                } else {
                    var startDate = moment($("#delegate-start-date").val());
                    var endDate = moment($("#delegate-end-date").val());
                    var startTime = $("#delegate-start-time").val();
                    var endTime = $("#delegate-end-time").val();
                        
                    agent = $("#agentSelectOptionOncall").select2("data");
                    productUserId = agent.id;
                    startDateTimeMomentObj = getShiftDelegateDateTime(startDate, startTime);
                    endDateTimeMomentObj = getShiftDelegateDateTime(endDate, endTime);
                    if(eventInfo.overridden || eventInfo.delegated_to) {
                        action = "UPDATE";
                    }
                    isValidDateRange = validateDateRange(eventInfo);
                }
                if(isValidDateRange) {
                    var payload = {
                        name: eventInfo.shift.name,
                        rosters: [{
                            id: eventInfo.roster_id,
                            roster_type: eventInfo.roster_type,
                            shift_event_overrides: [{
                                action: action,
                                id: action === "CREATE" ? 0 : (eventInfo.delegated_to ? eventInfo.delegated_to.id : eventInfo.id),
                                override_from: startDateTimeMomentObj.toISOString(),
                                override_to: endDateTimeMomentObj.toISOString(),
                                user: {
                                    product_user_id: productUserId,
                                    name: agent.name
                                }
                            }]
                        }]
                    };
                
                    privateApiAjax({
                        url: API_V2_PATH + "/oncall/ws/" +  eventInfo.schedule.workspace_id + "/schedules/" + eventInfo.schedule.id + "/shifts/" + eventInfo.shift.id + "/rosters/override",
                        data: ItilUtil.jsonStringifyWrapper(payload),
                        dataType: 'json',
                        type: "PUT",
                        success: function () {
                            if(action !== 'DESTROY') {
                                toastr.success(I18n.t('js_translations.calendar.oncall.shift_delegate.success_msg'));
                            }
                            $('.oncall-popup-wrapper').addClass('hide').removeAttr('data-click');
                            self.constructCalObject();
                        },
                        error: function () {
                            toastr.error(I18n.t('js_translations.common.something_went_wrong'));
                        }
                    });
                }
            });
            
            $('body').on('click.fullCalendar', '#cancel-delegate-btn', function() {
                $('.oncall-popup-wrapper').addClass('hide').removeAttr('data-click');
            });

            

            /* Removed window scroll for sticky changes
            $(window).scroll(function(e) {
                self.check_scroll_top();
            }); */

            $(window).resize(function(e) {
                setTimeout(self.resizeCalendar, 200);
                
                if ($(self.options.calDom).fullCalendar('getView').name != "month")
                    $("div.fc-popover.fc-more-popover").hide().remove();
            });
        },
        reload: function(){
            this.constructCalObject();
        },

        resizeCalendar: function(){
            if($('#global-calendar').fullCalendar('getView').name == "month"){
                var grid_container = $('.fc-day-grid-container');
                var reduceGridHeightForCab = this.options.change_window_id ? 60 : 0; //reducing height of grid container beucase of cab meeting banner
                if(!grid_container){grid_container = $('.fc-day-grid-container');}
                if(grid_container){
                    var offset = grid_container.offset();
                    if(offset){
                grid_container.height($(window).height() - grid_container.offset().top - 10 - reduceGridHeightForCab);
            }}}
            else{
                var grid_container = $('.fc-time-grid-container');
                if(!grid_container){grid_container = $('.fc-time-grid-container');}
                var offset = grid_container.offset();
                if(offset){
                    grid_container.height($(window).height() - grid_container.offset().top - 10);
                    var timeline_pos = $('.timeline').position();
                    if(timeline_pos)
                        grid_container.scrollTop(timeline_pos.top - 30);
                }
            }
        }
    }
})(window.jQuery);

function setDelegateShiftDateTimePickerRange(shiftEventInfo) {
    var minDate = moment(shiftEventInfo.shift.start_date).toString();
    var maxDate = shiftEventInfo.shift.end_date ? moment(shiftEventInfo.shift.end_date).toString() : "";

    setDatePicker(
        "delegate-start-date",
        minDate,
        maxDate,
        shiftEventInfo.e_sb,
        shiftEventInfo
    );
    setDatePicker(
        "delegate-end-date",
        minDate,
        maxDate,
        shiftEventInfo.e_eb,
        shiftEventInfo
    );

    setTimePicker("delegate-start-time", shiftEventInfo.e_sb.split('T')[1], shiftEventInfo);
    setTimePicker("delegate-end-time", shiftEventInfo.e_eb.split('T')[1], shiftEventInfo);
    
    jQuery.validator.addMethod(
        "validateDateForEventDelegate",
        function (value) {
            if (value) {
                return validateDateRange(shiftEventInfo);
            }
            return false;
        },
        ""
    );
    
    jQuery("#delegate-shift-form").validate({
        rules: {
            delegateStartDate: {
                required: true,
                validateDateForEventDelegate: true,
            },
            delegateEndDate: {
                required: true,
                validateDateForEventDelegate: true,
            },
            delegateStartTime: {
                required: true,
                validateDateForEventDelegate: true,
            },
            delegateEndTime: {
                required: true,
                validateDateForEventDelegate: true,
            },
        },
        errorPlacement: function (error, element) {
            error.insertAfter(element.next());
        },
    });
}

/**
 * Set datepicker config for shift delegate
 * @param {*} datePickerId 
 * @param {*} startDate 
 * @param {*} endDate 
 * @param {*} setDate
 * @param {*} shiftEventInfo 
 */
function setDatePicker(
    datePickerId,
    startDate,
    endDate,
    setDate,
    shiftEventInfo
    ) {
        var configObj = {
            changeMonth: true,
            changeYear: true,
            numberOfMonths: 1,
            showButtonPanel: true,
            showOn: "both",
            dateFormat: window.getDateFormat("datepicker"),
            disabled: false,
            minDate: new Date(startDate),
            onClose: function () {
                validateDateRange(shiftEventInfo);
            }
        };
        if(endDate) {
            configObj.maxDate = new Date(endDate);
        }

        jQuery("#" + datePickerId)
        .datepicker(configObj)
        .attr("placeholder", window.getDateFormat("filter_format"));
        
        jQuery("#" + datePickerId).datepicker("setDate", new Date(setDate));
}

/**
 * Set the timepicker config for shift delegate
 * @param {*} timePickerId 
 * @param {*} time 
 * @param {*} shiftEventInfo 
 */
function setTimePicker(timePickerId, time, shiftEventInfo) {
    jQuery("#" + timePickerId).timepicker({
        "step": "30",
        "timeFormat": 'h:i A',
        "forceRoundTime": true
    }).on("changeTime", function(e) {
        jQuery(this).trigger("change");
        validateDateRange(shiftEventInfo);
    });
    if(timePickerId == "delegate-start-time") {
        var currentDateTime = moment();
        var currentStartEventDate = moment(shiftEventInfo.e_sb).isBefore(currentDateTime) ? roundTimeToNextHalfHour(currentDateTime) : shiftEventInfo.e_sb;
        time = currentStartEventDate.split("T")[1];
    }
    jQuery("#" + timePickerId).timepicker("setTime", time); 
}

/**
 * Validate the date range for shift delegate
 * @returns {Boolean}
 */
function validateDateRange(shiftEventInfo) {
    var startDate = getDatepickerParseDate(jQuery("#delegate-start-date").val());
    var startTime = jQuery("#delegate-start-time").val();

    var endDate = getDatepickerParseDate(jQuery("#delegate-end-date").val());
    var endTime = jQuery("#delegate-end-time").val();

    var currentDateTime = moment();
    var eventStartDateTimeMomentObj = getShiftDelegateDateTime(startDate, startTime);
    var eventEndDateTimeMomentObj = getShiftDelegateDateTime(endDate, endTime);
    var shiftStartDateTimeMomentObj = moment(shiftEventInfo.shift.start_date);
    var shiftEndDateTimeMomentObj = shiftEventInfo.shift.end_date ? moment(shiftEventInfo.shift.end_date) : "";
    
    var errorMsg = "";

    if(!startDate || !endDate) {
        errorMsg = "js_translations.calendar.oncall.shift_delegate.errors.invalid_date";
    } else if (eventStartDateTimeMomentObj.isBefore(shiftStartDateTimeMomentObj)) {
        errorMsg = "js_translations.calendar.oncall.shift_delegate.errors.before_shift_start_time";
    } else if (eventEndDateTimeMomentObj.isAfter(shiftEndDateTimeMomentObj)) {
        errorMsg = "js_translations.calendar.oncall.shift_delegate.errors.after_shift_end_time";
    } else if (eventStartDateTimeMomentObj.isBefore(currentDateTime)) {
        errorMsg = "js_translations.calendar.oncall.shift_delegate.errors.before_current_time";
    } else if(eventStartDateTimeMomentObj.isSame(eventEndDateTimeMomentObj)) {
        errorMsg = "js_translations.calendar.oncall.shift_delegate.errors.equal_start_end_time";
    } else if(eventEndDateTimeMomentObj.isBefore(eventStartDateTimeMomentObj)) {
        errorMsg = "js_translations.calendar.oncall.shift_delegate.errors.before_end_date";
    }
    if(errorMsg) {
        jQuery("#delegate-error").removeClass("hide");
        jQuery("#delegate-error").text(I18n.t(errorMsg));
        return false;
    }
    jQuery("#delegate-error").addClass("hide");
    return true;
}

/**
 * Set the hour and minutes to the date string
 * @param {*} selectedDate 
 * @param {*} selectedTime 
 * @returns {String}
 */
function getShiftDelegateDateTime(selectedDate, selectedTime) {
    if(selectedDate) {
        var hour = moment(selectedTime, "hh:mm A").hour();
        var minute = moment(selectedTime, "hh:mm A").minute();
        return selectedDate.hour(hour).minute(minute);
    }
    return "";
}

function roundTimeToNextHalfHour(time) {
    var roundedTime = moment(time);
    var minutes = roundedTime.minutes();

    if (minutes < 30) {
        roundedTime.minutes(30).seconds(0);
    } else {
        roundedTime.add(1, "hour").startOf("hour");
    }

    return roundedTime.format("YYYY-MM-DDTHH:mm:00");
}

/**
* Parse datepicker value to date object
* @param {*} date
* @returns {date}
*/
function getDatepickerParseDate(date) {
    var dateMomObj = moment(date);
    if (dateMomObj.isValid()) {
        return dateMomObj;
    }
    return null;
}

/**
 * This method will add delegate/assigned pill based on the selected user or group selection
 * @param {*} currMode 
 * @param {*} entry 
 * @returns {String}
 */
function addShiftEventDelegationPill(currMode, entry, calView) {
    function addEventBg(className) {
        if(!moment(entry.start).isBefore(moment().startOf('day')) || calView !== 'month') {
            entry.className = entry.className + ' ' + className;
        }
    } 
    if(currMode === 'user') {
        if(entry.delegated_to) {
            entry.title = '<div class="oncall-event-pill delegated">'+I18n.t('js_translations.calendar.oncall.shift_delegate.statuses.delegated')+'</div>'+ entry.title;
            addEventBg('oncall-event-delegated-to');
        } else if(entry.overridden) {
            entry.title = '<div class="oncall-event-pill assigned">'+I18n.t('js_translations.calendar.oncall.shift_delegate.statuses.assigned')+'</div>'+ entry.title;
            addEventBg('oncall-event-assigned-to');
        }
    }
}

// Oncall calender event color based on Agent name
function getShiftTileColor(name){
	let arr = name.split('');
	let hash = 0;
	arr.forEach(function (char) {
			hash = char.charCodeAt(0) + ((hash << 5) - hash);
            hash = hash & hash;
	});
	return Math.abs(hash % 25);
}

/*
* get workspace name or object if esm is enabled and workspace is multimode
* @param {object} schedule
* @param {string} text - workspace name 
* @param {string} calendarType
* @param {boolean} isWorkspaceIntegrationRequired - true if esm is enabled and workspace is multimode else false
* @param {boolean} onlyName - returns workspace name as string if true else returns workspace object
* @return string/object
*/
function getWorkspaceDetails(schedule, text, calendarType, isWorkspaceIntegrationRequired, onlyName = false){
    let workspace;
    if(calendarType !== 'oncall_shift_events' || !isWorkspaceIntegrationRequired) return workspace;
    if(schedule.workspace_id){
        workspace = mapWorkspaceObject(schedule.workspace_id, false);
        if(workspace && workspace.name){
            workspace.name = workspace.name + ' ' + text;
        }
    }
    if(onlyName){
        return workspace ? workspace.name : '';
    }
    return workspace;
}

function getScheduleLink(schedule) {
    let url = '/a/admin/itom/oncall-schedules/' + schedule.id;
    return '/ws/' + schedule.workspace_id + url;
}

// FR Task Modal handling
function setupFRTaskModal(options, quickCloseProjects={}){
    var self = {};

    self.options = options;

    self.options.TIME_ZONE = options.timezone;
    self.options.FR_DOMAIN = options.frAccountDomain;
    self.options.COLORS = {
                        "Yet to start": "yetToStart",
                        "Work in progress": "inProgress",
                        "Completed": "completed",
                        "In progress": "inProgress"
                    };
    self.options.quickCloseProjects = quickCloseProjects;

    function genericAjaxHandler(_url, _type, _data, _headers) {
        var ajaxOpts = {
            url: _url,
            contentType: 'application/json',
            type: _type,
            data: _data,
            headers: _headers || {}
        };

        return new Promise(function(resolve, reject) {
            privateApiAjax(jQuery.extend({
                success: function (data, status, xhr) {
                    resolve(data);
                },
                error: function (err) {
                    reject(err);
                }
            }, ajaxOpts));
        });
    }

    function getOverdueDays(endDate, self){
        if(!endDate) return -1;
        var dateFormat = "YYYY-MM-DD";
        var today;
        if(window.hasUpdatedPlugins){
            today = moment().utcOffset(self.options.TIME_ZONE).format(dateFormat);
            endDate = moment(endDate).utcOffset(self.options.TIME_ZONE).format(dateFormat);
        } else {
            today = moment().zone(self.options.TIME_ZONE).format(dateFormat);
            endDate = moment(endDate).zone(self.options.TIME_ZONE).format(dateFormat);
        }
        return moment(today).diff(endDate, 'days');
    }

    function attachEvents(self){
        jQuery('.fc-event-container > .fr-item').off('click');

        jQuery(document).off('show.bs.modal', "#frentity-details").on('show.bs.modal', "#frentity-details", function (e) {
            jQuery("#frentity-details .modal-body").html('<div class="sloading loading-small loading-block"></div>');
        });

        jQuery(document).off('click.fr-item').on('click.fr-item', '.fr-item.fc-event', function (event) {
            var frentityKey = jQuery(this).data("frentity-key");
            var frentityType = jQuery(this).data("frentity-type");
            var projectKey = frentityKey.split('-')[0];
            var dateDisplayFormat = window.getDateFormat('filter_format');
            var promiseIterable = [];

            var projectsUrl = "/api/_/freshrelease/settings/fetch_projects";
            promiseIterable.push(genericAjaxHandler(projectsUrl, "GET", {exclude_user_scope: true}, {}));

            if (frentityType === "issue") {
                var issueParams = {
                    placeholder: {
                        issueId: frentityKey,
                        projectId: projectKey
                    },
                    exclude_user_scope: true
                };
                var issueUrl = "/api/_/freshrelease/settings/fetch_issue";
                promiseIterable.push(genericAjaxHandler(issueUrl, "GET", issueParams, {}));
            }

            var reOpenIcon = 'ficon-reopen-task';
            var checkMarkIcon = 'ficon-checkmark-round';

            Promise.all(promiseIterable).then(function(results){
                    var entity = {};
                    var project = _.find(results[0].body.projects, function(project){
                                    return project.key == projectKey;
                                });

                    if(frentityType == "issue" && results[1]) {
                        var issueDetails = results[1].body;
                        var issue = issueDetails.issue;
                        var issueUsers = issueDetails.users;
                        var issueProject = issueDetails.projects ? issueDetails.projects[0] : {};

                        _.find(issueUsers, function(user) {
                            if(user.id == issue.reporter_id) {
                                entity.reporterValue = user.name;
                            }
                        });

                        if(issue.owner_id != null) {
                            _.find(issueUsers, function(user) {
                                if(user.id == issue.owner_id) {
                                    entity.assigneeValue = user.name;
                                }
                            });
                        }
                        else {
                            entity.assigneeValue = "-";
                        }

                        if(!issue.start_date) {
                            entity.startDate = "-";
                        }
                        else {
                            if(window.hasUpdatedPlugins){
                                entity.startDate = moment(issue.start_date).utcOffset(self.options.TIME_ZONE).format(dateDisplayFormat);
                            } else {
                                entity.startDate = moment(issue.start_date).zone(self.options.TIME_ZONE).format(dateDisplayFormat);
                            }
                        }
                        
                        if(!issue.due_by) {
                            entity.endDate = "-";
                        } else {
                            if(window.hasUpdatedPlugins){
                                entity.endDate = moment(issue.due_by).utcOffset(self.options.TIME_ZONE).format(dateDisplayFormat);
                            } else {
                                entity.endDate = moment(issue.due_by).zone(self.options.TIME_ZONE).format(dateDisplayFormat);
                            }
                        }

                        entity.createdAt = moment(issue.created_at).format(dateDisplayFormat);
                        entity.description = issue.description ? jQuery('<div>').html(issue.description.replace(/<[^>]+>/g, '')).text() : "";
                        entity.projectName = project.name;
                        entity.issueType = issue.issue_type;
                        entity.idText = issue.title;
                        entity.priority = issue.priority ? ( issue.priority.charAt(0).toUpperCase() + issue.priority.slice(1) ) : "-";
                        entity.overdue = getOverdueDays(issue.due_by, self);
                        entity.statusCategory = issue.status_category;
                        entity.status = issue.status;
                        entity.link = self.options.fr_entity_base_url + projectKey + '/tasks/' + frentityKey;
                    }

                var roModalOptions = {
                    entity: entity,
                    showDesc: entity.description ? true : false,
                    statusClass: entity.statusCategory ? self.options.COLORS[entity.statusCategory] : "",
                    showStatus: entity.status ? true : false,
                    showOverdue: (entity.overdue >= 1 && entity.statusCategory != "Completed"),
                    showOwner: !(entity.assigneeValue == "-"),
                    entityIsIssue: (frentityType == "issue"),
                }
                if (self.options.has_v3_pm) {
                    roModalOptions.disabledTooltipText = issueProject.workflow_enabled === false ? I18n.t('js_translations.task_dashboard.fr_no_privilege_task_title') : I18n.t('js_translations.task_dashboard.fr_task_disabled_tooltip', {action: 'close'});
                    roModalOptions.adaptedTaskStatus = checkMarkIcon;
                    roModalOptions.enableQuickClose = self.options.quickCloseProjects[issueProject.id] && issueProject.workflow_enabled === false
                }

                if (frentityType == "issue") {
                    jQuery("#frentity-details .modal-body").html(HBSUtils.getTemplate('freshrelease/fr_v2_task_readonly_modal_content')(roModalOptions));
                } else {
                    jQuery("#frentity-details .modal-body").html(HBSUtils.getTemplate('freshrelease/fr_v2_entity_readonly_modal_content')(roModalOptions));
                }

            }).catch(function (error) {
                jQuery("#frentity-details .modal-body").empty();
                jQuery("#frentity-details").modal('hide');
            });

            jQuery("#frentity-details").off('click', '.task-quick-close').on('click', '.task-quick-close', function (event) {
                var context = jQuery(this);
                var quickCloseUrl = "/api/_/freshrelease/settings/quick_close";

                var params = {
                    placeholder: {
                        projectKey: projectKey,
                        issueKey: frentityKey
                    },
                };

                context.addClass('disabled');
                privateApiAjax({
                    url: quickCloseUrl,
                    data: params,
                    success: function (response) {
                        context.removeClass('disabled');
                        toastr.success(self.options.task_updated_msg);
                        context.toggleClass(reOpenIcon);
                        context.toggleClass(checkMarkIcon);
                        jQuery("#frentity-details").find('.issue-only-status-category').text(response.body.issue.status_category);
                    },
                    error: function (error) {
                        context.removeClass('disabled');
                        err_msg = JSON.parse(error.responseText).error[0].message;
                        toastr.error(err_msg);
                    }
                });
            })
        });
    }

    attachEvents(self);
}
/**
 * Function to split the a date range on day wise. From 12 AM to 12 PM.
 * @param {*} start - moment
 * @param {*} end - moment
 * 
 * @return Array
 */
function splitDayFromRange(startTime, endTime){
    var result = [];
    if(!startTime.isSame(endTime, 'day') && startTime < endTime){
        var nextStartTime =  moment(startTime.toString());
        while(!nextStartTime.isSame(endTime, 'day')) {
            var lastDayEnd = moment(nextStartTime.toString()).endOf('day').add(1, 'seconds');
            result.push([moment(nextStartTime.toString()), lastDayEnd]);
            nextStartTime = lastDayEnd;
        }
        if(nextStartTime < endTime){
            result.push([moment(nextStartTime.toString()), moment(endTime.toString())]);
        }
    } else {
        result.push([moment(startTime.toString()), moment(endTime.toString())])
    }
    return result;
} 

/** 
 * Merge overlapping numerical and Date ranges
 * Ref: npm: merge-ranges 
 */
function mergeRanges(ranges) {
	if (!(ranges && ranges.length)) {
		return [];
	}
	// Stack of final ranges
	var stack = [];
	// Sort according to start value
	ranges.sort(function(a, b) {
		return a[0] - b[0];
	});
	// Add first range to stack
	stack.push(ranges[0]);
	ranges.slice(1).forEach(function(range, i) {
		var top = stack[stack.length - 1];
		if (top[1] < range[0]) {
			// No overlap, push range onto stack
			stack.push(range);
		} else if (top[1] < range[1]) {
			// Update previous range
			top[1] = range[1];
		}
	});
	return stack;
};

/**
 * Converts a UTC instant from the API to the user's local browser time.
 * Parse as UTC, then use Moment's local mode so DST and future offset changes are
 * handled by the browser's zone data (no manual offset math).
 *
 * @param {string} event_date_time - ISO 8601 in UTC, e.g. 2026-04-08T01:00:00Z
 * @returns {Date|null}
 */
function convertToLocalTime(event_date_time) {
    if (event_date_time == null || event_date_time === '') {
        return null;
    }
    var m = moment.utc(event_date_time);
    if (!m.isValid()) {
        return null;
    }
    return m.local().toDate();
}

function changeTimeZone(date, timeZone) {
    if (typeof date === 'string') {
        return new Date(
            new Date(date).toLocaleString('en-US', {
                timeZone
            })
        );
    }
    return new Date(
        date.toLocaleString('en-US', {
            timeZone
        })
    );
}

function getTimezoneOffset(d, tz) {
    var a = d.toLocaleString('ja', {timeZone: tz}).split(/[/\s:]/);
    a[1]--;
    var t1 = Date.UTC.apply(null, a);
    var t2 = new Date(d).setMilliseconds(0);
    return (t1 - t2) / 60 / 1000;
}

function getBrowserTimezoneParts() {
    var tzName = '';
    if (typeof Intl !== 'undefined' && Intl.DateTimeFormat) {
        tzName = Intl.DateTimeFormat().resolvedOptions().timeZone || '';
    }
    tzName = tzName ? tzName.replace(/_/g, ' ') : '';
    return {
        tzName: tzName,
        utcOffset: moment().format('Z')
    };
}