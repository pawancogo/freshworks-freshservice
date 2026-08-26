import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { Response } from 'ember-cli-mirage';

module('Integration | Component | module-tickets/details/journey-info/journey-data', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);

  hooks.beforeEach(function() {
    this.server.get('/api/_/journeys/requests/activities/journey_data', () => {
      return new Response(200, {}, [
          {
              "field_label": "Last name",
              "field_value": "test2",
              "field_type": 1001,
              "field_name": "cf_last_name"
          },
          {
              "field_label": "First Name",
              "field_value": "test1",
              "field_type": 1001,
              "field_name": "cf_first_name"
          },
          {
              "field_label": "Age ",
              "field_value": "1234",
              "field_type": 1004,
              "field_name": "cf_age"
          },
          {
              "field_label": "Location",
              "field_value": "1234",
              "field_type": 1004,
              "field_name": "cf_location"
          },
          {
              "field_label": "Para field",
              "field_value": "TestingTestingTestingTestingTestingTestingTestingTesting",
              "field_type": 1008,
              "field_name": "cf_para_field"
          },
          {
              "field_label": "Decimal field",
              "field_value": "12.32",
              "field_type": 1010,
              "field_name": "cf_decimal_field"
          }
      ]);
    });
  });

  test('it renders journey data when available', async function(assert) {
    this.set('ticketModel', {
      displayId: 123
    });

    await render(hbs`
     <ModuleTickets::Details::JourneyInfo::JourneyData
       @ticketModel={{this.ticketModel}}
     />
    `);

    assert.dom('[data-test-id="journey-data-container"]').exists('Journey data container exists');
    assert.dom('[data-test-id="journey-data-toggle-content"]').exists('Journey data toggle content exists');
  });

  test('it shows loading state while fetching data', async function(assert) {
    this.set('ticketModel', {
      displayId: 123
    });

    await render(hbs`
     <ModuleTickets::Details::JourneyInfo::JourneyData
       @ticketModel={{this.ticketModel}}
     />
    `);

    assert.dom('[data-test-id="journey-data-container"]').exists('Journey data container exists');
    assert.dom('[data-test-id="journey-data-toggle-content"]').hasClass('collapsed', 'Content is collapsed initially');
  });

  test('it handles show more toggle', async function(assert) {
    this.set('ticketModel', {
      displayId: 123
    });

    await render(hbs`
     <ModuleTickets::Details::JourneyInfo::JourneyData
       @ticketModel={{this.ticketModel}}
     />
    `);

    assert.dom('[data-test-id="toggle-journey-data-btn"]').exists('Show more button exists');
    await click('[data-test-id="toggle-journey-data-btn"]');
    assert.dom('[data-test-id="journey-data-toggle-content"]').hasClass('expanded', 'Content is expanded after clicking show more');
  });

  test('it handles empty journey data', async function(assert) {
    this.server.get('/api/_/journeys/requests/activities/journey_data', () => {
      return new Response(200, {}, []);
    });

    this.set('ticketModel', {
      displayId: 123
    });

    await render(hbs`
     <ModuleTickets::Details::JourneyInfo::JourneyData
       @ticketModel={{this.ticketModel}}
     />
    `);

    assert.dom('[data-test-id="journey-data-container"]').doesNotExist('Does not show journey data container when empty');
  });

  test('it handles fetch error', async function(assert) {
    this.server.get('/api/_/journeys/requests/activities/journey_data', () => {
      return new Response(500, {}, { errors: ['Server error'] });
    });

    this.set('ticketModel', {
      displayId: 123
    });

    await render(hbs`
     <ModuleTickets::Details::JourneyInfo::JourneyData
       @ticketModel={{this.ticketModel}}
     />
    `);

    assert.dom('[data-test-id="journey-data-container"]').doesNotExist('Does not show journey data container on error');
  });
});
