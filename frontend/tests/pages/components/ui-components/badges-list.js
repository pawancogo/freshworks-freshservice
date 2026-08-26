import { create, collection } from 'ember-cli-page-object';

export default create({
  scope: '.ember-badges',
  badges: collection('[data-test-id^="ember-badge-"]', {
    icon: {
      scope: '.ember-svg',
    },
  }),
});

