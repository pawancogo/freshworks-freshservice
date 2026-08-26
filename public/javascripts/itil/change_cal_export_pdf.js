!(function($) {
    this.fullCal = function(options) {
        var globals = {
            baseURL: '/itil/calendar',
            is_FR_linked: false,
            currGroup: '',
            currViewType: 'itil_tasks',
            currMode: 'user',
            calendarObj: {
                'start_date': '',
                'end_date': '',
                'agent_id': '',
                'module': 'all'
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
            all_day_cont: "#all_day_cont",
            fetch_event_call: null,
            loading_div: "<div id='load_cont'><div class='sloading loading-circle-large'></div></div>",
            // mapping for user allowed projects to quick close tasks
            quickCloseProjects: {}
        };

        this.options = $.extend({}, globals, options);
    }
    fullCal.prototype = {
        init: function() {
            this.initCalendar();
            this.attachEventHandlers();
            this.setTimeline();

            $(this.options.calDom).find(".fc-toolbar").append('<b class="pull-left p12">'+$(".fc-toolbar > .fc-right > h2").hide().text()+'</b>');

            $('.fc-toolbar .fc-button-group').after($('#fc-filter-btn'));
            $('#global-calendar .fc-view-container').append($('#calendar-filter'));

            this.check_scroll_top();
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
            var hrTime = this.getUTCCalDate(curTime, true),
                calStartTime = this.getUTCCalDate(new Date(curCalView.intervalStart)),
                calEndTime = this.getUTCCalDate(new Date(curCalView.intervalEnd));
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
        },
        getUTCCalDate: function(date, isOffSet) {
            var returnDate = new Date(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate(), date.getUTCHours(), date.getUTCMinutes(), date.getUTCSeconds());
            var extraMin = (Math.abs(this.options.currTimeZone) / 3600) % 1,
                zoneTime = this.options.currTimeZone;
            extraMin = extraMin * 60;
            if (isOffSet) {
                if (zoneTime <= 0) {
                    returnDate.setHours(returnDate.getHours() - Math.floor(Math.abs(this.options.currTimeZone) / 3600));
                    returnDate.setMinutes(returnDate.getMinutes() - extraMin)
                } else {
                    returnDate.setHours(returnDate.getHours() + Math.floor(Math.abs(this.options.currTimeZone) / 3600));
                    returnDate.setMinutes(returnDate.getMinutes() + extraMin)
                }
            }
            return returnDate;
        },
        injectEventType: function(event_data, injectVal) {
            var e_s,
                e_e,
                diff_time,
                curr_view = $(this.options.calDom).fullCalendar('getView'),
                new_event_1,
                new_event_2,
                self = this;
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
                if (entry.module_name == 'delegates' && diff_time.asMinutes() == 15)
                    entry.typeName += ' min_event';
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
            var date_format = jQuery('html').data('dateFormat') || 'non_us';
            return this.options.calendarDateFormats[date_format][module];
        },

        getScrollTime: function() {
            var scrlDt = this.getUTCCalDate(new Date(), true);
            var scrollTime = moment(scrlDt).format("HH:mm:ss");
            return scrollTime;
        },
        initCalendar: function() {
            var self = this;
            $(self.options.calDom).fullCalendar({
                slotDuration: '00:30:00',
                defaultView: calendarViewType,
                now: self.getUTCCalDate(new Date(self.options.eventData.startDate), true),
                weekMode: "variable",
                lazyFetching: false,
                allDayText: "All-Day",
                scrollTime: self.getScrollTime(),
                calendarType: 'change-calendar',
                smallTimeFormat: current_user_time_format['moment'],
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
                        eventLimit: 5
                    }
                },
            eventSources: [ // using this, as we have multiple data sources
            {
                events: function(start, end, timezone, callback) {
                    var events = [];
                    if(self.options.currViewType == 'itil_changes'){
                        eventSuccessCallback(self.options.eventData.events);
                    }

                    function eventSuccessCallback(data){
                        events = self.constructData(data);
                        callback(events);
                        self.check_scroll_top();

                        if(!self.options.is_FR_linked)
                            $("#load_cont").hide();
                    }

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

                    element.find('.fc-content').addClass(iconClassName);
                    element.addClass(event.typeName).addClass(self.options.priority_map[event.priorityCls]);

                    if(event.typeName == "change_window"){
                        element.addClass(event.window_type);
                    }

                    if (event.module_name != 'delegates'){
                        var url = (event.module_name === 'projects') ? ('/projects/' + event.module_display_id + '/tasks/' + event.task_id) : (self.options.taskURLPre + event.task_id + self.options.taskURLPost);
                        var href = self.options.origin;
                        if(event.typeName == 'itil_tasks'){
                            href = url;
                        }
                        else if(event.typeName == 'itil_changes'){
                            href = href + self.options.href_attr[event.typeName] + event.id;
                        }
                        else if(event.typeName == 'change_window'){
                            href = href + self.options.href_attr[event.typeName][event.window_type] + event.id;
                        }
                        element.attr('href', href);
                    }

                    if (!event.edit_permission) {
                        element.attr({
                            'data-template-footer': '',
                        })
                    }
                }
            });
        },
        check_scroll_top: function(_scroll) {
        },

        attachEventHandlers: function() {
            var self = this;
            $('body').off('.fullCalendar');

        },
    }
})(window.jQuery);