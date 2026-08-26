import { create, isPresent, clickable, text, hasClass, collection } from 'ember-cli-page-object';


export const SELECTORS = {
  associateIncBtn : '[data-test-id="btn-associate-incident"]',
  associateMIBtn : '[data-test-id="btn-associate-major-incident"]',
  associateMIBtnUnderscore : '[data-test-id="btn-associate-major_incident"]',
  associateTicketDropdown: '[data-test-id="drop-down-btn-more-dots"]',
  associateTicketDropdownWrapper: '[data-test-id="associate-ticket-btn-wrapper"]',
  addTicketbtn: '[data-test-btn="associate-incident-add"]',
  differentWSTooltip: '.disable-different-workspace',
  alreadyAssociatedTooltip: '.disable-associated-ticket'
}
export default create({
  associateButton: {
    scope: SELECTORS.associateIncBtn,
    isDisabled: hasClass('disabled'),
    present: isPresent(),
    click: clickable(),
  },
  associateMIButton: {
    scope: SELECTORS.associateMIBtn,
    isDisabled: hasClass('disabled'),
    present: isPresent(),
    click: clickable(),
  },
  associateMIButtonNonDropdown: {
    scope: SELECTORS.associateMIBtnUnderscore,
    isDisabled: hasClass('disabled'),
    present: isPresent(),
    click: clickable(),
  },
  associateDropdownButton: {
    scope: SELECTORS.associateTicketDropdown,
    isDisabled: hasClass('disabled','.alert-associate-btn'),
    present: isPresent(),
    actionsList: collection('.basic-dropdown-item'),
    associateIncidentOption: {
      scope: '[data-test-id="btn-associate-incident"]',
      present: isPresent(),
    }
  },
  associateButtonAdd: {
    scope: SELECTORS.addTicketbtn,
    click: clickable(),
    present: isPresent(),
  },
  differentWSTooltip: {
    scope: SELECTORS.differentWSTooltip,
    present: isPresent(),
    tooltipContent: text(),
  },
  alreadyAssociatedTooltip: {
    scope: SELECTORS.alreadyAssociatedTooltip,
    present: isPresent(),
    tooltipContent: text(),
  }
});
