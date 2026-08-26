!(function ($) {
    window.changeIndexAutoRefreshNotifier = function (options, dateFilterOptions) {
        this.wrapper = $('#change_index_refresh_alert');
        this.newChangeEle = $('#change_index_refresh_alert #new_change_message');
        this.updatedChangeEle = $('#change_index_refresh_alert #update_change_message');
        this.options = options;
        this.utils = changeAutoRefreshUtils;
        this.autoRefreshRts = null;
        this.filterFormEle = $('#FilterOptions');
        this.filterHashEle = '#FilterOptions input[name=data_hash]'; // notifier gets initiated before the filter appends data hash.
        this.dateFilterOptions = dateFilterOptions;
    };

    changeIndexAutoRefreshNotifier.prototype = {
        init: function () {
            this.initRts();
            this.bindEvents();
        },
        initRts: function () {
            this.autoRefreshRts = new changeIndexAutoRefreshRts(this.options, this);
            this.autoRefreshRts.init();
        },
        showRefreshIcon: function (displayId) {
            var changeId = displayId.split('-')[1];
            $('[data-ticket=' + changeId + '] .auto_refresh_cont').addClass('ficon-reload-counter');
        },
        showRefreshPopup: function (type, count) {
            var targetEle = type === 'update' ? this.updatedChangeEle : this.newChangeEle;
            this.utils.findAndAddCount(targetEle, count);
            targetEle.removeClass('hide');
            this.wrapper.show(); // slideUp event triggers hide() that adds inline style, so show() will do the opposite for the same.
        },
        hideRefreshPopup: function () {
            this.utils.findAndAddCount(this.updatedChangeEle, 0);
            this.utils.findAndAddCount(this.newChangeEle, 0);
            this.updatedChangeEle.addClass('hide');
            this.newChangeEle.addClass('hide');
            this.wrapper.hide(); // following the same as slideUp()
        },
        bindEvents: function () {
            var self = this;
            this.unbindEvents();
            this.wrapper.on('click.changeIndexAREvents', function () {
                self.wrapper.slideUp('fast', function () {
                    window.ticketTableView.init(); // this refers to change list table view.
                    self.autoRefreshRts.resetTracker();
                    self.hideRefreshPopup();
                });
            });
            $(document).on("pjax:start.changeIndexAREvents", function () {
                self.autoRefreshRts.destroyRtsConn();
                self.unbindEvents();
            });
            this.filterFormEle.on('change.changeIndexArEvents', function () {
                self.autoRefreshRts.resetTracker();
                self.hideRefreshPopup();
            });
        },
        unbindEvents: function () {
            this.wrapper.off('.changeIndexAREvents');
            $(document).off('.changeIndexAREvents');
            this.filterFormEle.off('.changeIndexArEvents');
        }
    };
})(window.jQuery);
