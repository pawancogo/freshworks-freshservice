import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { BADGE_STATE_MAPPINGS } from 'freshservice/constants/property';

module(
  'Integration | Component | module-clients | details | state',
  function (hooks) {
    setupRenderingTest(hooks);
    setupTranslations(hooks, {
      fs: {
        clients: {
          friendly_status: {
            active: 'Active',
            deactive: 'Deactive',
          },
        },
      },
    });

    test('it renders', async function (assert) {
      await render(hbs`<ModuleClients::Details::State @modelState="active" />`);

      assert.dom(this.element).hasText('Active');
    });

    test('it applies the correct state class', async function (assert) {
      this.set('modelState', 'active');
      await render(
        hbs`<ModuleClients::Details::State @modelState={{this.modelState}} />`
      );

      assert.dom('.ember-badge').hasClass(BADGE_STATE_MAPPINGS['active']);
    });

    test('it updates the state class when modelState changes', async function (assert) {
      this.set('modelState', 'active');
      await render(
        hbs`<ModuleClients::Details::State @modelState={{this.modelState}} />`
      );

      assert.dom('.ember-badge').hasClass(BADGE_STATE_MAPPINGS['active']);

      this.set('modelState', 'deactive');
      assert.dom('.ember-badge').hasClass(BADGE_STATE_MAPPINGS['deactive']);
    });
  }
);
