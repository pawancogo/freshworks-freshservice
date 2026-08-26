import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from "sinon";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import FieldMapper from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/manage-integrations/payload-mapping/field-mapper';

const TEST_USER = {
	privileges: ['manage_ci', 'view_alerts', 'manage_alerts', 'configure_alert_management'],
	preferences: { shortcuts_enabled: false },
	scoped_privileges: { 0: ['manage_ci', 'delete_ci'], 1: [], 2: [], 3: [] }
};

const TEST_ACCOUNT = {
	features: ['service_awareness', 'alert_management'],
	temp_features: [],
	isSingleWsMode: false,
	currentWorkspaceId: 1
};

async function renderComponent(payload, mappings, fieldKey, multiple = false, required = false, mandatoryFields = {}) {
	const record = this.server.create('integration', {
		sourceName: 'Webhook',
		source_id: 5,
		mandatory_fields: mandatoryFields,
		payload: payload,
		payload_labels: payload,
		payload_mappings: mappings,
	}, 'withVersion2');
	if (multiple){
		this.field = { key: fieldKey, name: 'fs.ams.list.subject', required, allows_multiple: multiple };
	} else {
		this.field = { key: fieldKey, name: 'fs.ams.list.subject', required, allows_multiple: multiple };
	}

	const integration = await this.store.findRecord('integration', record.id);
	this.setProperties({
		model: integration,
		navigateToAdvancedSettings: this.stub,
		navigateToIntegrationsList: this.stub
	});

	await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::ManageIntegrations::PayloadMapping::FieldMapper
		@payloadMappings    = {{this.model.payloadMappings}}
		@previewContentHash = {{this.model.payloadLabels}}
		@field              = {{this.field}}
		@mandatoryFields		= {{this.model.mandatoryFields}}
		@isDefaultIntegration = {{true}}
	/>`);
}

module("Integration | Component | admin | itom | alert-integrations | manage-integrations | payload-mapping | field-mapper", function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		this.store = this.owner.lookup("service:store");
		this.server.loadFixtures('sources');
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
		this.stub = sinon.stub();

		// eslint-disable-next-line ember/no-private-routing-service
		this.router = this.owner.lookup('router:main');
		this.router.currentRoute = {
			queryParams: {}
		};
		this.router.setupRouter();
	});

	test("renders field mapper", async function (assert) {
		await renderComponent.call(this, { test_key: 100 }, {
			message: { fields: [{source: null}] }
		}, 'message');
		assert.ok(FieldMapper.isVisible, 'Field mapper should be visible');
	});

	test("renders field mapper with a label", async function (assert) {
		await renderComponent.call(this, { test_key: 100 }, { message: { fields: [{source: 'test_key'}] }}, 'message');
		assert.equal(FieldMapper.selectedLabels.length, 1, 'Field mapper should have one selected label');
		assert.equal(FieldMapper.selectedLabels[0].text, 'test_key', 'renders correct label');
	});

	test("adds field mapper label", async function (assert) {
		await renderComponent.call(this, { test_key: 100 }, { message: { fields: [{source: null}] }}, 'message');
		await FieldMapper.addFieldBtn.click();
		assert.ok(FieldMapper.fieldSelectorModal.isVisible, 'Field selector modal should be visible');
		await FieldMapper.fieldSelectorModal.label[0].click();
		assert.equal(FieldMapper.selectedLabels.length, 1, 'Field mapper should have one selected label');
		assert.equal(FieldMapper.selectedLabels[0].text, 'test_key', 'renders correct label');
	});

	test("should remove label from field mapper", async function (assert) {
		await renderComponent.call(this, { test_key: 100 }, { message: { fields: [{source: null}] }}, 'message');
		await FieldMapper.addFieldBtn.click();
		await FieldMapper.fieldSelectorModal.label[0].click();
		assert.equal(FieldMapper.selectedLabels.length, 1, 'Field mapper should have one selected label');
		await FieldMapper.selectedLabels[0].removeLabel();
		assert.equal(FieldMapper.selectedLabels.length, 0, 'Field mapper should have no selected labels after removal');
	});

	test("should render multiple label field", async function (assert) {
		await renderComponent.call(this, { hello: 100, world: 200 }, {
			additional_info: [{ fields: [{source: 'hello'}] }, { fields: [{source: 'world'}] }]
		}, 'additional_info', true);
		assert.equal(FieldMapper.selectedLabels.length, 2, 'Field mapper should have two selected label');
		await FieldMapper.selectedLabels[0].removeLabel();
		assert.equal(FieldMapper.selectedLabels.length, 1, 'Field mapper should have no selected labels after removal');
	});

	test("should render add additional label", async function (assert) {
		await renderComponent.call(this, { hello: 100, world: 200 }, {
			additional_info: [{ fields: [{source: 'hello'}] }]
		}, 'additional_info', true);
		await FieldMapper.addFieldBtn.click();
		assert.equal(FieldMapper.selectedLabels.length, 1, 'Field mapper should have one selected label');
		await FieldMapper.fieldSelectorModal.label[1].click();
		assert.equal(FieldMapper.selectedLabels.length, 2, 'Field mapper should have two selected label');
		assert.equal(FieldMapper.selectedLabels[1].text, 'world', 'renders correct label for additional info');
	});

	test("should render mandatory fields without remove option", async function (assert) {
		await renderComponent.call(this, { hello: 100, world: 200 }, {
			message: { fields: [{source: 'hello'}] }
		}, 'message', false, false, { payload: { message: ['hello'] } });
		assert.equal(FieldMapper.selectedLabels[0].label, 'hello', 'renders correct label for mandatory field');
		assert.true(FieldMapper.selectedLabels[0].removeLabelHidden, 'Remove label icon should not be visible for mandatory field');
	});

	test("should add tags", async function (assert) {
		await renderComponent.call(this, { hello: 100, world: 200 }, { tags: [] }, 'tags', true, false);
		await FieldMapper.addFieldBtn.click();
		await FieldMapper.fieldSelectorModal.label[0].click();
		await FieldMapper.fieldSelectorModal.label[1].click();
		assert.equal(FieldMapper.selectedLabels.length, 2, 'Field mapper should have two selected label');
	});

	test("should remove tags", async function (assert) {
		await renderComponent.call(this, { hello: 100, world: 200 }, { tags: [] }, 'tags', true, false);
		await FieldMapper.addFieldBtn.click();
		await FieldMapper.fieldSelectorModal.label[0].click();
		await FieldMapper.fieldSelectorModal.label[1].click();
		assert.equal(FieldMapper.selectedLabels.length, 2, 'Field mapper should have two selected label');
		await FieldMapper.selectedLabels[1].removeLabel();
		await FieldMapper.selectedLabels[0].removeLabel();
		assert.equal(FieldMapper.selectedLabels.length, 0, 'Field mapper should have no selected labels');
	});
});
