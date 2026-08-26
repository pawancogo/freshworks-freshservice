import { create, isVisible, clickable, text } from 'ember-cli-page-object';

export default create({
  maintenanceTitle: text('[data-test-id="maintenance-title"]'),
  createdOn: isVisible('[data-test-id="created-on"]'),
  createdTime: text('[data-test-id="created-time"]'),
  createdBy: isVisible('[data-test-id="created-by"]'),
  agentName: text('[data-test-id="agent-name"]'),
  agentEmail: text('[data-test-id="agent-email"]'),
  clickViewMoreToggle: clickable('[data-test-id="view-more-section"] .view-more-toggle'),
  descriptionBody: text('[data-test-id="view-more-section"] .view-more-body')
});
