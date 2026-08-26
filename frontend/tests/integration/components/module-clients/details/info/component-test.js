import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import TimeUtil from 'freshservice/utils/time-util';
import hbs from 'htmlbars-inline-precompile';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { CLIENT_STATES } from 'freshservice/constants/clients/common';

module(
  'Integration | Component | module-clients | details | Info',
  function (hooks) {
    setupRenderingTest(hooks);
    setupTranslations(hooks, {
      fs: {
        clients: {
          created_on: 'created on {absoluteDate}',
          friendly_status: {
            active: 'Active',
            deactive: 'Deactive',
          },
        },
      },
    });

    hooks.beforeEach(function () {
      this.moment = this.owner.lookup('service:moment');
      this.dateTimeFormats = this.owner.lookup('service:date-time-formats');
      this.set('module', 'client');
      this.set('sourceMapping', {});
      this.set('iconName', 'icon.png');
      this.set('model', {
        status: 'active',
        state: CLIENT_STATES.active,
        name:'Test Subject',
        createdByName: 'John Doe',
        requesterId: 1,
        createdAt: '2019-03-20T10:55:55Z',
      });
    });

    test('it renders', async function (assert) {
      await render(
        hbs`<ModuleClients::Details::Info 
                        @module={{this.module}}
                        @sourceMapping={{this.sourceMapping}}
                        @iconName={{this.iconName}}
                        @model={{this.model}}
                    />`
      );

      assert.dom('[data-test-id="client-subject-container"]').exists();
      assert.dom('[data-test-id="subject-text"]').exists();
      assert.dom('.requester-created-at').exists();
    });

    test('it displays the correct subject text', async function (assert) {

      await render(
        hbs`<ModuleClients::Details::Info 
                        @module={{this.module}}
                        @model={{this.model}}
                    />`
      );

      assert.dom('[data-test-id="subject-text"]').hasText('Test Subject');
    });

    test('it renders the ModuleClients::Details::State component with the correct state', async function (assert) {
      await render(
        hbs`<ModuleClients::Details::Info 
                        @module={{this.module}}
                        @sourceMapping={{this.sourceMapping}}
                        @iconName={{this.iconName}}
                        @model={{this.model}}
                    />`
      );
      assert.dom('.client-state-wrapper').exists();
      assert.dom('.client-state-wrapper').hasText('Active');
    });

    test('it renders the created on date as per the date in the model', async function (assert) {
      await render(
        hbs`<ModuleClients::Details::Info 
                        @module={{this.module}}
                        @sourceMapping={{this.sourceMapping}}
                        @iconName={{this.iconName}}
                        @model={{this.model}}
                    />`
      );

      assert.dom('.requester-created-on-detail').exists();
      assert
        .dom('.requester-created-on-detail')
        .hasText(`created on ${TimeUtil.getAbsoluteDateTextWithoutSecs(this.model.createdAt, this.moment, this.dateTimeFormats)}`);
    });

    test('it renders the AppComponents::RequesterHoverCard component with the correct attributes', async function (assert) {
      await render(
        hbs`<ModuleClients::Details::Info 
                        @module={{this.module}}
                        @sourceMapping={{this.sourceMapping}}
                        @iconName={{this.iconName}}
                        @model={{this.model}}
                    />`
      );

      assert.dom('.subject-text').exists();
      assert.dom('.subject-text').hasText('Test Subject');
      assert.dom('.requester-card-wrapper').exists();
      assert.dom('.requester-card-wrapper').hasText('John Doe');
    });
  }
);
