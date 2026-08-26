import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, waitUntil } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import alertsTab from 'freshservice/tests/pages/components/module-tickets/tabs/alert';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import associateIncidentModal from 'freshservice/tests/pages/components/module-ams/associate-incident-modal';

const ALERTS_CNT = 15;
const MOCK_CURRENT_ACCOUNT = { features: ['display_alert_intelligence'] };
const MOCK_CURRENT_USER = { privileges: ['manage_alerts'] };

async function renderComponent() {
	await render(hbs`
			<ModuleTickets::Details::Tabs::Alerts
				@model							=	{{this.ticketModel}}
				/>`);
}

module('Integration | Component | module-tickets | details | tabs | alerts', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('users');
		this.server.loadFixtures('tickets');
		this.ticketModel = await this.store.findRecord('ticket', 17);
		this.setProperties({
			ticketModel: this.ticketModel,
		});
		stubCurrentAccount(MOCK_CURRENT_ACCOUNT);
		stubCurrentUser(MOCK_CURRENT_USER);
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:store');
		this.owner.destroy('service:currentAccount');
	})

	test('it should render the list of normal alerts alone and should not render any archived alerts section', async function (assert) {
		this.server.createList('alert', ALERTS_CNT, { incidentId: this.ticketModel.id });

		await renderComponent();

		assert.ok(alertsTab.alertsListContainer.isPresent, 'Alerts list container is rendered as expected');
		assert.equal(alertsTab.alertsListContainer.alertList.length, ALERTS_CNT, 'Alerts list is rendered as expected');
		assert.equal(alertsTab.alertsContainer.count.text, 15, 'Alerts count is rendered as expected');

		assert.notOk(alertsTab.archivedAlertsContainer.title.isPresent, 'Archived Alerts header is not rendered as expected');
		assert.notOk(alertsTab.archivedAlertsContainer.count.isPresent, 'Archived Alerts count is not rendered as expected');
	});

	test('it should render alerts list tab with temp feature enabled', async function (assert) {
		this.server.createList('alert', ALERTS_CNT, { incidentId: this.ticketModel.id });
		stubCurrentAccount({ ...MOCK_CURRENT_ACCOUNT, temp_features: ['itom_dis_alert_inc'] });
		await renderComponent();
		assert.ok(alertsTab.alertsListContainer.isPresent, 'Alerts list container is rendered as expected');
		assert.equal(alertsTab.alertsListContainer.alertList.length, ALERTS_CNT, 'Alerts list is rendered as expected');
		assert.equal(alertsTab.alertsContainer.count.text, 15, 'Alerts count is rendered as expected');

		assert.notOk(alertsTab.archivedAlertsContainer.title.isPresent, 'Archived Alerts header is not rendered as expected');
		assert.notOk(alertsTab.archivedAlertsContainer.count.isPresent, 'Archived Alerts count is not rendered as expected');
	});

	test('it should render the list of archived alerts alone and empty message for normal alerts', async function (assert) {
		this.server.createList('alert', ALERTS_CNT, {
			incidentId: this.ticketModel.id,
			archived: true,
		});
		await renderComponent();
		assert.equal(alertsTab.archivedAlertsContainer.count.text, ALERTS_CNT, 'Archived Alerts count is rendered as expected');

		assert.ok(alertsTab.isEmptyMsgPresent, 'Empty Alerts image for normal alerts is rendered as expected');
		assert.ok(alertsTab.alertsContainer.title.isPresent, 'Normal Alerts header is rendered as expected');
		assert.notOk(alertsTab.alertsContainer.count.isPresent, 'Normal Alerts count is not rendered as expected');

	});

	test('it should detach the alert associated by freddy', async function (assert) {
		this.server.createList('alert', ALERTS_CNT, {
			incidentId: this.ticketModel.id,
			incidentAttachedBy: 'freddy',
		});
		const detachAlertIdx = 3;

		await renderComponent();

		const detachAlertId = alertsTab.alertsListContainer.alertList.objectAt(detachAlertIdx).alertId;
		await alertsTab.alertsListContainer.alertList.objectAt(detachAlertIdx).detachAlert();


		assert.ok(alertsTab.detachAlertModal.isPresent, 'Detach Alert Modal rendered as expected');
		assert.ok(alertsTab.detachAlertModalProceedBtn.isPresent, 'Detach Alert Modal action buttons rendered as expected');

		await alertsTab.detachAlertModalProceedBtn.click();
		await waitUntil(() => associateIncidentModal.existingIncidents.items.length > 0);
		associateIncidentModal.existingIncidents.items.objectAt(1).select.click();
		await waitUntil(() => associateIncidentModal.clickExistingIncidentAssociateBtn.isEnabled);
		await associateIncidentModal.clickExistingIncidentAssociateBtn.click();
		assert.notEqual(alertsTab.alertsListContainer.alertList.objectAt(detachAlertIdx).alertId, detachAlertId, "The alert has been detached succesfully")
		assert.notOk(alertsTab.detachAlertModalProceedBtn.isPresent, 'Detach Alert Modal action buttons closed as expected');
	});

	test('it should bulk detach the alert', async function (assert) {
		stubCurrentAccount({ ...MOCK_CURRENT_ACCOUNT, temp_features: ['itom_dis_alert_inc'] });
		this.server.createList('alert', ALERTS_CNT, {
			incidentId: this.ticketModel.id,
		});

		await renderComponent();
		await alertsTab.alertsListContainer.alertList.objectAt(0).selectAlert();
		await alertsTab.alertsListContainer.alertList.objectAt(1).selectAlert();
		assert.equal(alertsTab.alertsListContainer.alertList.length, ALERTS_CNT, 'Alerts list is rendered as expected');
		await alertsTab.alertsContainer.bulkDisassociateBtn.click();
		assert.ok(alertsTab.detachAlertModal.isPresent, 'Detach Alert Modal rendered as expected');
		await alertsTab.bulkDetachProceedBtn.click();
		assert.equal(alertsTab.alertsListContainer.alertList.length, ALERTS_CNT - 2, 'Alerts list is rendered as expected');

		await alertsTab.alertsListContainer.alertList.objectAt(0).selectAlert();
		await alertsTab.alertsContainer.bulkDisassociateBtn.click();
		await alertsTab.bulkDetachProceedBtn.click();
		assert.equal(alertsTab.alertsListContainer.alertList.length, ALERTS_CNT - 3, 'Alerts list is rendered as expected');

		await alertsTab.alertsContainer.selectAllAlerts();
		await alertsTab.alertsContainer.bulkDisassociateBtn.click();
		await alertsTab.bulkDetachProceedBtn.click();
		assert.ok(alertsTab.isEmptyMsgPresent, 'Empty alerts list is present');
	});

	test('it should fail bulk detach', async function (assert) {
		stubCurrentAccount({ ...MOCK_CURRENT_ACCOUNT, temp_features: ['itom_dis_alert_inc'] });
		const dangerFlashSpy = spyFlashMessage('danger');
		this.server.createList('alert', ALERTS_CNT, {
			incidentId: this.ticketModel.id,
		});

		this.server.apiError = true;

		await renderComponent();
		await alertsTab.alertsListContainer.alertList.objectAt(0).selectAlert();
		await alertsTab.alertsListContainer.alertList.objectAt(1).selectAlert();
		await alertsTab.alertsContainer.bulkDisassociateBtn.click();
		await alertsTab.bulkDetachProceedBtn.click();
		assert.ok(
			dangerFlashSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')),
			'Failure toast message is displayed as expected'
		);

		await alertsTab.alertsListContainer.alertList.objectAt(0).selectAlert();
		await alertsTab.alertsContainer.bulkDisassociateBtn.click();
		await alertsTab.bulkDetachProceedBtn.click();
		assert.ok(
			dangerFlashSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')),
			'Failure toast message is displayed as expected'
		);
	});

	test('it should fail detach', async function (assert) {
		stubCurrentAccount({ ...MOCK_CURRENT_ACCOUNT, temp_features: ['itom_dis_alert_inc'] });
		const dangerFlashSpy = spyFlashMessage('danger');
		this.server.createList('alert', ALERTS_CNT, {
			incidentId: this.ticketModel.id,
		});

		this.server.detachAlertFailed = true;

		await renderComponent();
		await alertsTab.alertsListContainer.alertList.objectAt(0).selectAlert();
		await alertsTab.alertsContainer.bulkDisassociateBtn.click();
		await alertsTab.bulkDetachProceedBtn.click();
		assert.ok(
			dangerFlashSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')),
			'Failure toast message is displayed as expected'
		);
	});

	test('it should bulk associate alert', async function (assert) {
		stubCurrentAccount({ ...MOCK_CURRENT_ACCOUNT, temp_features: ['itom_dis_alert_inc'] });
		this.server.createList('alert', ALERTS_CNT, {
			incidentId: this.ticketModel.id,
		});

		await renderComponent();
		await alertsTab.alertsListContainer.alertList.objectAt(0).selectAlert();
		await alertsTab.alertsListContainer.alertList.objectAt(1).selectAlert();
		await alertsTab.alertsContainer.bulkAssociateAnotherInc();
		assert.ok(associateIncidentModal.isPresent, 'Associate Incident Modal rendered as expected');
		await waitUntil(() => associateIncidentModal.existingIncidents.items.length > 0);
		associateIncidentModal.existingIncidents.items.objectAt(2).select.click();
		await waitUntil(() => associateIncidentModal.clickExistingIncidentAssociateBtn.isEnabled);
		await associateIncidentModal.clickExistingIncidentAssociateBtn.click();
		assert.equal(alertsTab.alertsListContainer.alertList.length, ALERTS_CNT - 2, 'Alerts list is rendered as expected after bulk associate');
	});

	test('it should select/deselect alerts', async function (assert) {
		stubCurrentAccount({ ...MOCK_CURRENT_ACCOUNT, temp_features: ['itom_dis_alert_inc'] });
		this.server.createList('alert', ALERTS_CNT, {
			incidentId: this.ticketModel.id,
		});

		await renderComponent();
		await alertsTab.alertsListContainer.alertList.objectAt(0).selectAlert();
		assert.ok(alertsTab.alertsListContainer.alertList.objectAt(0).isAlertSelected, 'First alert is selected as expected');
		await alertsTab.alertsListContainer.alertList.objectAt(0).selectAlert();
		assert.notOk(alertsTab.alertsListContainer.alertList.objectAt(0).isAlertSelected, 'First alert is de-selected as expected');

		await alertsTab.alertsContainer.selectAllAlerts();
		assert.ok(alertsTab.alertsContainer.isSelectAllAlertsChecked, 'Select all alerts checkbox is selected as expected');
		await alertsTab.alertsContainer.selectAllAlerts();
		assert.notOk(alertsTab.alertsContainer.isSelectAllAlertsChecked, 'Select all alerts checkbox is deselected as expected');
	});

	test('detach button should not enable for archived alerts even the alert is associated by freddy', async function (assert) {
		this.server.createList('alert', ALERTS_CNT, {
			incidentId: this.ticketModel.id,
			incidentAttachedBy: 'freddy',
			archived: true,
		});
		const detachAlertIdx = Math.ceil(Math.random() * ALERTS_CNT) - 1;

		await renderComponent();

		assert.ok(alertsTab.alertsListContainer.alertList.objectAt(detachAlertIdx).isDetachDisabled, 'Archived alert detach button is disabled as expected');
});

	test('it should not detach the alert when there is any error occured', async function (assert) {
		this.server.createList('alert', ALERTS_CNT, {
			incidentId: this.ticketModel.id,
			incidentAttachedBy: 'freddy',
		});
		await renderComponent();

		this.server.detachAlertFailed = true;
		const firstAlertId = alertsTab.alertsListContainer.alertList.objectAt(0).alertId;

		await alertsTab.alertsListContainer.alertList.objectAt(0).detachAlert();
		await alertsTab.detachAlertModalProceedBtn.click();

		assert.equal(alertsTab.alertsListContainer.alertList.objectAt(0).alertId, firstAlertId, "first alert detachment failed")
		assert.notOk(alertsTab.detachAlertModalProceedBtn.isPresent, 'Detach Alert Modal action buttons rendered as expected');
	});

	test('it should partially detach alert from incident', async function (assert) {
		const dangerFlashSpy = spyFlashMessage('danger');
		stubCurrentAccount({ ...MOCK_CURRENT_ACCOUNT, temp_features: ['itom_dis_alert_inc'] });
		this.server.createList('alert', ALERTS_CNT, { incidentId: this.ticketModel.id });
		await renderComponent();

		await alertsTab.alertsListContainer.alertList.objectAt(0).selectAlert();
		await alertsTab.alertsListContainer.alertList.objectAt(1).selectAlert();

		this.server.partialError = true;

		await alertsTab.alertsContainer.bulkDisassociateBtn.click();
		await alertsTab.bulkDetachProceedBtn.click();

		assert.ok(dangerFlashSpy.calledWithExactly(this.intl.t('fs.ams.bulk_actions.failure.disassociate_cnt_alert', { alert_count: 1 })), 'Failure toast message is displayed as expected');
		assert.equal(alertsTab.alertsListContainer.alertList.length, ALERTS_CNT - 1, 'One alert is detached successfully as expected');
	});
});
