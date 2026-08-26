import { create } from 'ember-cli-page-object';

export default create({
  statusPageContainer: {
    scope: '[data-test-id="status-page-collob-widget"]'
  },
  humanDisplayId: {
    scope: '[data-test-id="human-display-id"]'
  },
  status: {
    scope: '[data-test-id="incident-status"]'
  },
  title: {
    scope: '[data-test-id="incident-title"]'
  },
  postUpdateBtn: {
    scope: '[data-test-id="post-update-btn"]'
  },
  publishIncidentBtn: {
    scope: '[data-test-id="publish-incident-btn"]'
  },
  detailsText: {
    scope: '[data-test-id="incident-details-text"]'
  },
  detailsTime: {
    scope: '[data-test-id="incident-details-time"]'
  },
});