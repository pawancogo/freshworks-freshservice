import { create } from 'ember-cli-page-object';

export default create({
  incidentTitle: {
    scope: '[data-test-id="incident-title"]'
  },
  status: {
    scope: '[data-test-id="status"]'
  },
  startedOn: {
    scope: '[data-test-id="started-on"]'
  },
  incidentStartedTime: {
    scope: '[data-test-id="started-time"]'
  },
  createdBy: {
    scope: '[data-test-id="created-by"]'
  },
  agentName: {
    scope: '[data-test-id="agent-name"]'
  },
  agentEmail: {
    scope: '[data-test-id="agent-email"]'
  },
  viewMoreToggle: {
    scope: '[data-test-id="view-more-section"] .view-more-toggle'
  },
  viewMoreDescription: {
    scope: '[data-test-id="view-more-section"] .view-more-body'
  },

});
