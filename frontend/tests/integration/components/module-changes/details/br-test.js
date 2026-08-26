import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

// pages
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import PropertyFormConfig from 'freshservice/tests/pages/components/module-changes/details/property-form';

// setups
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirageTracker } from 'freshservice/tests/lib/utils';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

const TEST_ACCOUNT = {
	temp_features: [],
	features: ['itil_modules', 'business_rules'],
	isSingleWsMode: false,
	isMultiWorkspaceMode: true
};

const TEST_USER = {
	isAdmin: true,
	scoped_privileges: { 0: ['edit_changes', 'view_changes', 'manage_changes'], 1: [], 2: [], 3: [] },
	privileges: ['manage_changes', 'view_changes', 'create_changes'],
	language: 'en',
	preferences: { shortcuts_enabled: true },
	userData: { privileged_workspaces: { create_changes: [1] } }
}

const PLANNING_FIELD = {
	image: '<div><img src="https://attachment.freshcmdb.com/inline/attachment?token=eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.eyJpZCI6MTA2MDM2NywiZG9tYWluIjoicHJvYmxlbXRlc3RkYXRhZHVtcC5mcmVzaGNtZGIuY29tIiwidHlwZSI6MX0.2tKqNcWSTzaVmhEusNeWujqfTg1_lxLxaPLTc9RvyEk" style="width: auto;" class="fr-fil fr-dib" data-id="1060367"></div>',
	response: {
	  id: 20,
	  //eslint-disable-next-line
	  description: '<div><img data-id=\"1060367\" class=\"fr-fil fr-dib\" style=\"width: auto;\" src=\"https://attachment.freshcmdb.com/inline/attachment?token=eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.eyJpZCI6MTA2MDM2NywiZG9tYWluIjoicHJvYmxlbXRlc3RkYXRhZHVtcC5mcmVzaGNtZGIuY29tIiwidHlwZSI6MX0.2tKqNcWSTzaVmhEusNeWujqfTg1_lxLxaPLTc9RvyEk\"></div>',
	  description_text: '',
	  attachments: [],
	  change_id: 2,
	  name: 'backout_plan'
	}
}

