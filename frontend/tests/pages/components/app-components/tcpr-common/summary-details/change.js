import { create, collection } from 'ember-cli-page-object';

export default create({
  scope: '.change-details-summary',
  fieldsSection: {
    scope: '.fields-label-value-section',
    fields: collection('.field-column', {
      label: {
        scope: '.field-label'
      },
      value: {
        scope: '.field-value'
      }
    })
  },
  description: {
    scope: '.description',
    value: {
      scope: '.value'
    }
  },
  services: collection('.ui-pills'),
  planningFields: collection('.heading-value-section', {
    name: {
      scope: '[data-test-id="planning-field-name"]'
    }
  })
});