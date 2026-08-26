!(function($){
    window.ItilProbe = function(probe, translations) {
        this.probe = JSON.parse(ItilUtil.jsonStringifyWrapper(probe));
        this.translations = translations;
        this.timeFormat = current_user_time_format['fs_time_format'];
        this.reportConfiguration = this.probe.reports_configuration;
        this.selectors = {};
    }

    ItilProbe.prototype.initialize = function() {
        this.initSelectors();
        $('select').select2('destroy').select2();
        this.selectors.emailAlertToggle.toggleClass('hide', true);
        this.selectors.emailAlertReportSharingToggle.itoggle({
            checkedLabel: 'On',
            uncheckedLabel: 'Off',
        });
        this.selectors.emailAlertReportSharingToggle.prop('checked', this.probe.is_reports_enabled);
        this.selectors.emailAlertToggle.toggleClass('hide', false);
        this.initTooltip();
        this.serializeData();
        this.initTimeSelection();
        this.initReceipientSearch();
        this.toggleReportSharing();
        this.toggleScheduleWrapper();
        this.toggleScheduleFreq();
        this.toggleInActivityReport();
        this.toggleScheduleWarningMsg()
        this.toggleSubmitBtn();
        this.registerEventHandlers();
    };

    ItilProbe.prototype.initSelectors = function() {
        this.probeDetailView = $("#edit-probe-detail-view-side-pane-" + this.probe.id);
        this.selectors = {
            emailAlertReportSharingCont: this.probeDetailView.find('.report-sharing'),
            emailAlertReportSharingToggle: this.probeDetailView.find("#probe_email_alert_report_enabled"),
            emailAlertScheduleFreqToggle: this.probeDetailView.find("#probe_email_alert_scheduled_report"),
            emailAlertToggle: this.probeDetailView.find('.probe-email-alert-toggle'),
            emailAlertMsg: this.probeDetailView.find('.email-alert-info'),
            inActivityReportToggle: this.probeDetailView.find("#probe_email_alert_inactivity_report"),
            location: this.probeDetailView.find("#probe_location"),
            managedBy: this.probeDetailView.find("#probe_managed_by"),
            userFieldMapping: this.probeDetailView.find("#probe_userfield_mapping"),
            syncSummaryReport: this.probeDetailView.find("#sync_summary_report"),
            receiveInactiveReport: this.probeDetailView.find("#receive-inactive-report"),
            inActivityReportDays: this.probeDetailView.find("#inactivity-report-days"),
            recipientSearchList: this.probeDetailView.find("#recipient-search-list"),
            recipientMinReq: this.probeDetailView.find(".recipient-min-required"),
            scheduleWrapper: this.probeDetailView.find('.schedule-wrapper'),
            scheduleFreq: this.probeDetailView.find("#probe_schedule_frequency"),
            scheduleTime: this.probeDetailView.find("#schedule_time"),
            scheduleWarningMsg: this.probeDetailView.find('.schedule-warning-msg'),
            scheduleTimePeriod: this.probeDetailView.find("#schedule_time_period"),
            scheduleDay: this.probeDetailView.find("#probe_report_day"),
            submitBtn: this.probeDetailView.find("#submit-btn"),
            closeBtn: this.probeDetailView.find("#cancel-btn"),
            itamAdvancedMsg: this.probeDetailView.find("#itam_advanced_msg")
        };
    }
    
    ItilProbe.prototype.toggleReportSharing = function() {
        if ( !this.probe.is_reports_enabled && this.probe.active && this.probe.version_check ) {
            this.selectors.emailAlertMsg.text(this.translations.report_sharing_disabled_msg);
        }
        this.selectors.emailAlertMsg.toggleClass('hide', this.probe.is_reports_enabled ? true : false);
        this.selectors.emailAlertReportSharingCont.toggleClass("hide", !this.probe.is_reports_enabled);
        this.toggleSubmitBtn();
    }
    
    ItilProbe.prototype.toggleScheduleWrapper = function() {
        this.selectors.scheduleWrapper.toggleClass("hide", !this.reportConfiguration.send_scan_report.is_enabled);
    }

    ItilProbe.prototype.toggleScheduleWarningMsg = function() {
        var isPastTime = this.get24HrStr() < moment().format('HH:mm') && this.reportConfiguration.send_scan_report.reports_frequency === 'daily';
        this.selectors.scheduleWarningMsg.toggleClass('hide', !this.reportConfiguration.send_scan_report.is_enabled || !isPastTime);
    }

    ItilProbe.prototype.toggleSubmitBtn = function() {
        var recipientSearchList = this.selectors.recipientSearchList.select2('data'),
            isReportsEnabled = this.probe.is_reports_enabled ? true : false,
            inActivityReportDays = this.reportConfiguration.send_inactive_report.report_days,
            cond = (!this.reportConfiguration.send_inactive_report.is_enabled || (inActivityReportDays > 0 && inActivityReportDays <= 99));
        this.selectors.submitBtn.toggleClass('disabled', isReportsEnabled && (!recipientSearchList.length || !cond));
    }
    
    ItilProbe.prototype.toggleScheduleFreq = function() {
        if ( !this.reportConfiguration.send_scan_report.reports_frequency ) {
            this.reportConfiguration.send_scan_report.reports_frequency = 'weekly';
        }
        this.probeDetailView.find(".on-freq, .schedule-week-day").toggleClass('hide', this.reportConfiguration.send_scan_report.reports_frequency !== 'weekly');
        this.selectors.scheduleFreq.select2('val', this.reportConfiguration.send_scan_report.reports_frequency);
        this.selectors.scheduleDay.select2('val', this.reportConfiguration.send_scan_report.report_day);
        this.toggleScheduleWarningMsg();
    }
    
    ItilProbe.prototype.toggleInActivityReport = function() {
        var inActivityReportDays = this.reportConfiguration.send_inactive_report.report_days;
        if ( !inActivityReportDays ) {
            inActivityReportDays = 2;
            this.reportConfiguration.send_inactive_report.report_days = inActivityReportDays;
            this.selectors.inActivityReportDays.val(inActivityReportDays);
        }
        var cond = (!this.reportConfiguration.send_inactive_report.is_enabled || (inActivityReportDays > 0 && inActivityReportDays <= 99));
        this.probeDetailView.find('.inactivity-report-days-info').toggleClass('hide', cond);
        this.selectors.inActivityReportDays.toggleClass('has-error', !cond);
        this.selectors.inActivityReportDays.prop('disabled', !this.reportConfiguration.send_inactive_report.is_enabled);
        this.toggleSubmitBtn();
    }

    ItilProbe.prototype.registerEventHandlers = function() {
        // event handlers
        var self = this;
        self.selectors.emailAlertReportSharingToggle.off('change').on('change', function() {
            self.probe.is_reports_enabled = $(this).is(":checked");
            self.toggleReportSharing();
        });
        self.selectors.emailAlertScheduleFreqToggle.off('change').on('change', function() {
            self.reportConfiguration.send_scan_report.is_enabled = this.checked;
            self.toggleScheduleWrapper();
            self.toggleScheduleWarningMsg();
        });
        self.selectors.scheduleFreq.off('change').on('change', function() {
            var freq = $(this).val();
            self.reportConfiguration.send_scan_report.reports_frequency = freq;
            self.toggleScheduleFreq();
        });
        self.selectors.inActivityReportToggle.off('change').on('change', function() {
            self.reportConfiguration.send_inactive_report.is_enabled = $(this).is(":checked");
            self.toggleInActivityReport();
        });
        self.selectors.inActivityReportDays.off('input blur').on('input blur', function(e) {
            if ( !self.reportConfiguration.send_inactive_report.is_enabled ) { return }
            if ( e.type === 'input' ) {
                this.value = this.value.replace(/[^0-9]{2}/g, '').slice(0, 2);
                self.reportConfiguration.send_inactive_report.report_days = this.value;
            } else if ( e.type === 'blur' ) {
                self.toggleInActivityReport();
            }
        });
        self.selectors.scheduleTime.off('change').on('change', self.toggleScheduleWarningMsg.bind(this));
        self.selectors.submitBtn.off('click').on('click', self.onSubmit.bind(this));
    }
    
    ItilProbe.prototype.initTimeSelection = function() {
        var start, end, date = moment().add(1, 'hours').startOf('hour');
        if ( this.timeFormat === '12h' ) {
            this.selectors.scheduleTimePeriod.empty();
            start = 1; end = 13;
            this.selectors.scheduleTimePeriod.append("<option value='am'>" + this.translations.am + "</option>");
            this.selectors.scheduleTimePeriod.append("<option value='pm'>" + this.translations.pm + "</option>");
        } else {
            start = 0; end = 24;
        }
        this.selectors.scheduleTimePeriod.toggleClass('hide', this.timeFormat !== '12h');
        var hourList = _.range(start, end).map(function(h) { return (h < 10 ? '0' + h : h) + ':00' });
        var refreshHourList = function(sortList) {
            if ( sortList ) {
                hourList.sort(function (a, b) {
                    return a > b ? 0 : -1
                });
            }
            this.selectors.scheduleTime.empty();
            hourList.forEach(function(hour) {
                this.selectors.scheduleTime.append('<option value="'+ hour + '">' + hour +'</option>');
            }, this);
        }.bind(this);
        if ( this.timeFormat === '12h' ) {
            if ( this.reportConfiguration.send_scan_report.report_at ) {
                var currentTime = this.reportConfiguration.send_scan_report.report_at.split(' ');
                hourList.indexOf(currentTime[0]) < 0 ? hourList.push(currentTime[0]) : null;
                refreshHourList(true);
                this.selectors.scheduleTime.select2('val', currentTime[0]);
                this.selectors.scheduleTimePeriod.select2('val', currentTime[1]);
            } else {
                refreshHourList();
                this.selectors.scheduleTime.select2('val', date.format('hh:mm'));
                this.selectors.scheduleTimePeriod.select2('val', date.format('a'));
            }
        } else {
            if ( hourList.indexOf(this.reportConfiguration.send_scan_report.report_at) < 0 ) {
                hourList.push(this.reportConfiguration.send_scan_report.report_at)
                refreshHourList(true);
            } else {
                refreshHourList();
            }
            this.selectors.scheduleTime.select2('val', this.reportConfiguration.send_scan_report.report_at || date.format('HH:mm'));
        }
    }

    ItilProbe.prototype.get24HrStr = function() {
        return this.timeFormat === '12h' ? this.parseTimeStr(this.selectors.scheduleTime.val() + ' ' + this.selectors.scheduleTimePeriod.val(), '24h') : this.selectors.scheduleTime.val();
    }
    
    ItilProbe.prototype.parseTimeStr = function(timeStr, toFormat) {
        if ( !timeStr ) { return '' }
        if ( toFormat === 'zeroPadding' ) {
            var [hour, minute] = timeStr.split(':');
            hour.length === 1 && parseInt(hour) < 10 ? hour = '0' + hour : null;
            minute.length === 1 && parseInt(minute) < 10 ? minute = '0' + minute : null;
            return hour + ':' + minute;
        }
        return toFormat === '24h' ? moment(timeStr, "h:mm a").format("HH:mm") : moment(timeStr, "H:mm").format("hh:mm a");
    }
    
    ItilProbe.prototype.initReceipientSearch = function() {
        var userMap = {};
        this.probe.user_list.forEach( function(user) {
            userMap[user.id] = user;
        });
        this.selectors.recipientSearchList.select2('destroy').select2({
            minimumInputLength: 2,
            multiple: true,
            allowClear: true,
            maximumSelectionSize: 10,
            data: [],
            ajax: {
                url: "/search/autocomplete/requesters",
                dataType: 'json',
                data: function (term) {
                    return {
                        q: term,
                    };
                },
                results: function (data) {
                    var results = [];
                    jQuery.each(data.results, function(i, item){
                        results.push({id: item.id, name: item.value, email: item.email});
                    });
                    return {results: results}
                }
            },
            initSelection: function (element, callback) {
                var keys = Object.keys(userMap);
                var probeUsersIds = this.reportConfiguration.reports_user_ids.filter(function(id) {
                    return keys.includes(id.toString())
                });
                callback(probeUsersIds.map(function(user_id) {
                    return {id: user_id, name: userMap[user_id].name, email: userMap[user_id].email}
                }));
            }.bind(this),
            specialFormatting: true,
            formatResult: function(result) {
                return (
                    '<div class="probe-user-item">                  ' +
                    '   <div class="probe-user-name">${name}</div>  ' +
                    '   <div class="probe-user-email">${email}</div>' +
                    '</div>'
                ).replace('${name}', result.name).replace('${email}', result.email)
            },
            formatSelection: function(result) {
                return escape_tags(result.email);
            },
            formatNoMatches: function () { return this.translations.requester_not_found; }.bind(this),
            formatInputTooShort: function (input, min) { return I18n.t("js_translations.enter_characters", {char_count: (min - input.length)}); }
        });
        this.selectors.recipientSearchList.off('change').on('change', function() {
            var recepientLength = this.selectors.recipientSearchList.select2('data').length;
            this.selectors.recipientSearchList.toggleClass('has-error', recepientLength < 1);
            this.selectors.recipientMinReq.toggleClass('hide', recepientLength > 0);
            this.toggleSubmitBtn();
        }.bind(this));
        this.selectors.recipientSearchList.select2("val", this.reportConfiguration.reports_user_ids);
    }
    
    ItilProbe.prototype.initTooltip = function() {
        var tooltipList = [{
            selector: this.selectors.syncSummaryReport,
            text: this.translations.sync_summary_report_info
        }, {
            selector: this.selectors.receiveInactiveReport,
            text: this.translations.receive_inactive_report
        }, {
            selector: this.selectors.itamAdvancedMsg,
            text: this.translations.itam_advanced_msg
        }
        ]
        tooltipList.forEach(function(tooltip) {
            tooltip.selector.qtip({
                content: {
                    text: tooltip.text
                },
                position: {
                    my: 'top left',
                    at: 'bottom center',
                    viewport: $(window)
                },
                style: {
                    classes: 'probe-ui-tooltip'
                }
            });
        });
    }
    
    ItilProbe.prototype.serializeData = function() {
        if ( !this.reportConfiguration.send_scan_report ) { this.reportConfiguration.send_scan_report = {}; }
        if ( !this.reportConfiguration.send_inactive_report ) { this.reportConfiguration.send_inactive_report = {}; }
        if ( !this.reportConfiguration.send_error_report ) { this.reportConfiguration.send_error_report = {}; }
        this.reportConfiguration.send_scan_report.report_at = this.parseTimeStr(this.reportConfiguration.send_scan_report.report_at, 'zeroPadding');
        this.reportConfiguration.send_scan_report.report_at = this.timeFormat === '12h' ? this.parseTimeStr(this.reportConfiguration.send_scan_report.report_at, '12h') : this.reportConfiguration.send_scan_report.report_at;
        this.probe.is_reports_enabled = this.probe.active && this.probe.version_check && (
            this.reportConfiguration.send_error_report.is_enabled || this.reportConfiguration.send_scan_report.is_enabled || 
            this.reportConfiguration.send_inactive_report.is_enabled
        );
    }
    
    ItilProbe.prototype.onSubmit = function(e) {
        e.preventDefault();
        e.stopImmediatePropagation();
        var payload = {
            reports_user_ids: [],
            location_id: this.selectors.location.val(),
            managed_by: this.selectors.managedBy.val(),
        };

        if ( this.probe.is_reports_enabled ) {
            payload.reports_user_ids = this.selectors.recipientSearchList.select2('data').map(function(user) { return user.id }) || [];
            if ( !payload.reports_user_ids.length ) {
                this.selectors.recipientSearchList.toggleClass('has-error', true);
                this.selectors.recipientMinReq.toggleClass('hide', false);
                return;
            }
        }

        payload.location_id = payload.location_id ? payload.location_id : null;
        payload.managed_by = payload.managed_by ? payload.managed_by : null;

        if ( !this.probe.sccm_enabled ) {
            payload.ad_user_field_mapping_id = this.selectors.userFieldMapping.val();
        }

        // send error report
        payload.send_error_report = { is_enabled: this.probe.is_reports_enabled };

        // send inactive report
        var send_inactive_report = this.probe.is_reports_enabled && this.reportConfiguration.send_inactive_report.is_enabled;
        payload.send_inactive_report = {};
        payload.send_inactive_report.is_enabled = send_inactive_report;
        payload.send_inactive_report.report_days = send_inactive_report ? this.reportConfiguration.send_inactive_report.report_days : null;

        // send scan report
        var send_scan_report = this.probe.is_reports_enabled && this.reportConfiguration.send_scan_report.is_enabled;
        payload.send_scan_report = {};
        payload.send_scan_report.is_enabled = send_scan_report;
        payload.send_scan_report.report_at = send_scan_report ? this.get24HrStr() : null;
        payload.send_scan_report.reports_frequency = send_scan_report ? this.reportConfiguration.send_scan_report.reports_frequency : null;

        if ( this.reportConfiguration.send_scan_report.reports_frequency === 'weekly' ) {
            payload.send_scan_report.report_day = send_scan_report ? this.selectors.scheduleDay.val() : null;  
        }

        this.selectors.submitBtn.toggleClass('disabled', true);
        $.ajax({
            type: 'PUT',
            contentType : "application/json; charset=utf-8",
            data: ItilUtil.jsonStringifyWrapper({ probes_ui: payload }),
            url: '/itil/probes_ui/' + this.probe.id,
            success: function() {
                this.selectors.closeBtn.click();
                toastr.success(this.translations.updated_successfully);
                window.location.reload();
            }.bind(this),
            error: function() {
                this.selectors.submitBtn.toggleClass('disabled', false);
                toastr.error(this.translations.update_failure);
            }.bind(this)
        });
    }
})(window.jQuery);
