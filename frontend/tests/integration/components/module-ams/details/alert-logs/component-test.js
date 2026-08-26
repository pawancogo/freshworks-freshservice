import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { clickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { tick } from 'freshservice/tests/lib/utils';
import { triggerCopySuccess } from 'ember-cli-clipboard/test-support';
import alertsLogPage from 'freshservice/tests/pages/components/module-ams/alert-log';
import alertPayloadModal from 'freshservice/tests/pages/components/module-ams/alert-payload-modal';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

const TEST_USER = {
	privileges: ['manage_alerts'],
};

const TEST_ACCOUNT = {
	features: ['alert_management'],
	temp_features: ['itom_alert_custom_fields', 'itom_alert_log_payload'],
};

async function renderComponent() {
	await render(hbs`
		<ModuleAms::Details::AlertLogs
			@logs={{this.logs}}
			@alert={{this.alert}}
			@headers={{this.headers}}
			@onUpdateAlertLogHeaders={{this.onUpdateAlertLogHeaders}}
		/>`);
}

module(
	'Integration | Component | module-ams/details/alert-logs',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.alertLogsService = this.owner.lookup('service:alert-logs');

			this.server.loadFixtures('agents_groups');
			const agentsGroups = this.owner.lookup('service:agents-groups');
			await agentsGroups.taskInstance;

			const alert = this.server.create('alert', 'withLogs', 'withCustomFields');
			this.alert = await this.store.findRecord('alert', alert.id);
			const logs = this.server.createList('alert-log', 2, { alert_id: this.alert.id });
			const logWithoutPayload = this.server.createList('alert-log', 1, { alert_id: this.alert.id, uuid: null });
			this.headers = await this.alertLogsService.fetchHeaders.perform(1, 1);
			this.store.pushPayload({ 'alert-log': [...logs, ...logWithoutPayload] });
			this.logs = this.store.peekAll('alert-log');
			this.sinon = getSinonContext();
			this.onUpdateAlertLogHeaders = this.sinon.stub();

			stubCurrentUser(TEST_USER);
			stubCurrentAccount(TEST_ACCOUNT);
		});

		hooks.afterEach(function () {
			this.owner.unregister('service:store');
			this.owner.unregister('service:agents-groups');
			this.owner.unregister('service:current-user');
			this.owner.unregister('service:current-account');
		});

		test('it should render alert log table', async function (assert) {
			await renderComponent();

			assert.true(
				alertsLogPage.isLogTableVisible,
				'Alert log table is rendered'
			);
			assert.equal(
				alertsLogPage.rows.length,
				this.logs.length,
				'All logs are rendered successfully'
			);
			assert.strictEqual(
				alertsLogPage.rows.objectAt(0).cells.objectAt(7).text,
				this.logs.objectAt(0).severity,
				'Severity is rendered correctly'
			);
			assert.strictEqual(
				alertsLogPage.rows.objectAt(0).cells.objectAt(9).text,
				this.logs.objectAt(0).message,
				'Message is rendered correctly'
			);
			assert.true(
				alertsLogPage.columnCustomiser.isVisible,
				'Column customiser is visible'
			);
		});

		test('it should open column customiser', async function (assert) {
			await renderComponent();

			await clickTrigger(alertsLogPage.columnCustomiser.toggle.scope);

			assert.equal(
				alertsLogPage.columnCustomiser.list.length,
				this.headers.length - 1, // exclude display_id column
				'Column customiser lists all headers'
			);
		});

		test('it should update header selection', async function (assert) {
			await renderComponent();
			await clickTrigger(alertsLogPage.columnCustomiser.toggle.scope);

			const secondHeader = alertsLogPage.columnCustomiser.list.objectAt(1);
			const sixthHeader = alertsLogPage.columnCustomiser.list.objectAt(5);

			assert.true(secondHeader.isChecked, 'Second header is selected');
			assert.true(sixthHeader.isChecked, 'Sixth header is selected');

			await sixthHeader.click();
			assert.false(
				sixthHeader.isChecked,
				'Sixth header is not selected after click'
			);
			await alertsLogPage.columnCustomiser.allSourceBtn();

			assert.ok(this.onUpdateAlertLogHeaders.calledOnce, 'Header update action is called');
		});

		test('it should fail on save header', async function (assert) {
			this.server.apiFailed = true;
			const failureFlashSpy = spyFlashMessage('danger');

			await renderComponent();
			await clickTrigger(alertsLogPage.columnCustomiser.toggle.scope);
			const sixthHeader = alertsLogPage.columnCustomiser.list.objectAt(5);
			await sixthHeader.click();
			await alertsLogPage.columnCustomiser.allSourceBtn();
			assert.ok(await failureFlashSpy.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'Error message displayed');
			this.server.apiFailed = false;
		});

		test('it render alert log payload', async function (assert) {
			await renderComponent();
			await alertsLogPage.rows.objectAt(0).cells.objectAt(0).button.click();
			assert.ok(alertPayloadModal.isVisible, 'Alert payload modal is opened');
			assert.deepEqual(this.logs.firstObject.payload, JSON.parse(alertPayloadModal.payload), 'payload shown are equal');
			await alertPayloadModal.footer.close.click();
			assert.notOk(alertPayloadModal.isVisible, 'Alert payload modal is closed');
			await alertsLogPage.rows.objectAt(0).cells.objectAt(0).button.click();
			await triggerCopySuccess('.copy-btn');
			await tick(1100);
			assert.notOk(alertPayloadModal.isVisible, 'Alert payload modal is closed after copying');
		});
	}
);
