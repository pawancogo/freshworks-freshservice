import { collection, create, property } from 'ember-cli-page-object';
import ListCard from 'freshservice/tests/pages/components/app-components/tcpr-common/list-card/card';

export default create({
  scope: '.sample-related-incidents',
  header: {
    scope: '.related-incident-header',
    title: {
      scope: '[data-test-id="related-incident-title"]',
    },
    toggle: {
        scope: '.toggle-switch input',
        isEnabled: property('checked')
    }
  },
  list: {
    scope: '.list-section',
    cardItem: collection('.tcpr-list-card-item', { ...ListCard })
  }
});
