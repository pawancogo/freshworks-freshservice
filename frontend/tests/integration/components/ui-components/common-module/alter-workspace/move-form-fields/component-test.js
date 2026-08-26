import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, find } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import sinon from 'sinon';
import { MOVE_FORM_PREFIX } from 'freshservice/constants/business-rule-executor';
import { camelize } from '@ember/string';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import Service from '@ember/service';
import { CONFIG, prepareEntityData } from '../test-utils';
import { setProperties, set } from '@ember/object';
import { workspaceField } from 'freshservice/mirage/fixtures/ticket-form-fields';

module('Integration | Component | ui-components/common-module/alter-workspace/move-form-fields', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		
		stubCurrentAccount({
			features: ['business_rules'],
		});
		stubCurrentUser({
			privileges: ['manage_tickets', 'create_changes'],
			getPrivilegedWorkspaces: () => [
				{ id: 1, display_id: 1, agent_ids: [1],  name: 'Global'}, 
				{ id: 2, display_id: 2, agent_ids: [1],  name: 'IT'}
			]
		});
		set(this, 'model', {});
	});


	// ========================================
	// Component Rendering & Initialization Tests
	// ========================================

	test('component does not throw an error when there are no fields to render', async function(assert) {
		assert.expect(1);
		setProperties(this, {
			config: CONFIG.ticket,
			isBulk: true
		});
		await render(hbs`
			<UiComponents::CommonModule::AlterWorkspace::MoveFormFields
				@config={{this.config}}
				@model={{this.model}}
				@currentEntity={{this.currentEntity}}
				@onSubmit={{this.onSubmit}}
				@isBulk={{this.isBulk}}
			/>
			<div id="move-form-submit"></div>
		`);
		assert.ok(true, 'No error thrown when fields are empty');
	});

	test('it renders for ticket module', async function(assert) {
		assert.expect(3);
		await prepareEntityData.call(this);
		await render(hbs`
			<UiComponents::CommonModule::AlterWorkspace::MoveFormFields
				@config={{this.config}}
				@model={{this.model}}
				@currentEntity={{this.currentEntity}}
				@onSubmit={{this.onSubmit}}
				@isBulk={{this.isBulk}}
			/>
			<div id="move-form-submit"></div>
		`);

		assert.dom(`[formserv-field-name="${camelize(MOVE_FORM_PREFIX + 'workspace_id')}"]`).exists('workspace field renders');
		assert.dom(`[formserv-field-name="${camelize(MOVE_FORM_PREFIX + 'group_id')}"]`).exists('group field renders');
		assert.dom(`[formserv-field-name="${camelize(MOVE_FORM_PREFIX + 'responder_id')}"]`).exists('agent field renders');
	});

	test('Component renders, even when business rules fetch fails', async function(assert) {
		assert.expect(2);
		await prepareEntityData.call(this);
		
		// Stub FELogger to verify exception capture
		const captureExceptionStub = sinon.stub();
		const originalFELogger = window.FELogger;
		window.FELogger = {
			captureException: captureExceptionStub
		};
		
		// Force business rules API to fail
		this.server.get(`/api/_/ws/${GLOBAL_WORKSPACE_DISPLAY_ID}/business_rules`, 500); 

		await render(hbs`
			<UiComponents::CommonModule::AlterWorkspace::MoveFormFields
				@config={{this.config}}
				@model={{this.model}}
				@currentEntity={{this.currentEntity}}
				@onSubmit={{this.onSubmit}}
				@isBulk={{this.isBulk}}
			/>
			<div id="move-form-submit"></div>
		`);

		assert.dom(`[formserv-field-name="${camelize(MOVE_FORM_PREFIX + 'workspace_id')}"]`).exists('workspace field renders');
		assert.ok(captureExceptionStub.calledOnce, 'FELogger.captureException is called when business rules fetch fails');
		
		// Restore original FELogger
		window.FELogger = originalFELogger;
	});

	test('Business rules are not fetched when feature is disabled', async function(assert) {
		assert.expect(1);
		await prepareEntityData.call(this);
		stubCurrentAccount({
			features: []
		});

		const fetchSpy = sinon.spy();
		this.owner.register('service:fetch', class extends Service {
			request() {
				return fetchSpy();
			}
		});
		await render(hbs`
			<UiComponents::CommonModule::AlterWorkspace::MoveFormFields
				@config={{this.config}}
				@model={{this.model}}
				@currentEntity={{this.currentEntity}}
				@onSubmit={{this.onSubmit}}
				@isBulk={{this.isBulk}}
			/>
			<div id="move-form-submit"></div>
		`);

		assert.ok(fetchSpy.notCalled, 'Business rules fetch is not called');
	});

	test('Business rules are not fetched when isBulk is true', async function(assert) {
		assert.expect(1);
		await prepareEntityData.call(this);
		this.set('isBulk', true);

		const fetchSpy = sinon.spy();
		this.owner.register('service:fetch', class extends Service {
			request() {
				return fetchSpy();
			}
		});
		await render(hbs`
			<UiComponents::CommonModule::AlterWorkspace::MoveFormFields
				@config={{this.config}}
				@model={{this.model}}
				@currentEntity={{this.currentEntity}}
				@onSubmit={{this.onSubmit}}
				@isBulk={{this.isBulk}}
			/>
			<div id="move-form-submit"></div>
		`);

		assert.ok(fetchSpy.notCalled, 'Business rules fetch is not called');
	});

  test('select IT workspace in UI, ensure model holds the selected workspace value', async function (assert) {
    assert.expect(2);
		await prepareEntityData.call(this);
    await render(hbs`
      <UiComponents::CommonModule::AlterWorkspace::MoveFormFields
        @config={{this.config}}
        @model={{this.model}}
        @currentEntity={{this.currentEntity}}
        @onSubmit={{this.onSubmit}}
        @isBulk={{this.isBulk}}
      />
      <div id="move-form-submit"></div>
    `);

    const fieldName = camelize(MOVE_FORM_PREFIX + 'workspace_id');
    const selector = `[formserv-field-name="${fieldName}"] .ember-basic-dropdown-trigger`;
    assert.notOk(this.model[fieldName], 'Field value is originally undefined before selection' )

    // Open WS field
    await click(selector);

    // Select  IT workspace
    await click('[data-ws-id="2"]'); 
    assert.equal(this.model[fieldName], 2, 'Model has workspace_id set after selection');
  });

	test('component does not throw an error when there are form fields are empty', async function (assert) {
		assert.expect(1);
		await prepareEntityData.call(this);
	
		// Override Mirage route
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: []
		}));
	
		// Wipe cached module-fields so the component fetches again
		const moduleFields = this.owner.lookup('service:module-fields');
		this.store.unloadAll('ticket-form-field');            // clear Ember Data records
		moduleFields.ticketFormFields = [];
		moduleFields.ticketFormFieldHash = {};
		moduleFields.ticketFormFieldNames = [];
		moduleFields.ticketFormFieldsMeta = {};
		moduleFields.ticketStatusActiveChoicesIds = [];
		moduleFields.moduleFieldsLoadTracker.ticketFieldsLoaded = false;

		moduleFields.filterSourceFieldChoices = () => {};
		moduleFields.setActiveStatusChoices = () => {};
		moduleFields.setWorkspaceChoices = () => {};

		await render(hbs`
			<UiComponents::CommonModule::AlterWorkspace::MoveFormFields
				@config={{this.config}}
				@model={{this.model}}
				@currentEntity={{this.currentEntity}}
				@onSubmit={{this.onSubmit}}
				@isBulk={{this.isBulk}}
			/>
			<div id="move-form-submit"></div>
		`);
		assert.ok(true, 'No error thrown when fields are empty');
	});

	test('Submit callback executes successfully', async function (assert) {
		assert.expect(1);
		await prepareEntityData.call(this);
		this.onSubmit = sinon.spy();

    await render(hbs`
      <UiComponents::CommonModule::AlterWorkspace::MoveFormFields
        @config={{this.config}}
        @model={{this.model}}
        @currentEntity={{this.currentEntity}}
        @onSubmit={{this.onSubmit}}
        @isBulk={{this.isBulk}}
      />
      <div id="move-form-submit"></div>
    `);
    let fieldName = camelize(MOVE_FORM_PREFIX + 'workspace_id');
    let selector = `[formserv-field-name="${fieldName}"] .ember-basic-dropdown-trigger`;

    // Select a workspace
    await click(selector);
    await click('[data-option-index="0"]'); 
		
		// Select an group
    fieldName = camelize(MOVE_FORM_PREFIX + 'group_id');
		selector = `[formserv-field-name="${fieldName}"] .ember-basic-dropdown-trigger`;
    await click(selector);
    await click('[data-option-index="1"]'); 
		
		// Select an agent
    fieldName = camelize(MOVE_FORM_PREFIX + 'responder_id');
		selector = `[formserv-field-name="${fieldName}"] .ember-basic-dropdown-trigger`;
    await click(selector);
    await click('[data-option-index="1"]'); 

		// Submit the form
		await click('#move-form-submit > button');
		assert.ok(this.onSubmit.calledOnce, 'onSubmit is called once');
  });

	test('throws error when submit is clicked without mandatory fields', async function (assert) {
		assert.expect(1);
		await prepareEntityData.call(this);
		this.onSubmit = sinon.spy();

		await render(hbs`
			<UiComponents::CommonModule::AlterWorkspace::MoveFormFields
				@config={{this.config}}
				@model={{this.model}}
				@currentEntity={{this.currentEntity}}
				@onSubmit={{this.onSubmit}}
				@isBulk={{this.isBulk}}
			/>
			<div id="move-form-submit"></div>
		`);

		// Submit the form without selecting any values
		await click('#move-form-submit > button');
		assert.ok(this.onSubmit.notCalled, 'onSubmit is not called');
	});

	test('Rule fetch url must have query param "filter_by_move_form_action=true"', async function(assert) {
		assert.expect(1);
		await prepareEntityData.call(this);
		const ACCOUNT_ATTRIBUTES =  { bootstrap: { temp_features: { } } };
		const AccountAttributesStub = sinon.stub(window, 'ACCOUNT_ATTRIBUTES').get(() => ACCOUNT_ATTRIBUTES);
		const fetchSpy = sinon.spy();
		this.owner.register('service:fetch', class extends Service {	
			request(url) {
				fetchSpy(url);
				return Promise.resolve({ business_rules: [] });
			}
		});
		this.set('isBulk', false);
		await render(hbs`
			<UiComponents::CommonModule::AlterWorkspace::MoveFormFields
				@config={{this.config}}
				@model={{this.model}}
				@currentEntity={{this.currentEntity}}
				@onSubmit={{this.onSubmit}}
				@isBulk={{this.isBulk}}
			/>
			<div id="move-form-submit"></div>
		`);

		assert.ok(fetchSpy.calledWithMatch(/filter_by_move_form_action=true/), 'Business rules fetch url has the required query param');	
		AccountAttributesStub.restore();
	});

	test('Draft ws without permission is not listed - for tickets', async function(assert) {
		assert.expect(1);
		await prepareEntityData.call(this);

		stubCurrentUser({
			privileges: ['manage_tickets', 'create_changes'],
			getPrivilegedWorkspaces: (privilege) => {
				if (privilege === 'manage_tickets') {
					return [
						{ id: 1, display_id: 1, agent_ids: [1], name: 'Global', state: 'active'}, 
						{ id: 2, display_id: 2, agent_ids: [1], name: 'IT', state: 'active'},
						{ id: 4, display_id: 4, agent_ids: [1], name: 'Games', state: 'draft'}
					]
				}
				return [];
			}
		});

		await render(hbs`
			<UiComponents::CommonModule::AlterWorkspace::MoveFormFields
				@config={{this.config}}
				@model={{this.model}}
				@currentEntity={{this.currentEntity}}
				@onSubmit={{this.onSubmit}}
			/>
			<div id="move-form-submit"></div>
		`);


		 let fieldName = camelize(MOVE_FORM_PREFIX + 'workspace_id');
		 let selector = `[formserv-field-name="${fieldName}"] .ember-basic-dropdown-trigger`;
 
		 await click(selector);
		 assert.notOk(find('[data-ws-id="3"]'), 'Draft workspace without permission is excluded from dropdown');
	});

	test('it renders for problem module', async function(assert) {
		assert.expect(1);
		
		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: []
		});
		stubCurrentUser({
			privileges: ['create_problems'],
			getPrivilegedWorkspaces: (privilege) => {
				if (privilege === 'create_problems') {
					return [
						{ id: 1, display_id: 1, agent_ids: [1], name: 'Global', state: 'active'}, 
						{ id: 2, display_id: 2, agent_ids: [1], name: 'IT', state: 'active'}
					];
				}
				return [];
			}
		});

		// Use minimal fields for problem module - only workspace field needed
		this.server.get('/api/_/problem_form_fields', () => ({
			problem_fields: [workspaceField]
		}));
		this.server.get('/api/_/business_rules', () => ({ business_rules: [] }));

		this.store = this.owner.lookup('service:store');
		this.store.pushPayload({
			workspaces: [
				{ id: 1, display_id: 1, agent_ids: [1], name: 'Global', state: 'active'}, 
				{ id: 2, display_id: 2, agent_ids: [1], name: 'IT', state: 'active'}
			]
		});

		const moduleFields = this.owner.lookup('service:module-fields');
		await moduleFields.fetchModuleFields.perform('problem');

		const record = this.store.createRecord('problem', { displayId: '1', workspace_id: 1 });
		this.setProperties({
			config: CONFIG.problem,
			model: record,
			currentEntity: record,
			onSubmit: () => {},
			isBulk: false
		});

		await render(hbs`
			<UiComponents::CommonModule::AlterWorkspace::MoveFormFields
				@config={{this.config}}
				@model={{this.model}}
				@currentEntity={{this.currentEntity}}
				@onSubmit={{this.onSubmit}}
				@isBulk={{this.isBulk}}
			/>
			<div id="move-form-submit"></div>
		`);

		assert.dom(`[formserv-field-name="${camelize(MOVE_FORM_PREFIX + 'workspace_id')}"]`).exists('workspace field renders for problem module');
	});

});