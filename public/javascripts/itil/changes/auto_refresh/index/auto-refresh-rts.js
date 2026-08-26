!(function ($) {
    var CALLBACK_OPT_TYPE = 0; // we don't need channel join and channel left notifications in change auto refresh.
    var ASSOCIATION_EVENTS = ['itil_note_create', 'itil_note_update', 'itil_note_delete', 'task_create', 'task_update'];
    var ASSOCIATION_IN_CHANGE_UPDATE_EVENT = ['assets', 'services', 'attached', 'freshrelease_properties'];
    var CHANGE_NOTIFICATION_TYPES = {
        changeCreated: 'change_create',
        changeUpdated: 'change_update', // there's no delete event, so handling it in change_update case.
        associationEvents: ASSOCIATION_EVENTS
    };
    var CHANGE_SIMPLE_MULTI_SELECT_FILTERS = ['impact', 'risk', 'status', 'priority', 'approval_status', 'change_type', 'department_id', 'requester_id', 'itil_change_cust_fields.string', 'itil_change_additional_data.lf_', 'itil_change_additional_data.gf_lf_', 'itil_change_additional_data.gf_string_'];
    var CHANGE_SINGLE_SELECT_FILTERS = ['category', 'sub_category', 'item_category', 'change_window_id'];
    var CATEGORY_FIELD_NAMES = ['category', 'sub_category', 'item_category'];
    var DATE_TYPE_FIELD_NAMES = ['planned_end_date', 'planned_start_date', 'itil_change_cust_fields.datetime', 'itil_change_additional_data.gf_datetime_01'];
    window.changeIndexAutoRefreshRts = function (options, notifier) {
        this.rtsConfig = options.rtsConfig;
        this.userId = options.rtsConfig.userId;
        this.channelNames = options.channelNames;
        this.userPrivileges = options.userPrivileges
        this.groupIds = this.userPrivileges.groups // Used for filter matching and privilege checking.
        this.rtsInstance = null;
        this.notifier = notifier;
        this.rtsUtils = changeAutoRefreshRtsUtils;
        this.filterUtils = changeAutoRefreshFilterUtils;
        this.updatedChanges = []; // Track id of changes updated since load of page
        this.createdChanges = []; // Track id of changes created since load of page
        this.debug = window.location.search.indexOf("debug=true") !== -1;
    };
    changeIndexAutoRefreshRts.prototype = {
        init: function () {
            this.rtsInstance = this.rtsUtils.createRtsInstance(this, this.rtsConfig, this.onConnectCallback);
        },
        onConnectCallback: function () {
            this.subscribeChannels();
        },
        subscribeChannels: function () {
            var self = this;
            this.channelNames.forEach(function (channelName) {
                self.rtsInstance.subscribeSocket(channelName, self.subscriptionCallback.bind(self), {
                    opt: CALLBACK_OPT_TYPE,
                    messageHandler: self.onMessageReceived.bind(self)
                });
            });
        },
        subscriptionCallback: function (err) {
            if (this.debug && err) this.rtsUtils.logError(err);
        },
        onMessageReceived: function (data) {
            var payload = this.parseNotification(data);
            var changeId = payload.extra.model_properties.human_display_id;
            var presentInCurrentView = this.checkInCurrentView(payload);

            // If notification is already being shown for the change
            if (this.updatedChanges.includes(changeId) || this.createdChanges.includes(changeId)) {
                return false;
            }

            if (!Object.keys(payload.extra.model_changes).length) // to ignore dummy updates.
                return false;

            // If change has been deleted but is not displayed in current view
            if (!presentInCurrentView && payload.extra.model_properties.deleted) {
                return false;
            }

            //Show row wise refresh icon if change is present in current view
            if (presentInCurrentView) {
                this.notifier.showRefreshIcon(changeId);
            }

            var hasOnlyChangeUpdate = this.hasChangeModelUpdate(payload)

            //Update and display refresh notification on page
            if ((hasOnlyChangeUpdate && presentInCurrentView) || (hasOnlyChangeUpdate && this.checkNotificationApplicable(payload))) {
                var notificationType = CHANGE_NOTIFICATION_TYPES.changeCreated === payload.notification_type ? 'create' : 'update';
                this.updateChangesTracker(changeId, notificationType);
                if (notificationType === 'update') {
                    this.notifier.showRefreshPopup(notificationType, this.updatedChanges.length);
                } else {
                    this.notifier.showRefreshPopup(notificationType, this.createdChanges.length);
                }
            }
        },
        hasChangeModelUpdate: function (payload) {
            // return true if non association model changes are there. Discard changes to association or changes to notes
            if (CHANGE_NOTIFICATION_TYPES.associationEvents.includes(payload.notification_type)) {
                return false;
            } else {
                return Object.keys(payload.extra.model_changes).some(function (model_change) {
                    return ASSOCIATION_IN_CHANGE_UPDATE_EVENT.indexOf(model_change) === -1; // if another event present other than association payload. 
                });
            }
        },
        destroyRtsConn: function () {
            this.rtsInstance.close();
        },
        resetTracker: function () {
            this.createdChanges = [];
            this.updatedChanges = [];
        },
        parseNotification: function (data) {
            try {
                var datamsg = JSON.parse(data.msg);
                var payload = JSON.parse(datamsg.payload);
                payload.extra = JSON.parse(payload.extra);
                payload.extra.model_properties = JSON.parse(payload.extra.model_properties);
                payload.extra.model_changes = JSON.parse(payload.extra.model_changes);
                return payload;
            } catch (err) {
                console.warn('Error while parsing notification', err);
            }
        },
        checkNotificationApplicable: function (payload) {
            return this.checkAgentPrivilege(payload) && this.matchAllFilters(payload);
        },
        updateChangesTracker: function (changeId, notificationType) {
            if (notificationType === 'update') {
                this.updatedChanges.push(changeId);
            } else {
                this.createdChanges.push(changeId);
            }
        },

        checkAgentPrivilege: function (payload) {
            var scope = this.userPrivileges.scope;
            var wsId = payload.extra.model_properties.workspace_id;
            if (scope.all && scope.all.ws.includes(wsId)) {
                return true;
            } else if (scope.group && scope.group.ws.includes(wsId)) {
                return this.checkGroupPrivilege(payload);
            } else if (scope.assigned && scope.assigned.ws.includes(wsId)) {
                return this.checkAssignedPrivilege(payload);
            }
            return false;
        },

        checkGroupPrivilege: function (payload) {
            var groupId = payload.extra.model_properties.group_id;
            var groupIdModelChanges = payload.extra.model_changes.group_id;
            if (groupId && this.groupIds.includes(groupId)) {
                return true;
            } else if (groupIdModelChanges && this.utils.hasCommonValue(groupIdModelChanges, this.groupIds)) {
                return true;
            }
            return this.checkAssignedPrivilege(payload) || this.checkRequesterPrivilege(payload);
        },

        checkAssignedPrivilege: function (payload) {
            var ownerId = payload.extra.model_properties.owner_id;
            var ownerIdModelChanges = payload.extra.model_changes.owner_id;
            return !!(ownerId && ownerId === this.userId || (ownerIdModelChanges && ownerIdModelChanges.includes(parseInt(this.userId))));
        },

        checkRequesterPrivilege: function (payload) {
            var requesterId = payload.extra.model_properties.requester_id;
            var modelChangedRequesterId = payload.extra.model_changes.requester_id;
            return !!(requesterId && requesterId === this.userId || (modelChangedRequesterId && modelChangedRequesterId.includes(this.userId)));
        },

        checkFilterMatch: function (filter, notificationData, filterCheckerFunction) {
            /**
             * @param {Object} filter eg: {"condition": "priority", "operator": "is_in", "ff_name": "default", "value": "1,2"}
             * @param {Object} notificationData details of change sent in notification
             * @return {Boolean} if CASE1 or CASE2 is satisfied
             * It determines if change currently matches the filter conditon(priority is low, medium). eg priority of change is low
             */
            var isFilterFieldDefault = filter.ff_name === 'default' || CATEGORY_FIELD_NAMES.indexOf(filter.ff_name) !== -1;
            var currentModelValue;
            if (isFilterFieldDefault) {
                currentModelValue = notificationData.model_properties[filter.condition];
            } else {
                var customField = notificationData.model_properties.custom_fields.find(function (field) {
                    return field.name === filter.ff_name;
                });
                currentModelValue = customField.value;
            }
            return filterCheckerFunction(filter, currentModelValue);
        },
        checkInCurrentView: function (payload) {
            var properties = payload.extra.model_properties;
            var changes = window.ticketTableView.tableView.getData();
            return changes.some(function (change) {
                return change.display_id === properties.display_id;
            });
        },
        matchAllFilters: function (payload) {
            var filterOptions = JSON.parse($(this.notifier.filterHashEle).val());
            var notificationData = payload.extra;

            for (var filterIdx = 0; filterIdx < filterOptions.length; filterIdx++) {
                var filter = filterOptions[filterIdx];
                var isFilterMatched = true;
                var filterCheckCallback;

                if (filter.condition === 'created_at') {
                    filterCheckCallback = this.filterUtils.checkCreateAtFilter.bind(this, this.notifier.dateFilterOptions);
                } else if (this.isFilterTypeMatching(filter.condition, DATE_TYPE_FIELD_NAMES)) {
                    filterCheckCallback = this.filterUtils.checkDateFilter.bind(this, this.notifier.dateFilterOptions);
                } else if (this.isFilterTypeMatching(filter.condition, CHANGE_SIMPLE_MULTI_SELECT_FILTERS)) {
                    filterCheckCallback = this.filterUtils.checkSimpleMultiSelectFilterMatch;
                } else if (CHANGE_SINGLE_SELECT_FILTERS.includes(filter.condition)) {
                    filterCheckCallback = this.filterUtils.checkChangeSingleSelectFilterMatch;
                } else if (filter.condition === 'owner_id') {
                    filterCheckCallback = this.filterUtils.checkAgentFilterMatch.bind(this, this.userId);
                } else if (filter.condition === 'group_id') {
                    filterCheckCallback = this.filterUtils.checkGroupFilterMatch.bind(this, this.groupIds);
                } else if (filter.condition === 'workspace_id') {
                    filterCheckCallback = this.filterUtils.checkWorkspaceFilterMatch.bind(this);
                }

                if (filterCheckCallback)
                    isFilterMatched = this.checkFilterMatch(filter, notificationData, filterCheckCallback);

                if (!isFilterMatched)
                    return false;
            }

            return true;
        },
        isFilterTypeMatching: function (condition, fieldNames) {
           return fieldNames.some(function (name) {
                return condition.indexOf(name) === 0;
            });
        }
    };
})(window.jQuery);
