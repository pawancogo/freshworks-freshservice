import { create, collection } from 'ember-cli-page-object';
import ListCard from 'freshservice/tests/pages/components/app-components/tcpr-common/list-card/card';

export default create({
  scope: '[data-test-id="linked-problems"]',
  cardsContainer: {
    scope: '.association-cards--wrapper ul',
    cards: collection('[data-test-id="card-item"]', {...ListCard})
  }
});