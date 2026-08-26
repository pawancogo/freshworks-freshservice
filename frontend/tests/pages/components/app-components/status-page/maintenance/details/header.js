import { attribute, create, isVisible, clickable, text } from 'ember-cli-page-object';

const selectors = {
  headerSection: '[data-test-id="status-maintenance-details-header"]',
  humanDisplayId: '[data-test-id="human-display-id"]',
  status: '[data-test-id="status"]',
  viewStatusPageLink: '[data-test-id="status-page-link"]',
  moreButton: '[data-test-id="more-options"]',
  editButton: '[data-test-id="edit-btn"]',
  deleteButton: '[data-test-id="delete-btn"]'
}

export default create({
  headerSection: isVisible(selectors.headerSection),
  status: text(selectors.status),
  humanDisplayId: text(selectors.humanDisplayId),
  viewStatusPageLinkUrl: attribute('href', selectors.viewStatusPageLink),
  clickMoreButton: clickable(selectors.moreButton),
  editButtonVisible: isVisible(selectors.editButton),
  deleteButtonVisible: isVisible(selectors.deleteButton),
  clickDeleteButton: clickable(selectors.deleteButton),
  clickEditButton: clickable(selectors.editButton)
});
