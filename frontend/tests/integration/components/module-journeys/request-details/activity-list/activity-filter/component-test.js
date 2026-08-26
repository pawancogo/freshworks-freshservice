import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { set } from '@ember/object';

module('Integration | Component | module-journeys/request-details/activity-list/activity-filter', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(async function () {
    this.server.loadFixtures('journey-request-activity-form-fields');
    this.showFilter = true;
    this.filterQueryHash = [];
    this.applyFilter = (queryHash) => {
      this.filterQueryHash = queryHash;
    };
    set(this, 'sinon', getSinonContext());
    this.store = this.owner.lookup('service:store');
    this.moduleFields = this.owner.lookup('service:module-fields');
    this.agentsGroupsService = this.owner.lookup('service:agents-groups');
    mockRequesterApi.call(this);
    await this.store.findAll('workspace');
    await this.moduleFields.fetchModuleFields.perform('journey-request-activity', null, null);
    await this.agentsGroupsService.taskInstance;
  });

  function mockRequesterApi() {
    this.server.loadFixtures('requesters');
    this.server.get('/api/_/requesters', (schema) => {
      const requesters = schema.db.requesters;
      requesters.unshift({
        id: requesters.length + 1,
        name: 'Requester Sample',
        deleted: false,
        email: 'req.sample@yopmail.com',
        primaryEmail: 'req.sample@yopmail.com',
        mobile: '',
        phone: '',
        value: 'Requester',
        details: 'Requester <req.sample@yopmail.com>',
      });
      requesters.forEach((requester) => (requester.id = 100 + requester.id));
      return {
        requesters,
      };
    });
  }

  async function renderComponent() {
    await render(hbs`
     <ModuleJourneys::RequestDetails::ActivityList::ActivityFilter 
       @showFilter={{this.showFilter}}
       @applyFilter={{this.applyFilter}}
       @filterQueryHash={{this.filterQueryHash}}
     />
    `);
  }

  test('Renders the activity filter modal', async function (assert) {
    assert.expect(3);
    await renderComponent();

    assert.dom('[data-test-id="activity-filter-modal"]').exists('The activity filter modal is shown');
    assert.dom('.activity-filter-modal').exists('The activity filter modal has the correct class');
    assert.dom('.fieldset-wrapper .form-field').exists({ count: 5 }, 'There are 5 .fieldset-wrapper .form-fields elements');
  });

  test('Updates filter when applying new query', async function (assert) {
    assert.expect(2);

    this.filterQueryHash = [{ condition: 'status', operator: 'is_in', value: ['1', '2'], default: true }];
    await renderComponent();

    assert.dom('[data-test-field-name="status"] .ember-power-select-multiple-option').exists({count: 2}, 'There are 2 selected values in the status field');
    await click('[data-test-field-name="status"] .ember-power-select-multiple-option:last-child .ember-power-select-multiple-remove-btn');
    await click('[data-test-id="view-query-form-submit"]');
   
    assert.deepEqual(this.filterQueryHash, [{ condition: 'status', operator: 'is_in', value: ['1'], type: "default" }], 'Filter is updated when applying new query');
  });

  test('Clears filter when discard callback is triggered', async function (assert) {
    assert.expect(1);

    this.filterQueryHash = [{ condition: 'status', operator: 'is_in', value: ['1', '2'] }];
    await renderComponent();
    await click('#view-query-form-reset');

    assert.deepEqual(this.filterQueryHash, [], 'The filter is cleared when discard callback is triggered');
  });
});
