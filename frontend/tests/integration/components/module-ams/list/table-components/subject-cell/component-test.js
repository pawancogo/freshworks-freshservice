import { module, skip, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, triggerEvent, waitUntil } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { A } from '@ember/array';
import sinon from 'sinon';

import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import subjectCell from 'freshservice/tests/pages/components/module-ams/list/table-components/subject-cell';

module('Integration | Component | module-ams | list/table-components/subject-cell', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	async function setupModel(data = {}, traits = []) {
		const record = this.server.create('alert', data, ...traits);
		const alert = await this.store.findRecord('alert', record.id);
		this.set('alert', alert);
	}

	const STUB_USER = {
		isAgent: true,
		preferences: { alert_ui_preference: 'table', shortcuts_enabled: true },
		privileges: ['view_alerts', 'manage_alerts']
	};

	const STUB_ACCOUNT = {
		features: ["alert_management"]
	};

	hooks.beforeEach(function () {
		this.set('store', this.owner.lookup('service:store'));
		stubCurrentUser(STUB_USER);
		stubCurrentAccount(STUB_ACCOUNT);
		this.server.loadFixtures('sources');
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:store');
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleAms::List::TableComponents::SubjectCell
				@row = {{this.alert}}
				@options = {{hash module='alert'}}/>{{!-- Reason for passing via options : Compatible with ember-table-component invocation --}}
		`);
	}

	test('it renders', async function (assert) {
		await setupModel.call(this);
		await renderComponent();

		assert.ok(this.element.innerText.trim().includes(this.alert.subject), 'Alert subject rendered');
		assert.ok(this.element.innerText.trim().includes(this.alert.id), 'Alert id rendered');
	});

	skip('should show corresponding alert details on hovering the subject and hide after mouse leaves the subject cell', async function (assert) {
		await setupModel.call(this, {}, ['withSuppressed']);
		await renderComponent();

		await subjectCell.hoverSubjectCell();
		assert.ok(subjectCell.subjectPopover.isVisible, 'Subject popover is visible');
		assert.ok(subjectCell.description.isVisible, 'Description is visible');
		assert.equal(subjectCell.integrationName, this.alert.integrationName, 'Integration name is correct');
		assert.ok(subjectCell.isAlertSuppressedIconVisible, "Suppressed icon is visible");
		await subjectCell.hoverAwaySubjectCell();
		assert.ok(subjectCell.subjectPopover.isHidden, 'Subject popover is not visible');
	});

	test('should show no description text when alert doesn\'t have subject', async function (assert) {
		await setupModel.call(this,{},['withNoSubject']);
		await renderComponent();

		await subjectCell.hoverSubjectCell();
		assert.ok(subjectCell.subjectPopover.isVisible, 'Subject popover is visible');
		assert.notOk(subjectCell.isAlertSuppressedIconVisible, "Suppressed icon is not present");
		assert.ok(subjectCell.description.isNoDescriptionVisible, 'Description is not available');
		assert.equal(subjectCell.description.text, t('fs.ams.no_description'), "No description text is rendered")
	})

	test('should show suppression icon when alert is suppressed', async function (assert) {
		await setupModel.call(this,{},['withSuppressed']);

		await renderComponent();
		assert.ok(subjectCell.isAlertSuppressedIconVisible);
	});

	test('handlePopoverHide cancels fetch task and resets cell index state', async function (assert) {
		await setupModel.call(this, {});

		const integrationService = this.owner.lookup('service:alert-integration');
		sinon.stub(integrationService.getIntegrationWithIds, 'perform').resolves(A([{ sourceId: 1 }]));
		sinon.stub(this.alert, 'reload').resolves(this.alert);

		await renderComponent();
		await triggerEvent('[data-test-id="subject-card-wrapper"]', 'mouseenter');

		const alertsService = this.owner.lookup('service:alerts');
		await waitUntil(() => !!alertsService.subjectCellCardComponentRef, { timeout: 5000 });

		const componentRef = alertsService.subjectCellCardComponentRef;
		const cancelStub = sinon.stub(componentRef.fetchLatestNote, 'cancelAll');
		const cardAttribute = { target: document.querySelector('[data-test-id="subject-card-wrapper"]') };
		componentRef.tooltipAttr = cardAttribute;
		componentRef.isDataLoaded = true;

		componentRef.handlePopoverHide(cardAttribute);

		assert.true(cancelStub.calledOnce, 'Latest note fetch task cancellation is triggered on popover hide');
		assert.strictEqual(componentRef.tooltipAttr, null, 'Tooltip attribute is reset on popover hide');
		assert.false(componentRef.isDataLoaded, 'Data loaded flag is reset on popover hide');
		assert.strictEqual(alertsService.subjectCellCardComponentRef, null, 'Subject cell component reference is cleared on popover hide');
	});

	test('D42 hover reload syncs assets from business service ids', async function (assert) {
		stubCurrentAccount({
			features: ['alert_management'],
			isD42Enabled: true
		});

		await setupModel.call(this, {});
		this.alert.businessServiceIds = [{ id: 101 }, { id: 102 }];

		const serviceOne = this.store.createRecord('service', { id: '101', name: 'Business Service 101' });
		const serviceTwo = this.store.createRecord('service', { id: '102', name: 'Business Service 102' });

		const integrationService = this.owner.lookup('service:alert-integration');
		const servicesService = this.owner.lookup('service:services');
		sinon.stub(integrationService.getIntegrationWithIds, 'perform').resolves(A([{ sourceId: 1 }]));
		const businessServicesStub = sinon.stub(servicesService.getD42BusinessServiceDetails, 'perform').resolves([serviceOne, serviceTwo]);
		sinon.stub(this.alert, 'reload').resolves(this.alert);

		await renderComponent();
		await triggerEvent('[data-test-id="subject-card-wrapper"]', 'mouseenter');

		await waitUntil(() => businessServicesStub.called, { timeout: 5000 });

		assert.true(businessServicesStub.calledWith('101,102'), 'Business services are fetched with alert business service ids');
		assert.deepEqual(this.alert.assets.mapBy('id'), ['101', '102'], 'Alert assets are replaced with mapped D42 business services after reload');
	});

	test('non D42 hover reload does not sync assets from business service ids', async function (assert) {
		stubCurrentAccount({
			features: ['alert_management'],
			isD42Enabled: false
		});

		await setupModel.call(this, {});
		this.alert.businessServiceIds = [{ id: 101 }, { id: 102 }];

		const existingServiceOne = this.store.createRecord('service', { id: '501', name: 'Existing Service 501' });
		const existingServiceTwo = this.store.createRecord('service', { id: '502', name: 'Existing Service 502' });
		this.alert.assets.clear();
		this.alert.assets.pushObjects([existingServiceOne, existingServiceTwo]);

		const integrationService = this.owner.lookup('service:alert-integration');
		const servicesService = this.owner.lookup('service:services');
		sinon.stub(integrationService.getIntegrationWithIds, 'perform').resolves(A([{ sourceId: 1 }]));
		const businessServicesStub = sinon.stub(servicesService.getD42BusinessServiceDetails, 'perform');
		const reloadStub = sinon.stub(this.alert, 'reload').resolves(this.alert);

		await renderComponent();
		await triggerEvent('[data-test-id="subject-card-wrapper"]', 'mouseenter');

		await waitUntil(() => reloadStub.called, { timeout: 5000 });

		assert.false(businessServicesStub.called, 'D42 business services sync is not called for non D42 accounts');
		assert.deepEqual(this.alert.assets.mapBy('id'), ['501', '502'], 'Existing assets remain unchanged for non D42 hover reload');
	});

	test('D42 hover reload clears assets when business service ids are empty', async function (assert) {
		stubCurrentAccount({
			features: ['alert_management'],
			isD42Enabled: true
		});

		await setupModel.call(this, {});
		this.alert.businessServiceIds = [];

		const preloadedService = this.store.createRecord('service', { id: '909', name: 'Preloaded Service' });
		this.alert.assets.pushObject(preloadedService);

		const integrationService = this.owner.lookup('service:alert-integration');
		const servicesService = this.owner.lookup('service:services');
		sinon.stub(integrationService.getIntegrationWithIds, 'perform').resolves(A([{ sourceId: 1 }]));
		const businessServicesStub = sinon.stub(servicesService.getD42BusinessServiceDetails, 'perform');
		sinon.stub(this.alert, 'reload').resolves(this.alert);

		await renderComponent();
		await triggerEvent('[data-test-id="subject-card-wrapper"]', 'mouseenter');

		await waitUntil(() => this.alert.assets.length === 0, { timeout: 5000 });

		assert.false(businessServicesStub.called, 'Business services API is not called when no business service ids are present');
		assert.equal(this.alert.assets.length, 0, 'Alert assets are cleared when business service ids are empty');
	});

	test('hover reload failure shows generic error flash message', async function (assert) {
		stubCurrentAccount({
			features: ['alert_management'],
			isD42Enabled: true
		});

		await setupModel.call(this, {});

		const integrationService = this.owner.lookup('service:alert-integration');
		const flashMessages = this.owner.lookup('service:flash-messages');
		sinon.stub(integrationService.getIntegrationWithIds, 'perform').resolves(A([{ sourceId: 1 }]));
		sinon.stub(this.alert, 'reload').rejects();
		const flashStub = sinon.stub(flashMessages, 'danger');

		await renderComponent();
		await triggerEvent('[data-test-id="subject-card-wrapper"]', 'mouseenter');

		await waitUntil(() => flashStub.called, { timeout: 5000 });

		assert.true(flashStub.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'Reload errors are handled with generic flash message');
	});

});
