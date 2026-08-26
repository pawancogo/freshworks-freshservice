window.onCallTickets = function() {
    var options = null;
    var MAX_RESPONDERS_GROUP = 5;
    var ERROR_BANNER_STATUSES = [13, 17, 15, 1];
    var groups = {}, dropDownGroups = {}, agents = {};
    var groupNotifications = [], ticketNotifications = [];
    var incidentNotifications = null;
    var apiUrl = {
        fetchResponders: function(id, workspaceId, esmEnabled) {
            // add /ws/:id path if esm enabled and workspaceId exists
            var wsURI = (esmEnabled && workspaceId) ? '/ws/' + workspaceId : '';
            return API_V2_PATH + '/oncall' + wsURI + '/incident-notifications?incident_display_id=' + id;
        },
        addResponders: function(id) {
            return API_V2_PATH + '/tickets/' + (+(id|| 0)) + '/oncall-responders';
        }
    };
    var BANNER_TEXT_MAP = {
        15: I18n.t('js_translations.tickets_oncall.banner.escalated'),
        13: I18n.t('js_translations.tickets_oncall.banner.notification_disabled'),
        17: I18n.t('js_translations.tickets_oncall.banner.no_schedules'),
        1: I18n.t('js_translations.tickets_oncall.banner.pending')
    };
    var STATUS_MAP = {
        0: {name: '', classes: 'ficon-circle-check acknowledged'},
        1: {name: I18n.t('js_translations.tickets_oncall.status.pending'), classes: 'ficon-contract-history pending'},
        16: {name: I18n.t('js_translations.tickets_oncall.status.notification_triggered'), classes: 'ficon-circle-check notification-triggered'},
        2: {name: I18n.t('js_translations.tickets_oncall.status.acknowledged'), classes: 'ficon-circle-check acknowledged'},
        4: {name: I18n.t('js_translations.tickets_oncall.status.resolved'), classes: 'ficon-circle-check resolved'},
        6: {name: I18n.t('js_translations.tickets_oncall.status.escalated'), classes: 'ficon-arrow-up-2 escalated'},
        13: {name: I18n.t('js_translations.tickets_oncall.status.notification_not_triggered'), classes: 'ficon-disable stopped'},
        17: {name: I18n.t('js_translations.tickets_oncall.status.notification_not_triggered'), classes: 'ficon-disable stopped'},
        14: {name: I18n.t('js_translations.tickets_oncall.status.unacknowledged'), classes: 'ficon-circle-cross unacknowledged'},
        15: {name: I18n.t('js_translations.tickets_oncall.status.stopped'), classes: 'ficon-disable stopped'}
    };

    function init(opts = {}) {
        options = opts;
        groups = options.groups && JSON.parse(ItilUtil.unEscapeSpecialChars(options.groups));
        agents = options.agents && JSON.parse(ItilUtil.unEscapeSpecialChars(options.agents));
        _setDropdownGroups();
        if(options.isOncall) {
            _fetchResponders();
        }
        else {
            renderAssignedGroupPane(options.groupId);
        }
        _setGroupSelectOption(options.disableDropdown);
        _addEventListeners();
        
    }

    function _setDropdownGroups() {
        dropDownGroups = {};
        Object.keys(groups).forEach(function(key) {
            /**
             * add to dropdowngroups if
             * 1. group has ocs id
             * 2. group key is not equal to options group id
             * 3. esm is disabled or (esm is enabled and group's workspace id is equal to options workspace id)
             */
             if(groups[key].ocs && key != options.groupId && ((!options.isESMEnabled) || groups[key].ws == options.workspaceId)) {
                dropDownGroups[key] = groups[key];
            }
        });
    }

    function renderAssignedGroupPane() {
        if(groups[options.groupId] && groups[options.groupId].ocs) {
            _renderOncallDetails([{
                shifts: [],
                status: {'id': 0, 'name': ''},
                group_id: options.groupId,
                acknowledgedAt: options.ackAt,
                acknowledgedBy: options.ackBy
            }], true);
        }
        else {
            _renderAssignedToNonOncallPane();
        }
    }

    function _setDateFormat(dateString) {
        if(!dateString) {
            return '--';
        }
        var dateFormat = jQuery('html').data('dateFormat'), timeFormat, dateFormatted;
        dateFormatted = DATE_FORMATS[dateFormat]['moment_date_with_week'];
        if(window.current_user_time_format) {
            timeFormat = window.current_user_time_format.fs_time_format === '12h' ? 'h:mm A' : 'H:mm';
            dateFormatted += ', '+ timeFormat;
        }
        if(window.hasUpdatedPlugins){
            return moment(dateString).utcOffset(options.zone).format(dateFormatted);
        }
        return moment(dateString).zone(options.zone).format(dateFormatted);
    }

    function _fetchResponders(groupId, agentId, ackAt, ackBy) {
        if(groupId !== undefined) {
            options.groupId = groupId;
            _setDropdownGroups();
            _setGroupSelectOption();
        }
        if(ackAt && ackBy) {
            options.ackAt = ackAt;
            options.ackBy = ackBy;
        }
        options.agentId = (agentId !== undefined) ? agentId : options.agentId;
        privateApiAjax({
            url: apiUrl.fetchResponders(options.incidentId, options.workspaceId, options.isESMEnabled),
            success: function(result) {
              //OCS will send success response for the api even if responder groups are not present.
              //Added additional check to handle empty response.
              if(result) {
                incidentNotifications = result.incident_notifications;
                groupNotifications = [], ticketNotifications = [];
                incidentNotifications.group_notifications.forEach(function(notification) {
                        (notification.responder_group)
                            ? groupNotifications.push(notification)
                            : ticketNotifications.push(notification);
                });
                incidentNotifications.group_notifications.forEach(function(notification) {
                    if(dropDownGroups[notification.group_id]) {
                        delete dropDownGroups[notification.group_id];
                    }
                });
                _setGroupSelectOption(options.disableDropdown || groupNotifications.length >= MAX_RESPONDERS_GROUP);
                if(ticketNotifications.length) {
                    _renderOncallDetails(ticketNotifications, true);
                }
                else {
                    renderAssignedGroupPane(options.groupId);
                }
                _renderOncallDetails(groupNotifications);
              } else {
                renderAssignedGroupPane(options.groupId);
              }
            },
            error: function() {
                ItilUtil.showToastr(I18n.t('js_translations.common.something_went_wrong'), 'error');
            }
        });
    }

    function _renderAssignedToNonOncallPane() {
        var group = groups[options.groupId];
        jQuery('#assigned-container').html(
            HBSUtils.getTemplate('tickets/oncall/assigned-group-container')(
                {
                    oncall: {
                        assignedTo: agents[options.agentId] || '--',
                        assignedGroup: group ? group.name : '--',
                        isGroupAssigned: group && !(group.ocs)
                    }
                }
            )
        );
    }

    function _renderOncallDetails(notifications, isOncall) {
        var shifts, shiftNames, notificationItems = [];
        var status = null;
        var bannerTextFn = function(statusCode, allowChange) {
            if(statusCode.id === 17 && allowChange) {
                // Special Case: When agent is already assigned along with OCS group
                return options.agentId ? I18n.t('js_translations.tickets_oncall.banner.agent_assigned') : BANNER_TEXT_MAP[statusCode.id];
            }
            return BANNER_TEXT_MAP[statusCode.id];
        }
        notifications.forEach(function(notification) {
            shifts = notification.shifts;
            shiftNames = shifts.length ? shifts.map(function(shift) {
                return shift.name
            }).join(', ') : '--';
            status = notification.status;
            notificationItems.push({
                statusClass: STATUS_MAP[status.id].classes,
                statusCode: status.id,
                assignedTo: agents[options.agentId] || '--',
                status: STATUS_MAP[status.id].name,
                assignedGroup: groups[notification.group_id] ? groups[notification.group_id].name : '--',
                updatedAt: _setDateFormat(notification.updatedAt),
                isOncall: !!isOncall,
                acknowledgedAt: _setDateFormat(notification.acknowledgedAt),
                acknowledgedBy: agents[notification.acknowledgedBy] || '--',
                shiftName: shiftNames,
                isBanner: (ERROR_BANNER_STATUSES.indexOf(status.id) >= 0),
                bannerText: bannerTextFn(status, isOncall)
            });        
        });
        jQuery(isOncall ? '#assigned-container' : '#group-container').html(
            HBSUtils.getTemplate('tickets/oncall/oncall-info')(
                {
                    oncalls: notificationItems
                }
            )
        );
    }

    function _setGroupSelectOption(disabled) {
        var $groupSelectOptionOncall = jQuery('#groupSelectOption');
        var data = [];
        Object.keys(dropDownGroups).forEach(function(key) {
            data.push({
                id: key,
                text: dropDownGroups[key].name
            })
        });
        $groupSelectOptionOncall.select2({
            data: data,
            placeholder: I18n.t('js_translations.tickets_oncall.add_responders'),
            multiple: true
        });
        $groupSelectOptionOncall.select2('enable', !disabled);
        $groupSelectOptionOncall.parent().find('.ficon-add-white').toggleClass('disabled', disabled);
    }

    function _addEventListeners() {
        var onCallContainer = jQuery('#oncall-container');

        onCallContainer.off('.oncalltab').on('click.oncalltab', '#add-responders', function() {
            var values = jQuery('#groupSelectOption').select2('val');
            if(values.length) {
                values = values.map(function(value) {
                    return Number(value);
                });
                privateApiAjax({
                    url: apiUrl.addResponders(options.incidentId),
                    type: 'POST',
                    data: ItilUtil.jsonStringifyWrapper({
                        group_ids: values
                    }),
                    success: function() {
                        jQuery('.oncall-sidepane').removeClass('hide');
                        jQuery('#oncall_ack_info').removeClass('hide');
                        setTimeout(function() {
                            _fetchResponders();
                            jQuery('#groupSelectOption').val(null).trigger('change');
                        }, 1000);
                        getOncallAccountMeta(true, !options.ackBy);
                    },
                    error: function() {  
                        ItilUtil.showToastr(I18n.t('js_translations.common.something_went_wrong'), 'error');
                    }
                });
            }
        });

        onCallContainer.on('change.oncalltab', '#groupSelectOption', function() {
            var values = jQuery(this).select2('val');
            var parentEle = jQuery(this).parent();
            var responderBtn = jQuery('#add-responders');
            var hasMoreResponderGroups = (groupNotifications.length + values.length) > 5;
            parentEle.find('.ficon-add-white').toggleClass('icon-hide', values.length > 0);
            parentEle.find('.select2-input').toggleClass('padding-hide', values.length > 0);
            parentEle.find('.select2-choices').toggleClass('error', hasMoreResponderGroups);
            parentEle.find('.limit-error').toggleClass('hide', !hasMoreResponderGroups);
            (hasMoreResponderGroups || values.length <= 0) ? responderBtn.attr('disabled', true) : responderBtn.removeAttr('disabled');
        });
    }

    return {
        init: init,
        renderAssignedGroupPane: renderAssignedGroupPane,
        fetchResponders: _fetchResponders
    }

}