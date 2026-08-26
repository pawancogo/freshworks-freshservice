!(function ($) {
    // Constants
    // since it is scoped, not mentioned as 'change detail notification types'
    var NOTIFICATION_TYPES = {
        changeUpdate: 'change_update',
        itilNoteCreate: 'itil_note_create',
        itilNoteUpdate: 'itil_note_update',
        itilNoteDestroy: 'itil_note_destroy',
        taskCreate: 'task_create',
        taskUpdate: 'task_update'
    }
    var CALLBACK_OPT_TYPE = 0; // we don't need channel join and channel left notifications in change auto refresh.

// Ignored attributes for redundant count.
    var IGNORE_ATTR = ['updated_at', 'priority_name', 'impact_name', 'risk_name', 'status_name', 'change_type_name',
        'state_flow_id', 'owner_name', 'group_name', 'group_workspace_id', 'requester_name', 'department_name', 'planning_section', 'custom_fields',
        'assets', 'services'];

    window.changeShowAutoRefreshRts = function (options, notifier) {
        this.rtsConfig = options.rtsConfig;
        this.userId = options.rtsConfig.userId;
        this.channelNames = options.channelNames;
        this.rtsInstance = null;
        this.updateCount = 0;
        this.convCount = 0;
        this.notifier = notifier;
        this.msgPopupElement = $("#change_detail_refresh_alert #update_message");
        this.rtsUtils = changeAutoRefreshRtsUtils;
        this.debug = window.location.search.indexOf("debug=true") !== -1;
    };

    changeShowAutoRefreshRts.prototype = {

        init: function () {
            this.rtsInstance = this.rtsUtils.createRtsInstance(this, this.rtsConfig, this.onConnectCallback);
        },

        onConnectCallback: function () {
            this.subscribeUpdateChannel();
        },

        subscribeUpdateChannel: function () {
            // no need to handle multiple channel, since in details page always there will be only one channel.
            this.rtsInstance.subscribeSocket(this.channelNames[0], this.subscriptionCallback, {
                opt: CALLBACK_OPT_TYPE,
                messageHandler: this.autoRefreshMessageHandler.bind(this)
            });
        },

        subscriptionCallback: function (err) {
            if (this.debug && err) this.rtsUtils.logError(err);
            // Implement re fetch after connect.
        },

        autoRefreshMessageHandler: function (message) {
            var payload = JSON.parse(JSON.parse(message.msg).payload);
            var data = JSON.parse(payload.extra);
            var modelChanges = JSON.parse(data.model_changes);
            var notificationType = payload.notification_type; // Notification Type can be Change Update, notes create/update.

            // not to show same user's updates.
            if (this.userId === data.actor_id)
                return


            if (notificationType === NOTIFICATION_TYPES.changeUpdate) {
                this.updateCount += this.findChangeUpdatesCount(modelChanges);
            } else if (notificationType === NOTIFICATION_TYPES.itilNoteCreate) {
                // not feasible to receive multiple note events at once.
                this.convCount++;
            } else if ([NOTIFICATION_TYPES.itilNoteUpdate, NOTIFICATION_TYPES.itilNoteDestroy].includes(notificationType)) {
                this.updateCount++;
            } else if ([NOTIFICATION_TYPES.taskCreate, NOTIFICATION_TYPES.taskUpdate].includes(notificationType)) {
                // We don't need to consider the "modelChanges" individually since it represents an association.
                // For all updates combined, we display them as a single update.
                this.updateCount++;
            }

            if (notificationType === NOTIFICATION_TYPES.itilNoteCreate) {
                if (this.convCount > 0)
                    this.notifier.showRefreshPopup('new_note', this.convCount);
            } else {
                if (this.updateCount > 0)
                    this.notifier.showRefreshPopup('update', this.updateCount);
            }
        },

        // here change update refers to change object updates count.
        findChangeUpdatesCount: function (modelChanges) {
            var count = this.getPlanningFieldUpdatesCount(modelChanges) + this.getCustomFieldUpdatesCount(modelChanges) + this.getAssetAndServicesCount(modelChanges);

            // delete, incident and ticket association, project, project tasks, problem, release association cases are also handled.
            var defaultFieldChanges = Object.keys(modelChanges).filter(function (item) {
                // Exclude redundant attrs and updated_at. planning_section and custom_fields are ignored as they have already been computed separately above.
                return IGNORE_ATTR.indexOf(item) === -1;
            });

            count += defaultFieldChanges.length;
            return count;
        },

        getPlanningFieldUpdatesCount: function (modelChanges) {
            var planningFieldChanges = modelChanges.planning_section;
            return planningFieldChanges ? Object.keys(planningFieldChanges).length : 0
        },

        // multiple or single assets/services can be associated/dissociated in single transaction through API or through UI.
        getAssetAndServicesCount: function (modelChanges) {
            var assetServiceCount = 0;
            ['assets', 'services'].forEach(function (key) {
                var updates = modelChanges[key];
                if (updates) {
                    ['added', 'removed'].forEach(function (action) {
                        if (updates[action]) {
                            assetServiceCount += typeof (updates[action]) === 'object' ? 1 : updates[action].length
                        }
                    });
                }
            });
            return assetServiceCount;
        },

        getCustomFieldUpdatesCount: function (modelChanges) {
            var customFieldChanges = modelChanges.custom_fields;
            return customFieldChanges ? customFieldChanges.length : 0
        },

        destroyRtsConn: function () {
            this.rtsInstance.close();
        }
    };
})(window.jQuery);
