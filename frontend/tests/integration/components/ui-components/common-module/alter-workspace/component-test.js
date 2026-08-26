import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import sinon from 'sinon';

// Fixtures & Stubs
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import allTypesOfFields from 'freshservice/mirage/fixtures/ticket-form-fields';
import { workspaceField } from 'freshservice/mirage/fixtures/ticket-form-fields';
import Agents from 'freshservice/mirage/fixtures/agents';
import EntityFormFields from 'freshservice/mirage/constants/entity-form-fields';
import { camelize } from '@ember/string';
import { MOVE_FORM_PREFIX } from 'freshservice/constants/business-rule-executor';

import { CONFIG, prepareEntityData } from './test-utils';

module('Integration | Component | ui-components/common-module/alter-workspace', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);
	setupMirage(hooks);


  hooks.beforeEach(async function() {
    stubCurrentAccount({
			features: ['business_rules']
		});
		stubCurrentUser({
			privileges: ['manage_tickets', 'create_changes'],
			getPrivilegedWorkspaces: () => [
				{ id: 1, display_id: 1, agent_ids: [1],  name: 'Global'}, 
				{ id: 2, display_id: 2, agent_ids: [1],  name: 'IT'}
			]
		});
		
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: allTypesOfFields.concat([workspaceField])
		}));

    // Populate Agent rule
    const SAMPLE_RULE = {
      "name": "CurrentTicket.Status is 2 => hide Agent",
      "user_type": "agent",
      "form_type": "edit_form",
      "condition_data": {
        "all": []
      },
      "action_data": {
        "action": [
          {
            "name": [
              "responder_id"
            ],
            "property": "populate",
            values: [1],
            "execute_on": {
              "responder_id": [
                "move",
                "default"
              ]
            }
          }
        ]
      },
      "is_validation": false,
      "workspace_id": 1,
    }
    let rule1 = this.server.create('business-rule', {
       ...SAMPLE_RULE,
      "is_reversible": false
    });
    let reversibleRule1 = this.server.create('business-rule', {
        ...SAMPLE_RULE,
      "is_reversible": true
    });

		this.server.get('/api/_/ws/:id/business_rules', () => {
      return { business_rules: [rule1, reversibleRule1] };
    });

		this.store = this.owner.lookup('service:store');
    const AGENT = this.server.create('agent', {...Agents.find(a => a.id === 1), groupIds: [24]});
		this.store.pushPayload({
			workspaces: [
				{ id: 1, display_id: 1, agent_ids: [1],  name: 'Global'}, 
				{ id: 2, display_id: 2, agent_ids: [1],  name: 'IT'}
			],
      agents: [AGENT.toJSON()]
		});
		// Load module fields via real service
		const moduleFields = this.owner.lookup('service:module-fields');
		await moduleFields.fetchModuleFields.perform('ticket');

    // Disable business rules path to avoid BR executor setup
    this.config = CONFIG.ticket;  
    this.model = this.store.createRecord('ticket', { displayId: 123 });
    this.toggleModal = () => {};
  });

  test('it renders', async function(assert) {
    assert.expect(2);

    await render(hbs`
      <UiComponents::CommonModule::AlterWorkspace
        @config={{this.config}}
        @model={{this.model}}
        @moveTitle="fs.tcpr_common.move_workspace.title"
        @moveInfoMsg="fs.tcpr_common.move_workspace.info"
        @toggleModal={{this.toggleModal}}
      />
    `);

    assert.dom('[data-test-id="title"]').exists('title is rendered');
    assert.dom('[data-test-id="info-msg"]').exists('info message is rendered');
  });

  test('it renders - when the model holds attachments', async function(assert) {
    assert.expect(2);
    const store = this.owner.lookup('service:store');
    const model = store.createRecord('ticket', { displayId: 123 });
    model.attachments.pushObjects([
      store.createRecord('attachment', { id: 1, contentFileName: 'sample1.txt' }),
      store.createRecord('attachment', { id: 2, contentFileName: 'sample2.txt' })
    ]);
    this.set('model', model);

    await render(hbs`
      <UiComponents::CommonModule::AlterWorkspace
        @config={{this.config}}
        @model={{this.model}}
        @moveTitle="fs.tcpr_common.move_workspace.title"
        @moveInfoMsg="fs.tcpr_common.move_workspace.info"
        @toggleModal={{this.toggleModal}}
      />
    `);

    assert.dom('[data-test-id="title"]').exists('title is rendered');
    assert.dom('[data-test-id="info-msg"]').exists('info message is rendered');
  });

  test('updateModal is triggered when cancel is clicked', async function(assert) {
    assert.expect(1);

    const updateModalSpy = sinon.spy();
    this.set('updateModal', updateModalSpy);

    await render(hbs`
      <UiComponents::CommonModule::AlterWorkspace
        @config={{this.config}}
        @model={{this.model}}
        @moveTitle="fs.tcpr_common.move_workspace.title"
        @moveInfoMsg="fs.tcpr_common.move_workspace.info"
        @updateModal={{this.updateModal}}
        @toggleModal={{this.toggleModal}}
      />
    `);

    await click('[data-test-id="cancel-button"]');

    assert.true(updateModalSpy.calledOnce, 'updateModal is called on cancel');
  });

  test('if updateModal is not passed, closeModal does not throw error on cancel click', async function(assert) {
    assert.expect(2);

    await render(hbs`
      <UiComponents::CommonModule::AlterWorkspace
        @config={{this.config}}
        @moveTitle="fs.tcpr_common.move_workspace.title"
        @moveInfoMsg="fs.tcpr_common.move_workspace.info"
        @toggleModal={{this.toggleModal}}
      />
    `);
    
    await click('[data-test-id="cancel-button"]');
    assert.ok(true, 'No error thrown on cancel click without updateModal');
    assert.ok(true, 'Renders fine even without model attribute')
  });

  test('Ensure submit success callback is called', async function(assert) {
    assert.expect(1);
    await prepareEntityData.call(this);

		this.server.put('api/_/tickets/:id/move_workspace', () => this.model.toJSON());
    const moveSuccessCbSpy = sinon.spy();
    this.setProperties({
      moveSuccessCb: moveSuccessCbSpy,
      selectedEntities: [this.model]
    });
    await render(hbs`
      <UiComponents::CommonModule::AlterWorkspace
        @config={{this.config}}
        @model={{this.model}}
        @moveTitle="fs.tcpr_common.move_workspace.title"
        @moveInfoMsg="fs.tcpr_common.move_workspace.info"
        @toggleModal={{this.toggleModal}}
        @callback={{this.moveSuccessCb}}
        @selectedEntities={{this.selectedEntities}}
      />
    `);
    
    // Select a workspace
    let fieldName = camelize(MOVE_FORM_PREFIX + 'workspace_id');
    let selector = `[formserv-field-name="${fieldName}"] .ember-basic-dropdown-trigger`;

    // Select workspace with ID 2
    await click(selector);
    await click('[data-ws-id="2"]');
    await click('#move-form-submit > button');
    assert.ok(moveSuccessCbSpy.called, 'moveSuccessCb called');
  });

  test('Ensure submit success callback is called - for bulk', async function(assert) {
    assert.expect(1);
    await prepareEntityData.call(this);

		this.server.put('api/_/tickets/:id/move_workspace', () => this.model.toJSON());

    const moveSuccessCbSpy = sinon.spy();
    this.setProperties({
      moveSuccessCb: moveSuccessCbSpy,
      selectedEntities: [this.model]
    });

    await render(hbs`
      <UiComponents::CommonModule::AlterWorkspace
        @isBulk={{true}}
        @config={{this.config}}
        @model={{this.model}}
        @moveTitle="fs.tcpr_common.move_workspace.title"
        @moveInfoMsg="fs.tcpr_common.move_workspace.info"
        @toggleModal={{this.toggleModal}}
        @callback={{this.moveSuccessCb}}
        @selectedEntities={{this.selectedEntities}}
      />
    `);
    
    // Select a workspace
    let fieldName = camelize(MOVE_FORM_PREFIX + 'workspace_id');
    let selector = `[formserv-field-name="${fieldName}"] .ember-basic-dropdown-trigger`;

    // Select workspace with ID 2
    await click(selector);
    await click('[data-ws-id="2"]');
		await click('#move-form-submit > button')
    assert.ok(moveSuccessCbSpy.called, 'moveSuccessCb called');
  });

  test('Ensure submit success callback is called - for bulk, single selection', async function(assert) {
    assert.expect(1);
    await prepareEntityData.call(this);

		this.server.put('api/_/tickets/:id/move_workspace', () => this.model.toJSON());

    const moveSuccessCbSpy = sinon.spy();
    this.setProperties({
      moveSuccessCb: moveSuccessCbSpy,
      selectedEntities: [this.model]
    });

    await render(hbs`
      <UiComponents::CommonModule::AlterWorkspace
        @isBulk={{true}}
        @config={{this.config}}
        @moveTitle="fs.tcpr_common.move_workspace.title"
        @moveInfoMsg="fs.tcpr_common.move_workspace.info"
        @toggleModal={{this.toggleModal}}
        @callback={{this.moveSuccessCb}}
        @selectedEntities={{this.selectedEntities}}
      />
    `);
    
    // Select a workspace
    let fieldName = camelize(MOVE_FORM_PREFIX + 'workspace_id');
    let selector = `[formserv-field-name="${fieldName}"] .ember-basic-dropdown-trigger`;

    // Select workspace with ID 2
    await click(selector);
    await click('[data-ws-id="2"]');
		await click('#move-form-submit > button')
    assert.ok(moveSuccessCbSpy.called, 'moveSuccessCb called');
  });

  test('Ensure submit success callback is called - for bulk, multiple selection', async function(assert) {
    assert.expect(1);
    await prepareEntityData.call(this);

		this.server.put('api/_/tickets/:id/move_workspace', () => this.model.toJSON());
    const sampleTicket = this.store.createRecord('ticket', { displayId: 9999, id: 9 })
    const moveSuccessCbSpy = sinon.spy();
    this.setProperties({
      moveSuccessCb: moveSuccessCbSpy,
      selectedEntities: [this.model, sampleTicket]
    });

    await render(hbs`
      <UiComponents::CommonModule::AlterWorkspace
        @isBulk={{true}}
        @config={{this.config}}
        @moveTitle="fs.tcpr_common.move_workspace.title"
        @moveInfoMsg="fs.tcpr_common.move_workspace.info"
        @toggleModal={{this.toggleModal}}
        @callback={{this.moveSuccessCb}}
        @selectedEntities={{this.selectedEntities}}
      />
    `);
    
    // Select a workspace
    let fieldName = camelize(MOVE_FORM_PREFIX + 'workspace_id');
    let selector = `[formserv-field-name="${fieldName}"] .ember-basic-dropdown-trigger`;

    // Select workspace with ID 2
    await click(selector);
    await click('[data-ws-id="2"]');
		await click('#move-form-submit > button')
    assert.ok(moveSuccessCbSpy.called, 'moveSuccessCb called');
  });

  test('Ensure moveSuccessCb is not called partial failure happens - change module', async function(assert) {
    assert.expect(1);
    await prepareEntityData.call(this, 'change');

    let flashMessages = this.owner.lookup('service:flash-messages');
    let dangerSpy = sinon.spy(flashMessages, 'danger');

    this.set('moveSuccessCb', () => assert.notOk(true, 'moveSuccessCb not called'));
    this.set('selectedEntities', [this.model, { displayId: 2 }]);
    this.set('config', CONFIG.change);
		EntityFormFields.populateFormFieldsConfigForModule({ module: 'change', server: this.server });

    await render(hbs`
      <UiComponents::CommonModule::AlterWorkspace
        @config={{this.config}}
        @model={{this.model}}
        @moveTitle="fs.tcpr_common.move_workspace.title"
        @moveInfoMsg="fs.tcpr_common.move_workspace.info"
        @toggleModal={{this.toggleModal}}
        @callback={{this.moveSuccessCb}}
        @selectedEntities={{this.selectedEntities}}
        @isBulk={{true}}
      />
    `);
    
    // Select a workspace
    let fieldName = camelize(MOVE_FORM_PREFIX + 'workspace_id');
    let selector = `[formserv-field-name="${fieldName}"] .ember-basic-dropdown-trigger`;

    // Select workspace with ID 2
    await click(selector);
    await click('[data-ws-id="2"]');
    let fetchService = this.owner.lookup('service:fetch');
    sinon.stub(fetchService, 'request').resolves({
      success: 'partial',
      total_count: 4,
      failed_count: 2,
      errors: [{ message: '1 or more business rules are preventing this action', ids: [1,2] }],
      // include status-like fields in case any consumer checks them
      status: 207,
      ok: true
    });

    await click('#move-form-submit > button');
    
    assert.ok(dangerSpy.calledOnce, 'flashMessages.danger was called once on partialfailure');
  });

  test('Ensure submit failure callback is called', async function(assert) {
    assert.expect(1);
    await prepareEntityData.call(this);

    // Stub the flash messages service BEFORE the action
    let flashMessages = this.owner.lookup('service:flash-messages');
    let dangerSpy = sinon.spy(flashMessages, 'danger');

    this.set('moveSuccessCb', () => assert.notOk(true, 'moveSuccessCb should not be called on failure'));
    this.set('selectedEntities', [this.model]);
    
    await render(hbs`
      <UiComponents::CommonModule::AlterWorkspace
        @config={{this.config}}
        @model={{this.model}}
        @moveTitle="fs.tcpr_common.move_workspace.title"
        @moveInfoMsg="fs.tcpr_common.move_workspace.info"
        @toggleModal={{this.toggleModal}}
        @callback={{this.moveSuccessCb}}
        @selectedEntities={{this.selectedEntities}}
      />
    `);
    
    // Select a workspace
    let fieldName = camelize(MOVE_FORM_PREFIX + 'workspace_id');
    let selector = `[formserv-field-name="${fieldName}"] .ember-basic-dropdown-trigger`;

    // Select workspace with ID 2
    await click(selector);
    await click('[data-ws-id="2"]');

    // Stub fetch to reject to simulate network failure
    let fetchService = this.owner.lookup('service:fetch');
    sinon.stub(fetchService, 'request').rejects(new Error('Network error'));

    await click('#move-form-submit > button');
    
    assert.ok(dangerSpy.calledOnce, 'flashMessages.danger was called once on failure');
  });

  test('Ensure bulk move works for problem module - multiple selection', async function(assert) {
    assert.expect(1);
    
    stubCurrentAccount({
      features: ['business_rules'],
      temp_features: []
    });
    stubCurrentUser({
      privileges: ['manage_agents', 'create_problems'],
      getPrivilegedWorkspaces: () => [
        { id: 1, display_id: 1, agent_ids: [1], name: 'Global' },
        { id: 2, display_id: 2, agent_ids: [1], name: 'IT' }
      ]
    });

    // Use EntityFormFields to populate all required form fields including group_id and responder_id
    EntityFormFields.populateFormFieldsConfigForModule({ module: 'problem', server: this.server });
    this.server.get('/api/_/business_rules', () => ({ business_rules: [] }));

    this.store = this.owner.lookup('service:store');
    this.store.pushPayload({
      workspaces: [
        { id: 1, display_id: 1, agent_ids: [1], name: 'Global', state: 'active' },
        { id: 2, display_id: 2, agent_ids: [1], name: 'IT', state: 'active' }
      ]
    });

    const moduleFields = this.owner.lookup('service:module-fields');
    await moduleFields.fetchModuleFields.perform('problem');

    const problem1 = this.store.createRecord('problem', { displayId: 1, workspace_id: 1 });
    const problem2 = this.store.createRecord('problem', { displayId: 2, workspace_id: 1 });

    // Mock the bulk move endpoint for problems
    this.server.put('/api/_/problems/move-workspace', () => ({
      success: true
    }));

    const moveSuccessCbSpy = sinon.spy();
    this.setProperties({
      config: CONFIG.problem,
      model: problem1,
      moveSuccessCb: moveSuccessCbSpy,
      selectedEntities: [problem1, problem2] // Multiple selection triggers bulk path
    });

    await render(hbs`
      <UiComponents::CommonModule::AlterWorkspace
        @isBulk={{true}}
        @config={{this.config}}
        @model={{this.model}}
        @moveTitle="fs.tcpr_common.move_workspace.title"
        @moveInfoMsg="fs.tcpr_common.move_workspace.info"
        @toggleModal={{this.toggleModal}}
        @callback={{this.moveSuccessCb}}
        @selectedEntities={{this.selectedEntities}}
      />
    `);

    // Select a workspace
    let fieldName = camelize(MOVE_FORM_PREFIX + 'workspace_id');
    let selector = `[formserv-field-name="${fieldName}"] .ember-basic-dropdown-trigger`;

    // Select workspace with ID 2
    await click(selector);
    await click('[data-ws-id="2"]');
    await click('#move-form-submit > button');
    
    assert.ok(moveSuccessCbSpy.called, 'moveSuccessCb called for problem bulk move');
  });

});
