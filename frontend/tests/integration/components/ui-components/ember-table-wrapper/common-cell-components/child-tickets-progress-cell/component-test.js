import { module, test, skip } from 'qunit';
import { click, render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import GLOBAL_WS_FIELDS from 'freshservice/mirage/fixtures/multi-workspace-ticket-form-fields';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

const TEST_ACCOUNT_WITH_FEATURE = {
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};

async function renderComponent(){
  await render(hbs`<UiComponents::EmberTableWrapper::CommonCellComponents::ChildTicketsProgressCell
		@row	= {{this.model}}
	/>`);
}

module('Integration | Component | ui-components/ember-table-wrapper/common-cell-components/child-tickets-progress-cell', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function() {
		this.server.loadFixtures('ticketFormFields');
		this.store = this.owner.lookup('service:store');
		this.server.create('ticket', { id: 1 });
		stubCurrentUser({
			userData: {
				privileged_workspaces: {
					manage_tickets: [8],
				}
			}
		});
		await this.store.pushPayload({ 'workspaces': [...workspaceListData.workspaces] });

		this.server.get('/api/_/ticket_form_fields', () => {
			return { meta: { visible_type_field: 'true' }, ticket_fields: GLOBAL_WS_FIELDS };
		});
	});

	test('Progress bar exists for being precessed request and while clicking on that,p sidepane is opened', async function(assert) {
		const onbReq = this.server.create('onboarding-request', { status: 3 });

		this.store.pushPayload({ 'onboarding-request': onbReq });
		this.model = this.store.peekRecord('onboarding-request', onbReq.id);

		await renderComponent();
		assert.dom('[data-test-id="progress-bar-btn"]').exists("child tickets progress bar exists");
		await click('[data-test-id="progress-bar-btn"]');
		assert.dom('.ember-modal-dialog').exists("When progress bar is clicked, child tickets sidepane is opened.");
	});

	test('Progress bar doesnot exist for awaiting information request', async function(assert) {
		const ofbReq = this.server.create('offboarding-request', { status: 1 });

		this.store.pushPayload({ 'offboarding-request': ofbReq });
		this.model = this.store.peekRecord('offboarding-request', ofbReq.id);
		await renderComponent();
		assert.dom('[data-test-id="progress-bar-btn"]').doesNotExist("child tickets progress bar does not exist");
	});

	skip('Child tickets component is shown with filter option', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT_WITH_FEATURE);

		const onbReq = this.server.create('onboarding-request', { status: 3 });
		this.store.pushPayload({ 'onboarding-request': onbReq });
		this.model = this.store.peekRecord('onboarding-request', onbReq.id);
		await renderComponent();
		await click('[data-test-id="progress-bar-btn"]');

		assert.dom('[data-test-id="fs-alert-id"]').exists('Predecessor ticket info section is shown');
		assert.dom('[data-test-id="fs-alert-id"] .content').hasText(this.intl.t('fs.employee_journeys.successor_ticket_info_note'));
		assert.dom('#view-query-form-trigger').exists('Filter tickets button is shown');
		await click('#view-query-form-trigger');
		assert.dom('.fieldset-wrapper .form-field').exists({ count: 3 }, '3 Filter fields are displayed for multiworkspace');
		assert.dom('[data-test="onb-ofb-slider-reset"]').hasClass('invisible', 'Reset filter icon is not visible');
		FormFields.selectSingle('workspace_id', 1);
		await settled();
		assert.dom('[data-test="onb-ofb-slider-reset"]').doesNotHaveClass('invisible', 'Reset filter icon is visible when any filter is selected');

		await click('[data-test="onb-ofb-slider-reset"]');
		assert.dom('[data-test-field-name="workspace_id"] .ember-power-select-placeholder').hasText(this.intl.t('fs.form.dropdown.select'), 'Workspace filter reset');
		await settled();

		FormFields.selectSingle('workspace_id', 1);
		await settled();
		await click('[data-test-id="view-query-form-submit"]');
		assert.dom('[data-test-id="view-query-form-submit"]').hasClass('disabled', 'Submit button disabled after applying query');
		assert.dom('#view-query-form-trigger').hasClass('filter-active', 'After filter is applied, we show notify on the filter icon');
	});

})
