import { attribute, clickable, hasClass, text, collection, create, isPresent, property } from 'ember-cli-page-object';

export default create({
  capacityHeader: isPresent('[data-test-id="wlm-capacity-header"]'),
  todayTrigger: isPresent('[data-test-id="wlm-capacity-header-today"]'),
  effortSwitcherDropdown: isPresent('.effort-switcher-dropdown'),
  effortSwitcherTriggerPresence: isPresent('[data-test-id="wlm-capacity-header-effort-switcher-trigger"]'),
  itemAssignedPresence: isPresent('[data-test-id="wlm-capacity-header-effort-option-item_assigned"]'),
  effortSwitcher: isPresent('[data-test-id="wlm-capacity-header-effort-switcher"]'),
  unassignedTrigger: isPresent('[data-test-id="wlm-capacity-header-unassigned"]'),
  capacityLegend: isPresent('[data-test-id="wlm-capacity-header-legend-info"]'),
  effortSwitcherHourOption: isPresent('[data-test-id="wlm-capacity-header-effort-option-hour"]'),
  effortSwitcherPercentOption: isPresent('[data-test-id="wlm-capacity-header-effort-option-percent"]'),
  capacityHeaderEntityFilter: isPresent('[data-test-id="wlm-capacity-header-entity-filter"]'),
  schedulerChartContainer: isPresent('.dhx_cal_container'),
  applyEntityFilter: clickable('[data-test-id="wlm-capacity-entity-filter-apply"]'),
  effortSwitcherHourOptionTrigger: clickable('[data-test-id="wlm-capacity-header-effort-option-hour"]'),
  entityFilterDropdownTrigger: clickable('[data-test-id="wlm-capacity-header-entity-filter-dd-trigger"]'),
  prevBtn: clickable('.btn-prev'),
  nextBtn: clickable('.btn-next'),
  todayBtn: clickable('[data-test-id="wlm-capacity-header-today"]'),
  cancelEntityFilter: clickable('[data-test-id="wlm-capacity-entity-filter-cancel"]'),
  effortSwitcherTrigger: clickable('[data-test-id="wlm-capacity-header-effort-switcher-trigger"]'),
  itemAssignedTrigger: clickable('[data-test-id="wlm-capacity-header-effort-option-item_assigned"]'),
  taskCheckBox: clickable('#wlm-entity-type-choices-task'),
  effortSwitcherPercentOptionTrigger: clickable('[data-test-id="wlm-capacity-header-effort-option-percent"]'),
  effortAvailableHourSwitcherPercentOptionTrigger: clickable('[data-test-id="wlm-capacity-header-effort-option-available_hours"]'),
  effortAvailableHourPercentSwitcherPercentOptionTrigger: clickable('[data-test-id="wlm-capacity-header-effort-option-available_hours_percent"]'),
  dropdownTrigger: collection('.ember-basic-dropdown-trigger'),
  dateText: collection('.wlm-header-date'),
  totalHoursInfo: text('.total-hours'),
  effortSwitcherSelection: text('[data-test-id="wlm-capacity-header-effort-switcher-trigger"]'),
  metricsValue: text('[data-test-id="additional-metric-value"]'),
  checkboxIsIndeterminate: property('indeterminate', '#wlm-entity-type-all'),
  effortSwitcherItemAssignedState: hasClass('active', '[data-test-id="wlm-capacity-header-effort-option-item_assigned"]'),
  user34Workload: {
    scope: '[data-section-id="34"]',
    columns: collection('.dhx_matrix_cell', {
        cellValue: text(''),
        colDate: attribute('data-col-date')
    })
  },
  user41Workload: {
    scope: '[data-section-id="41"]',
    columns: collection('.dhx_matrix_cell', {
        cellValue: text(''),
        colDate: attribute('data-col-date')
    })
  }
})
