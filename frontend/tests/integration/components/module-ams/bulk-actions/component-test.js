import { test, module } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitUntil } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { A } from '@ember/array';
import { setupMirage } from 'ember-cli-mirage/test-support';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import page from 'freshservice/tests/pages/components/module-ams/bulk-actions';

const TEST_ACCOUNT = {
	temp_features: ['mim_impacts_on_ams'],
	isMultiWorkspaceMode: true,
};
module('Integration | Component | module-ams | bulk-actions', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	async function setupModel(count, data = {}, traits = []) {
		let selectedRows;
		if (count > 1) {
			this.server.createList('alert', count, data, ...traits);
			const records = await this.store.findAll('alert');
			selectedRows = A([...records.toArray()]);
		} else {
			const record = this.server.create('alert', data, ...traits);
			selectedRows = await this.store.findRecord('alert', record.id);
		}
		this.setProperties({
			selectedRows,
			enabled: true,
		});
	}

	async function renderComponent() {
		await render(hbs`<ModuleAms::BulkActions
			@enabled									  = {{this.enabled}}
			@dropdownHorizontalPosition = 'left'
			@model 								 		  = {{this.selectedRows}}
			@showResolve								= {{true}}
		/>`);
	}

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentUser();
		stubCurrentAccount(TEST_ACCOUNT);
		this.server.loadFixtures('tickets');
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
		this.owner.destroy('service:store');
	});

	test('Should restore the archived alert', async function (assert) {
		await setupModel.call(this, 1, {}, ['withArchived']);
		await renderComponent();

		assert.ok(page.unarchiveButton.isVisible, 'Unarchive button is visible');
		await page.unarchiveButton.click();
		assert.ok(page.unarchiveModal.isVisible, 'Unarchive modal is shown when unarchive button is clicked');
		await page.unarchiveModal.cancelButton.click();
		assert.notOk(page.unarchiveModal.isVisible, 'Unarchive modal is not shown after cancel button is clicked');
		await page.unarchiveButton.click();
		await page.unarchiveModal.submitButton.click();
		assert.notOk(page.unarchiveButton.isVisible, 'Unarchive button is not visible after submit button is clicked');
	});

	test('should successfully delete the alert', async function (assert) {
		await setupModel.call(this, 1);
		this.router = this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');
		await renderComponent();

		assert.ok(page.deleteButton.isVisible,'delete button is visible');
		await page.deleteButton.click();
		assert.ok(page.deleteModal.isVisible, 'Delete modal is shown when delete button is clicked');
		await page.deleteModal.cancelButton.click();
		assert.notOk(page.deleteModal.isVisible, 'Delete modal is not shown after cancel button is clicked');
		await page.deleteButton.click();
		await page.deleteModal.submitButton.click();
		assert.notOk(page.deleteModal.isVisible, 'Delete modal is not shown after submit button is clicked');
		assert.ok(this.router.transitionTo.calledOnce, 'transitionTo should be called once');
		assert.ok(this.router.transitionTo.calledWith('alerts.view'), 'transitionTo should be called with "alerts.view"');
	});

	test('should able to suppress an alert', async function (assert) {
		await setupModel.call(this, 1);
		await renderComponent();

		assert.ok(page.bulkActionOptions);
		assert.ok(page.bulkActionOptions.toggleSuppressBtn.isPresent);
		assert.equal(page.bulkActionOptions.toggleSuppressBtn.text, t('fs.ams.details.suppress'), 'The text of the Suppress button is "Suppress" because the alert has not been suppressed yet');
		await page.bulkActionOptions.toggleSuppressBtn.click();
		assert.equal(page.bulkActionOptions.toggleSuppressBtn.text, t('fs.ams.details.unsuppress'), 'The text of the Suppress button changes to "Unsuppress" after the alert is suppressed');
	})

	test('should be able to unsuppress an alert', async function (assert) {
		await setupModel.call(this, 1, {}, ['withSuppressed']);
		await renderComponent();

		assert.ok(page.bulkActionOptions);
		assert.ok(page.bulkActionOptions.toggleSuppressBtn.isPresent);
		assert.equal(page.bulkActionOptions.toggleSuppressBtn.text, t('fs.ams.details.unsuppress'), 'The text of the Suppress button is "Unsuppress" because the alert has been suppressed');
		await page.bulkActionOptions.toggleSuppressBtn.click();
		assert.equal(page.bulkActionOptions.toggleSuppressBtn.text, t('fs.ams.details.suppress'), 'The text of the Suppress button changes to "Suppress" after the alert is unsuppressed');
	});

	test('"should fail when trying to suppress an alert"', async function (assert) {
		await setupModel.call(this, 1);
		this.server.apiFailed = true;
		await renderComponent();

		assert.ok(page.bulkActionOptions);
		assert.ok(page.bulkActionOptions.toggleSuppressBtn.isPresent);
		assert.equal(page.bulkActionOptions.toggleSuppressBtn.text, t('fs.ams.details.suppress'), 'The text of the Suppress button is "Suppress" because the alert has not been suppressed yet');
		await page.bulkActionOptions.toggleSuppressBtn.click();
		assert.equal(page.bulkActionOptions.toggleSuppressBtn.text, t('fs.ams.details.suppress'), 'The text of the Suppress button should not change to "Unsuppress" as suppress action failed');
		this.server.apiFailed = false;
	})


	test('Should be capable of suppressing an array of alerts.', async function (assert) {
		await setupModel.call(this, 2);
		await renderComponent();

		assert.ok(page.bulkActionOptions);
		assert.ok(page.bulkActionOptions.toggleSuppressBtn.isPresent);
		assert.equal(page.bulkActionOptions.toggleSuppressBtn.text, t('fs.ams.details.suppress'), 'The text of the Suppress button is "Suppress" because the alert has not been suppressed yet');
		await page.bulkActionOptions.toggleSuppressBtn.click();
		assert.ok(page.bulkActionOptions.toggleSuppressBtn.isDisabled);
		assert.equal(page.bulkActionOptions.toggleSuppressBtn.text, t('fs.ams.details.suppress'), 'The text of the Suppress button changes to "Unsuppress" after the alert is suppressed');
	})
	
	test('should associate alert to incident', async function (assert) {
		const successFlashSpy = spyFlashMessage('success');
		await setupModel.call(this, 1);
		await renderComponent();
		page.clickAssociateInc();
		await waitUntil(() => page.existingIncidents.items.length > 0);
		page.existingIncidents.items.objectAt(1).select.click();
		await waitUntil(() => page.clickExistingIncidentAssociateBtn.isEnabled);
		await page.clickExistingIncidentAssociateBtn.click();
		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.ams.bulk_actions.success.associate_alert', { alert_count: 1 })), 'Success toast message is displayed as expected');
	});
	
	test('should associate alert to incident - partial success', async function (assert) {
		const dangerFlashSpy = spyFlashMessage('danger');
		await setupModel.call(this, 2, { incidentType: 'incident' });
		await renderComponent.call(this);
		page.clickAssociateInc();
		await waitUntil(() => page.existingIncidents.items.length > 0);
		page.existingIncidents.items.objectAt(1).select.click();
		await waitUntil(() => page.clickExistingIncidentAssociateBtn.isEnabled);
		this.server.partialError = true;
		await page.clickExistingIncidentAssociateBtn.click();
		assert.ok(dangerFlashSpy.calledWithExactly(this.intl.t('fs.ams.bulk_actions.failure.associated_cnt_alert', { ids: [1] }), { timeout: 10000 }), 'Failure toast message is displayed as expected');
	});
});
