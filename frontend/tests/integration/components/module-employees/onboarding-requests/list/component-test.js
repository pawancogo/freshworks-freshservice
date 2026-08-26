import { module, test } from 'qunit';
import { click, render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setProperties } from '@ember/object';
import { fillIn } from '@ember/test-helpers';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

async function renderComponent(){
  await render(hbs`<ModuleEmployees::OnboardingRequests::List
      @modelParams	= {{this.model.params}}
      @modelView 		= {{this.model.view}}
    />`);
}

const DEFAULT_PARAMS = {
	default_query: undefined,
	order_by: 'created_at',
	order_type: 'desc',
	page: 1,
	per_page: 30,
	query_hash: undefined,
	view: 'all',
};

const DELAYED_AWAITING_INFO = {
	status: 1,
	created_at: new Date(new Date() - (2 * 24 * 60 * 60 * 1000)) // Created before 2 days
}

const TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};

module('Integration | Component | module-employees/onboarding-requests/list', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.store= this.owner.lookup('service:store');

		this.server.loadFixtures('onboarding-request-filters');
		this.server.createList('onboarding-request', 2, { status: 1 }); // awaiting information status
		this.server.createList('onboarding-request', 3, DELAYED_AWAITING_INFO);
		this.server.createList('onboarding-request', 5, { status: 3 }); // being processed status

		stubCurrentUser({ preferences: { onboarding_request_ui_preference: 'compact' } });

		this.defaultFilterView = await this.store.findRecord('onboarding-request-filter', 'all');
			this.customFilterView = await this.store.findRecord('onboarding-request-filter', 12); // All awaiting info and in progress requests

		setProperties(this, {
				model: { view: this.defaultFilterView, params: DEFAULT_PARAMS },
		});

		stubCurrentAccount(TEST_ACCOUNT);
	})

	test('Onboarding requests data is rendered with multiple status', async function(assert) {
		await renderComponent();
		assert.dom('[data-test-id="state-cell"].ember-badge-warning').exists({count: 5}, "5 requests are in Awaiting Information state.");
		assert.dom('[data-test-id="state-cell"].ember-badge-info').exists({count: 5}, "5 requests are in Being Processed state.");
		assert.dom('[data-test-id="progress-bar-btn"]').exists({count: 5}, "5 requests Being Processed state have child tickets progress bar.");

		await click('[data-test-id="progress-bar-btn"]');
		assert.dom('.ember-modal-dialog').exists("When progress bar is clicked, child tickets sidepane is opened.");
	})

	test('Filter form submit and reset is enabled when Parent ticket id is entered in onboarding requests list view', async function (assert) {
		await renderComponent();
		assert.dom('[data-test-id="view-query-form-submit"]').hasClass('disabled', "Filter form submit button is disabled");
		assert.dom('#view-query-form-reset').doesNotExist("Reset button does not exist.");
		await fillIn('[data-test-field-name="ticket_id"] input', 'case-12');
		assert.dom('[data-test-id="view-query-form-submit"]').doesNotHaveClass('disabled', "When parent ticket id field is changed, Filter form submit button is enabled");
		assert.dom('#view-query-form-reset').exists("Reset button exists.");
	})

	test('Custom filter view should have query hash values pre filled in the filter form', async function(assert) {

		setProperties(this, {
				model: { view: this.customFilterView, params: DEFAULT_PARAMS },
		});

		await renderComponent();
		assert.dom('[data-test-field-name="status"] input').hasAttribute('paramchecked', '1,3', "Awaiting Information and Being Processed status are checked.");

	});

	test('Bulk Action is enabled when the feature is enabled', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		await renderComponent();
		assert.dom('[data-test-id="table-select-all"]').exists('Select all checkbox is shown');
		await click('.entity-table-wrapper tbody tr:nth-of-type(1) td:first-child input');
		assert.dom('.onb-ofb-bulk-actions').exists('Bulk action section is shown');
		await click('[data-test-id="cancel-btn"]');
		assert.dom('.ember-modal-confirm').isVisible('Confirmation modal is shown');
		await click('[data-test-id="modal-cancel"]');
		assert.dom('.ember-modal-confirm').isNotVisible('Confirmation modal is hidden');
	});
  // mouseover state-badge-wrapper, check stakeholder-card-content is shown
  // mouseover state-badge-wrapper, check previous stakeholder-card-content is hidden
  // sw cache is not applicable

})

