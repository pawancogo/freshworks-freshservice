import { attribute, clickable, collection, create, isPresent, property, value, fillable, text } from 'ember-cli-page-object';

export default create({
  moduleListPresence: isPresent('.agent-assginment--list'),
  paginationBtnsExist: isPresent('.page-nav-btns'),
  pickupBtnExist: isPresent('[data-test-id="wlm-slider-pickup"]'),
  assignToBtnExist: isPresent('[data-test-id="agent-group"]'),
  paginationDetails: isPresent('[data-test-id="pagination-details"]'),
  sliderPaginationNextPresence: isPresent('[data-test-id="pageNavNext"]'),
  ticketOption: clickable('[data-option-index="4"]'),
  unassignedTicketOption: clickable('[data-option-index="5"]'),
  cellSliderTicketOption: clickable('[data-option-index="4"]'),
  UnassignedChangesOption: clickable('[data-option-index="2"]'),
  UnassignedProjectTaskOption: clickable('[data-option-index="1"]'),
  problemOption: clickable('[data-option-index="2"]'),
  editAssignmentTrigger: clickable('.edit-btn'),
  saveEditForm: clickable('[data-test-id="modal-submit"]'),
  pickupBtn: clickable('[data-test-id="wlm-slider-pickup"]'),
  assignToBtn: clickable('[data-test-id="agent-group"] .ember-basic-dropdown-trigger'),
  applySliderFilter: clickable('[data-test-id="view-query-form-submit"]'),
  nextPageNav: clickable('[data-test-id="pageNavNext"]'),
  prevPageNav: clickable('[data-test-id="pageNavPrev"]'),
  selectAll: clickable('.workload-unassigned-bulk-assign-header #ui-component-check-box-input'),
  bottomPaginationNext: clickable('[data-test-id="next-btn"]'),
  bottomPaginationPrev: clickable('[data-test-id="previous-btn"]'),
  workTypeCollection: collection('.ember-basic-dropdown-trigger'),
  assignmentCard: collection('.assignment-card'),
  assignmentCardBulkAssignSelect: collection('#ui-component-check-box-input'),
  bulkAssignCardCheckbox: collection('.assignment-card #ui-component-check-box-input'),
  agentGroupChoices: collection('.agent-group-item'),
  checkedState: property('checked', '.assignment-card #ui-component-check-box-input:eq(1)'),
  indeterminateState: property('indeterminate', '.workload-unassigned-bulk-assign-header #ui-component-check-box-input'),
  editForm: {
    title: {
      scope: "[data-test-field-name='title']",
      value: value("input"),
      fillIn: fillable('input')
    },
    group: {
        scope: "[data-test-field-name='groupId']",
        isPresent: isPresent(),
        openDropdown: clickable(".ember-power-select-trigger"),
        allGroups: collection(".ember-power-select-options .ember-power-select-option", {
            value: text('')
        })
    },
    status: {
      scope: "[data-test-field-name='status']",
      isPresent: isPresent(),
      openDropdown: clickable(".ember-power-select-trigger"),
      selectOption: clickable("[data-option-index='2']")
    },
    agent: {
      scope: "[data-test-field-name='ownerId']",
      isDisabled: attribute('aria-disabled', '.ember-power-select-trigger')
    },
    priority: {
      scope: "[data-test-field-name='priority']",
      isPresent: isPresent()
    }
  }
});
