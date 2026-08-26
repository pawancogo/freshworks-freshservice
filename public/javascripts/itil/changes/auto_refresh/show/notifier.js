!(function ($) {
    window.changeShowAutoRefreshNotifier = function (options) {
        this.wrapper = $("#change_show_refresh_alert");
        this.convEle = $("#change_show_refresh_alert #new_conversation_message ");
        this.updateEle = $("#change_show_refresh_alert #update_message ");
        this.options = options;
        this.utils = changeAutoRefreshUtils;
        this.autoRefreshRts = null;
    };

    changeShowAutoRefreshNotifier.prototype = {

        init: function () {
            this.initRts();
            this.bindEvents();
        },

        initRts: function () {
            this.autoRefreshRts = new changeShowAutoRefreshRts(this.options, this);
            this.autoRefreshRts.init();
        },

        showRefreshPopup: function (type, count) {
            var refreshElement = type === 'new_note' ? this.convEle : this.updateEle // else is change_update

            // Since refreshElement is always expected to have a value, there's no need to add a null check.
            this.utils.findAndAddCount(refreshElement, count);
            refreshElement.removeClass('hide');
            this.wrapper.removeClass('hide');
        },

        bindEvents: function () {
            var self = this;
            this.unBindEvents();

            this.wrapper.on('click.changeShowAREvents', function () {
                // check if we can use pjax to reload only the property page without full reload.
                self.wrapper.slideUp('fast', function () {
                    window.location.reload();
                });
            });

            $(document).on("pjax:start.changeShowAREvents", function (e) {
                self.autoRefreshRts.destroyRtsConn();
                self.unBindEvents(); // to stop executing after every pjax call, otherwise the event will be in the DOM until full refresh happens.
            });

        },

        unBindEvents: function () {
            this.wrapper.off('.changeShowAREvents');
            $(document).off('.changeShowAREvents');
        },
    };
})(window.jQuery);