module('Integration | Component | module-changes/details/br-test', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		this.store = this.owner.lookup('service:store');
		this.store.pushPayload({ workspace: [this.server.create('workspace')] });

		this.server.create('change');
		this.model = await this.store.findRecord('change', 1);

		this.server.loadFixtures('users');
		this.server.loadFixtures('requesters');
		this.server.loadFixtures('agents_groups');
	});

	hooks.afterEach(function () {
		this.store.unloadAll('change');
		this.owner.destroy('service:store');
		this.owner.destroy('service:current-user');
	});

	async function renderComponent() {
		await render(hbs`<ModuleChanges::Details @model={{this.model}}/>`);
	}

	test('Should throw custom BR error if planning field is empty and Should not throw custom BR error if planning field has image content alone when updating change', async function(assert) {
		setupMirageTracker(this.server);

		let errorFlash = spyFlashMessage("danger");

		let rule = this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			is_reversible: false,
			is_validation: true,
			condition_data: { all: [{ name: 'backout_plan', operator: 'is_empty', evaluate_on: 'current_entity' }] },
			action_data: { action: [{ name: ['Please add Backout Plan'], property: 'message' }] }
		});

		this.server.get('/api/_/ws/:id/business_rules', () => ({ business_rules: [rule] }));
		this.server.get('/api/_/changes/:id/planning-fields', () => ({ change_planning_fields: [] }));
		this.server.post('/api/_/changes/:id/planning-fields', () => ({ change_planning_field: PLANNING_FIELD.response }));

		await renderComponent();
		await FormFields.selectSingle('status', '2');
		await PropertyFormConfig.update();

		assert.ok(errorFlash.calledWith(['Please add Backout Plan']));

		await FormFields.openPlanningFieldAndFillValue({
			fieldName: 'planning-field-backout_plan',
			name: 'backout_plan',
			value: PLANNING_FIELD.image,
			custom: true,
			store: this.store,
			moduleName: 'change'
		});
		await PropertyFormConfig.update();

		let requests = this.server.pretender.handledRequests;
		// last change update API call
		assert.equal(requests[0].status, 200);
	});

	test('Should not send attachment ids if attachment is disabled by BR in change update', async function(assert) {
		setupMirageTracker(this.server);

		let rule = this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			condition_data: { 'all': [{ 'name': 'status', 'value': '2', 'operator': 'is', 'evaluate_on': 'current_entity' }] },
			action_data: { 'action': [{ 'name': ['attachment_ids'], 'property': 'disable' }] }
		});

		this.server.get('/api/_/ws/:id/business_rules', () => ({ business_rules: [rule] }));

		await renderComponent();
		await FormFields.selectSingle('status', '2');
		await PropertyFormConfig.update();

		let requests = this.server.pretender.handledRequests;
		requests = requests.filter(x => x.url.includes('/api/_/changes/1') && x.method === 'PUT');

		assert.notOk('attachments' in JSON.parse(requests[0].requestBody));
	});

	test('Should not send selected choice set in model when choice is not present in dropdown during change update', async function(assert) {
		this.server.fieldsConfig = {
			renderCustomFields: true,
			overrideFieldConfig: {
				custom_dropdown: { choices: [{ id: 1, value: 'A', label: 'A', display_id: 1 }] }
			}
		}

		setupMirageTracker(this.server);

		let rule = this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			condition_data: { 'all': [{ 'name': 'risk', 'value': '4', 'operator': 'is', 'evaluate_on': 'change' }] },
			action_data: { 'action': [{ 'name': [''], 'values': [1], 'property': 'remove' }] }
		});

		const CUSTOM_DATA = {
			custom_fields: {
				['customFields.custom_dropdown']: 'A'
			}
		}

		this.server.get('/api/_/ws/:id/business_rules', () => ({ business_rules: [rule] }));

		await renderComponent();
		await PropertyFormConfig.fillCustomText('test');
		await FormFields.selectSingle('risk', '3');
		await PropertyFormConfig.update();

		let requests = this.server.pretender.handledRequests;
		requests = requests.filter(x => x.url.includes('/api/_/changes/1') && x.method === 'PUT');
		let reqBody = JSON.parse(requests[0].requestBody);

		assert.equal(reqBody.custom_fields['customFields.custom_dropdown'], null);
	});

	test('Should not send selected choice set in model when choice is not present in nested dropdown during change update', async function(assert) {
		this.server.fieldsConfig = {
			renderCustomFields: true,
			overrideFieldConfig: {
				nested_field: { customName: 'nested_field', traits: ['withCustomNameTrait'] }
			}
		}

		setupMirageTracker(this.server);

		let rule = this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			condition_data: { 'all': [{ 'name': 'risk', 'value': '4', 'operator': 'is', 'evaluate_on': 'change' }] },
			action_data: { 'action': [{ 'name': [`customFields.nested_field`], 'values': [1], 'property': 'remove' }] }
		});

		const CUSTOM_DATA = {
			custom_fields: {
				['nested_field']: 'Hardware',
				['nested_field_1']: 'Computer',
				['nested_field_2']: 'Mac'
			}
		}

		this.server.get('/api/_/ws/:id/business_rules', () => ({ business_rules: [rule] }));

		await renderComponent();
		await PropertyFormConfig.fillCustomText('test');
		await FormFields.selectSingle('risk', '3');
		await PropertyFormConfig.update();

		let requests = this.server.pretender.handledRequests;
		requests = requests.filter(x => x.url.includes('/api/_/changes/1') && x.method === 'PUT');
		let reqBody = JSON.parse(requests[0].requestBody);

		assert.equal(reqBody.custom_fields['nested_field'], null);
		assert.equal(reqBody.custom_fields['nested_field_1'], null);
		assert.equal(reqBody.custom_fields['nested_field_2'], null);
	});
});
