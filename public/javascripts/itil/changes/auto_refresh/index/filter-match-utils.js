(function () {
    /**
     * Provides utils for different filter fields. All utils accepts 2 basic parameters
     *  @param {Object} filter eg: {"condition": "priority", "operator": "is_in", "ff_name": "default", "value": "1,2"}
     *  @param {Object} modelValue value of the field in change object eg change.priority = 1, modelValue is 1
     */

    window.changeAutoRefreshFilterUtils = {
        checkCreateAtFilter: function (dateFilterOptions, filter, modelValue) {
            var createdAt = new Date(modelValue);
            var createdAtFilter = filter.value;
            if (!isNaN(createdAtFilter)) { //Number of minutes since creation
                var timeElapsedSinceCreation = Date.now() - createdAt;
                var timeElapseLimit = parseInt(createdAtFilter) * 60000; // Date object compares in milli seconds, but filter value is in minutes
                if (timeElapsedSinceCreation < timeElapseLimit) {
                    return true;
                }
            } else if (createdAtFilter === "yesterday") {
                if ((createdAt < Date.today()) && (createdAt > Date.today().add({
                    days: -1
                }))) {
                    return true;
                }
            } else { // Custom and Default Date Range.
                return this.filterUtils.dateRangeFilter(createdAt, createdAtFilter, dateFilterOptions);
            }
        },
        checkDateFilter: function (dateFilterOptions, filter, modelValue) {
            var plannedDate = new Date(modelValue);
            var plannedDateFilter = filter.value;
            return this.filterUtils.dateRangeFilter(plannedDate, plannedDateFilter, dateFilterOptions);
        },
        dateRangeFilter: function (date, dateFilter, dateFilterOptions) {
            var dateFilterSplit = dateFilter.split("-");
            if (dateFilterSplit.length === 2) { //Custom date range
                var startDate = Date.parse(dateFilterSplit[0]);
                var endDate = Date.parse(dateFilterSplit[1]);
                endDate.setDate(endDate.getDate() + 1);

                return (date >= startDate && date < endDate);
            } else {
                return date > dateFilterOptions[dateFilter];
            }
        },
        checkSimpleMultiSelectFilterMatch: function (filter, modelValue) {
            var filterValue = Array.isArray(filter.value) ? filter.value.map(function (f) {
                return f.id;
            }) : filter.value.split(',');
            var modelValueId = modelValue instanceof Object ? modelValue.id : modelValue;
            return filterValue.includes(String(modelValueId));
        },
        checkChangeSingleSelectFilterMatch: function (filter, modelValue) {
            return filter.value == modelValue;
        },
        checkAgentFilterMatch: function (currentUserId, filter, modelValue) {
            var filterValue = filter.value.split(',');
            if (filterValue.includes('-1') && !modelValue) { //Unassigned option
                return true;
            } else if (filterValue.includes('0') && modelValue == currentUserId) { // me option
                return true;
            } else if (filterValue.includes(String(modelValue))) {
                return true;
            }
            return false;
        },
        checkGroupFilterMatch: function (currentUserGroupIds, filter, modelValue) {
            var filterValue = filter.value.split(',');
            if (filterValue.includes(String(modelValue))) {
                return true;
            } else if (filterValue.includes('-1') && !modelValue) { //unassigned option
                return true;
            } else if (filterValue.includes('0') && currentUserGroupIds.includes(modelValue)) { //my groups option
                return true;
            }
            return false;
        },
        checkWorkspaceFilterMatch: function (filter, modelValue) {
            if (filter.value === '1') // 1 refers to all workspaces, option. return true since, privileges already handled in checkAgentPrivilege
                return true;
            return this.filterUtils.checkChangeSingleSelectFilterMatch(filter, modelValue);
        }
    };
})();
