var changeAutoRefreshUtils = {

    oneOrMany: function (count) {
        return count > 1 ? 'data-many-msg' : 'data-one-msg';
    },

    findAndAddCount: function (element, count) {
        element.attr('data-count', count)
        var message = element.attr(this.oneOrMany(count));
        element.text(message);
    },

    hasCommonValue: function (list1, list2) {
        for (var i = 0; i < list1.length; i++) {
            if (list2.includes(list1[i])) {
                return true;
            }
        }
        return false;
    }
};
