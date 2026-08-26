import { collection, text } from 'ember-cli-page-object';

export default {
  impactedServicesSection: {
    scope: '[data-test-id="impacted-services-section"]',
    title: {
      scope: '[data-test-id="impacted-services-title"]'
    },
    groups: collection('[data-test-id="group-wrapper"]', {
      name: text('[data-test-id="group-name"]'),
      services: collection('[data-test-id="service-name"]')
    }),
    groupName: collection('[data-test-id="group-name"]'),
    viewMoreToggle: {
      scope: '[data-test-id="view-more-toggle"]'
    }
  }
};
