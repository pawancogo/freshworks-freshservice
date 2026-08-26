import {
  create, clickable, isVisible
} from 'ember-cli-page-object';

const freshbooksSelectors = {
  freshbooksContainer: '[data-test-field-name=FreshBooks]',
  staffContainer: '[data-test-field-name=staff]',
  clientContainer: '[data-test-field-name=client]',
  projectContainer: '[data-test-field-name=project]',
  serviceContainer: '[data-test-field-name=service]',

  staffField: '[data-test-field-name=staff] div div',
  clientField: '[data-test-field-name=client] div div',
  projectField: '[data-test-field-name=project] div div',
  taskField: '[data-test-field-name=service] div div',

  selectStaff: '[data-test-field-name=staff] div div [data-option-index="0"]',
  selectClient: '[data-test-field-name=client] div div [data-option-index="1"]',
  selectProject: '[data-test-field-name=project] div div [data-option-index="1"]',
  selectTask: '[data-test-field-name=service] div div [data-option-index="0"]',

  selectedStaff: '[data-test-field-name=staff] div div span',
  selectedClient: '[data-test-field-name=client] div div span',
  selctedProject: '[data-test-field-name=project] div div span',
  selectedTask: '[data-test-field-name=service] div div span'
};

const freshbookPage = create({
  freshbooksIsVisible: isVisible(freshbooksSelectors.freshbooksContainer),
  staffIsVisible: isVisible(freshbooksSelectors.staffContainer),
  clientIsVisible: isVisible(freshbooksSelectors.clientContainer),
  projectIsVisible: isVisible(freshbooksSelectors.projectContainer),
  serviceIsVisible: isVisible(freshbooksSelectors.serviceContainer),

  openStaffDropdown: clickable(freshbooksSelectors.staffField),
  openClientDropdown: clickable(freshbooksSelectors.clientField),
  openProjectDropdown: clickable(freshbooksSelectors.projectField),
  openTaskDropdown: clickable(freshbooksSelectors.taskField),

  selectStaffFromDropdown: clickable(freshbooksSelectors.selectStaff),
  selectClientFromDropdown: clickable(freshbooksSelectors.selectClient),
  selectProjectFromDropdown: clickable(freshbooksSelectors.selectProject),
  selectTaskFromDropdown: clickable(freshbooksSelectors.selectTask),
});

export { freshbookPage, freshbooksSelectors }