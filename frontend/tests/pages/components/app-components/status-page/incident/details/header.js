import { create, attribute } from 'ember-cli-page-object';

export default create({
  headerSection: {
    scope: '[data-test-id="status-incident-details-header"]'
  },
  humanDisplayId: {
    scope: '[data-test-id="human-display-id"]'
  },
  viewStatusPageLink: attribute('href', '[data-test-id="status-page-link"]'),
  viewOnStatusPage: {
    scope: '[data-test-id="view-on-status-page"]'
  },
  resolveButton: {
    scope: '[data-test-id="resolve-btn"]'
  },
  moreButton: {
    scope: '[data-test-id="more-options"]'
  },
  editButton: {
    scope: '[data-test-id="edit-btn"]'
  },
  deleteButton: {
    scope: '[data-test-id="delete-btn"]'
  },

});
