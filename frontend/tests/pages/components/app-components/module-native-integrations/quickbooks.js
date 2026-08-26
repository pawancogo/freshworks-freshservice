import {
  create, clickable, isVisible, text
} from 'ember-cli-page-object';

const quickbooksSelectors = {
  quickbooksEditPage: '#quickbooks',
  employeeContainer: '[data-test-field-name=employee]',
  customerContainer: '[data-test-field-name=customer]',
  serviceContainer: '[data-test-field-name=service]',
  descriptionContainer: '[data-test-field-name=description]',

  employeeField: '[data-test-field-name=employee] div div',
  customerField: '[data-test-field-name=customer] div div',
  serviceField: '[data-test-field-name=service] div div',

  selectEmp: '[data-test-field-name=employee] div div [data-option-index="0"]',
  selectCus: '[data-test-field-name=customer] div div [data-option-index="2"]',
  selectService: '[data-test-field-name=service] div div [data-option-index="0"]',

  description: '[data-test-field-name=description] textarea',
  selectedEmp: '[data-test-field-name=employee] div div span',
  selectedCus: '[data-test-field-name=customer] .ember-basic-dropdown',
  selctedService: '[data-test-field-name=service] div div span'
};

const quickbooksPage = create({
  employeeIsVisible: isVisible(quickbooksSelectors.employeeContainer),
  customerIsVisible: isVisible(quickbooksSelectors.customerContainer),
  serviceIsVisible: isVisible(quickbooksSelectors.serviceContainer),
  openEmpDropdown: clickable(quickbooksSelectors.employeeField),
  openCustomerDropdown: clickable(quickbooksSelectors.customerField),
  openServiceDropdown: clickable(quickbooksSelectors.serviceField),
  selectEmpFromDropdown: clickable(quickbooksSelectors.selectEmp),
  selectCustomerFromDropdown: clickable(quickbooksSelectors.selectCus),
  selectServiceFromDropdown: clickable(quickbooksSelectors.selectService),
  clickQuickbooksCheckBox: clickable(quickbooksSelectors.quickbooksEditPage),
  selectedCustomer: text(quickbooksSelectors.selectedCus),
});

export { quickbooksPage, quickbooksSelectors };