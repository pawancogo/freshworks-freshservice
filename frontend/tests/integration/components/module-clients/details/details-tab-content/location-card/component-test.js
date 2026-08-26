import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module(
  'Integration | Component | module-clients | details | details-tab-content | location-card',
  function (hooks) {
    setupRenderingTest(hooks);
    setupTranslations(hooks, {
      fs: {
        common: {
          primary: 'Primary',
        },
        clients: {
          details: {
            cards: {
              titles: {
                location: 'Location',
              },
              fields: {
                location_address: 'Location address',
                country: 'Country',
                state: 'State',
                city: 'City',
                postal_code: 'Postal code',
              },
            },
          },
        },
      },
    });

    test('it renders', async function (assert) {
      this.set('model', {
        name: 'Test Location',
        address: {
          line1: '123 Main St',
          line2: 'Apt 4B',
          country: 'USA',
          city: 'Phoenix',
          state: 'Arizona',
          zipcode: '85017',
        },
      });

      await render(hbs`
      	<ModuleClients::Details::DetailsTabContent::LocationsCard @model={{this.model}} />
    `);

      assert.dom('.location-card').exists();
      assert.dom('.location-card-body').exists();
      assert.dom('.primary-value-link').hasText('Test Location');
      assert.dom('.card-field-value').exists({ count: 7 });
      assert.dom('.card-field-value').hasText('123 Main StApt 4B');
      // TODO: Fix me
      // assert.dom('.card-field-container:nth-of-type(2) .card-field-value').hasText('USA');
      // assert.dom('.card-field-container:nth-of-type(3) .card-field-value').hasText('Arizona');
      // assert.dom('.card-field-container:nth-of-type(4) .card-field-value').hasText('Phoenix');
      // assert.dom('.card-field-container:nth-of-type(5) .card-field-value').hasText('85017');
    });

    test('it renders the title component with correct attributes', async function (assert) {
      this.set('model', {
        name: 'Test Location',
        address: {
          line1: '123 Main St',
          line2: 'Apt 4B',
          country: 'USA',
          city: 'Phoenix',
          state: 'Arizona',
          zipcode: '85017',
        },
      });

      await render(hbs`
      <ModuleClients::Details::DetailsTabContent::LocationsCard @model={{this.model}} />
    `);

      assert.dom('.widget--title-content').hasText('Location');
      assert.dom('.dew-location-nearby').exists();
      assert.dom('.primary-icon').exists();
      assert.dom('.primary-label').hasText('Primary');
    });
  }
);
