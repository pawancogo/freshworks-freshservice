import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module(
  'Integration | Component | module-clients | details | details-tab-content | title',
  function (hooks) {
    setupRenderingTest(hooks);
    setupTranslations(hooks, {
      fs: {
        common: {
          primary: 'Primary',
        },
      },
    });

    test('it renders', async function (assert) {
      this.set('label', 'Test Label');
      this.set('icon', 'location');
      this.set('showPrimaryIcon', false);

      await render(hbs`
      <ModuleClients::Details::DetailsTabContent::Title
        @label={{this.label}}
        @icon={{this.icon}}
        @showPrimaryIcon={{this.showPrimaryIcon}}
      />
    `);

      assert.dom('.title').exists();
      assert.dom('.title-container').exists();
      assert.dom('.widget--title-content').exists();
      assert.dom('.location').exists();
      assert.dom('.primary-icon-container').doesNotExist();
    });

    test('it displays the correct label and icon', async function (assert) {
      this.set('label', 'Test Label');
      this.set('icon', 'location');

      await render(hbs`
      <ModuleClients::Details::DetailsTabContent::Title
        @label={{this.label}}
        @icon={{this.icon}}
      />
    `);

      assert.dom('.widget--title-content').hasText('Test Label');
      assert.dom('.location').exists();
    });

    test('it renders the primary icon when showPrimaryIcon is true', async function (assert) {
      this.set('label', 'Test Label');
      this.set('icon', 'location');
      this.set('showPrimaryIcon', true);

      await render(hbs`
      <ModuleClients::Details::DetailsTabContent::Title
        @label={{this.label}}
        @icon={{this.icon}}
        @showPrimaryIcon={{this.showPrimaryIcon}}
      />
    `);

      assert.dom('.primary-icon-container').exists();
      assert.dom('.primary-icon').exists();
      assert.dom('.primary-label').hasText('Primary');
    });
  }
);
