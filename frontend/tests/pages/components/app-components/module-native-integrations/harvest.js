import {
  create, clickable, isVisible
} from 'ember-cli-page-object';

const harvestSelectors = {
  harvestEditPage : '#harvest',
  clientContainer: '[data-test-field-name=client]',
  projectContainer: '[data-test-field-name=project]',
  taskContainer: '[data-test-field-name=task]',


  clientField: '[data-test-field-name=client] div div',
  projectField: '[data-test-field-name=project] div div',
  taskField: '.harvest-box [data-test-field-name=task] div div',

  selectClient: '[data-test-field-name=client] div div [data-option-index="0"]',
  selectProject: '[data-test-field-name=project] div div [data-option-index="1"]',
  selectTask: '.harvest-box [data-test-field-name=task] div div [data-option-index="2"]',

  selectedClient: '[data-test-field-name=client] div div span',
  selectedProject: '[data-test-field-name=project] div div span',
  selectedTask: '.harvest-box [data-test-field-name=task] div div span',

  loginWithDifferentUser: '.harvest-text',
  UserNameField: '[data-test-field-name=username] input',
  PasswordField: '#input-harvest-login-pass',
  loginButton: '[data-test-id=harvest-login-submit-btn]',
};

const harvestPage = create({
  clientIsVisible: isVisible(harvestSelectors.clientContainer),
  projectIsVisible: isVisible(harvestSelectors.projectContainer),
  taskIsVisible: isVisible(harvestSelectors.taskContainer),

  openClientDropdown: clickable(harvestSelectors.clientField),
  openProjectDropdown: clickable(harvestSelectors.projectField),
  openTaskDropdown: clickable(harvestSelectors.taskField),

  selectClientFromDropdown: clickable(harvestSelectors.selectClient),
  selectProjectFromDropdown: clickable(harvestSelectors.selectProject),
  selectTaskFromDropdown: clickable(harvestSelectors.selectTask),

  openLoginView: clickable(harvestSelectors.loginWithDifferentUser),
  login: clickable(harvestSelectors.loginButton),

  harvestCheckbox: clickable(harvestSelectors.harvestEditPage)
});

export { harvestPage, harvestSelectors };