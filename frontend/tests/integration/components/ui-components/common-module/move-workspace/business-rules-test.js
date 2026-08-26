import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { set, setProperties } from '@ember/object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

import { TICKET_DETAILS_FIELDS_MAP, TICKET_EXCLUDED_FIELDS } from 'freshservice/constants/tickets/ticket-property';
import { TICKET_DETAILS_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/details/ticket';

import { MODULE_CONFIG as TICKET_MODULE_CONFIG } from "freshservice/constants/tickets/module-config";
import { nonFormSchemaFields } from 'freshservice/constants/business-rule-executor';
import { defaultCustomTranslations } from "freshservice/tests/data/custom-translations";
import translatePaths from 'freshservice/utils/translate-path-value';
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import agentGroups from 'freshservice/mirage/fixtures/agents_groups';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

const TEST_ESM_ACCOUNT = {
	isMultiWorkspaceMode: true,
	customTranslations: defaultCustomTranslations
};

const SAMPLE_BR = {
	workspace_id: 12,
	module_type: "ticket",
	item_id: null,
	user_type: "both",
	form_type: "both",
	state: "active",
	rule_type: "client_side",
	condition_data: {
		all: [{
				name: "department_ids",
				value: ["7"],
				operator: "does_not_include",
				evaluate_on: "current_user"
			}]
	},
	action_data: {
		action: [{
				name: ["severity"],
				values: [2,5,6,8],
				property: "remove"
			}]
	},
	is_reversible: true,
	is_validation: false
}

module('Integration | Component | ui-components/common-module/move-workspace - Business Rules', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('users');
		this.server.loadFixtures('tickets');
		this.server.loadFixtures('requesters');
		this.server.loadFixtures('ticketFormFields');
		this.server.loadFixtures('agents_groups');
		stubCurrentUser({
			userData:{
				privileged_workspaces:{
					manage_tickets: [8]
				}
			}
		});
	});

	hooks.after(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:store');
	});
	const dummy = () => {}
	async function  renderComponent(module = 'ticket') {
		const mockTicket = await this.store.findRecord('ticket', 22);
		let entities = await this.store.findAll(module);

		await this.store.findAll('workspace');
		const wsList = this.store.peekAll('workspace');
		wsList.forEach(workspace => {
			set(workspace, 'workspaceLogo', null);
			set(workspace, 'workspace_logo', null);
		});
		this.store.pushPayload({...agentGroups});
		this.set('agentGroups', this.owner.lookup('service:agents-groups'));
		
		wsList.toArray().filterBy('state', 'active')

		setProperties(this, {
			model: mockTicket,
			parentConfig: {
				module,
				fieldsMap: TICKET_DETAILS_FIELDS_MAP,
				excludedFields: TICKET_EXCLUDED_FIELDS,
				fieldConfig: translatePaths(TICKET_DETAILS_FIELD_CONFIG, this.intl),
				editable: true,
			},
			moduleConfig: TICKET_MODULE_CONFIG,
			moveWorkspaceSuccessCallback: dummy,
			toggleModal: dummy,
			moveTicketModal: dummy,
			entityAsArray: [...entities.toArray()],
			workspaceFieldBrState: nonFormSchemaFields.workspace_id,
			moveableWs: wsList.toArray().filterBy('state', 'active')
		});

		await render(hbs `<UiComponents::CommonModule::MoveWorkspace
			@config					= {{this.moduleConfig}}
			@parentConfig			= {{this.parentConfig}}
			@callback				= {{this.moveWorkspaceSuccessCallback}}
			@toggleModal			= {{this.moveTicketModal}}
			@successToasterKey		= "fs.tickets.move_ticket.success_msg"
			@moveTitle				= "fs.tickets.move_ticket.title"
			@moveInfoMsg			= "fs.tickets.move_ticket.info_msg"
			@selectedEntities		= {{this.entityAsArray}}
			@modalTriggerId			= "#move-ticket-workspace"
			@filteredWorkspaces		= {{this.moveableWs}}
			@workspaceFieldBrState		= {{this.workspaceFieldBrState}}/>`);
	}

	test('Move workspace should work even if there is no Busness Rule', async function(assert) {
    const sortedIds = this.server.db.workspaces.map(ws => ws.id);
		stubCurrentAccount({
			features: ['business_rules'],
			...TEST_ESM_ACCOUNT,
      workspaceOrderedIds: sortedIds
		});
		
		await renderComponent.bind(this)();
		
		await clickTrigger('[data-test-id="workspace-select"]');
		await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '0');

		await clickTrigger('[data-test-id="group-select"]');
		assert.dom('[data-test-id="group-select"] .ember-power-select-options > li').exists({ count: 2 }, 'Empty + 1 Group related to the selected workspace is listed');

		await clickTrigger('[data-test-id="workspace-select"]');
		await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '3');

		await clickTrigger('[data-test-id="group-select"]');
		assert.dom('[data-test-id="group-select"] .ember-power-select-options > li').exists({ count: 9 }, 'Empty + Groups related to the selected workspace is listed');
		 
	});

	test('Move workspace should work as is, if there is no Business rules related to Group or Agent', async function(assert) {
    const sortedIds = this.server.db.workspaces.map(ws => ws.id);
		stubCurrentAccount({
			features: ['business_rules'],
			...TEST_ESM_ACCOUNT,
      workspaceOrderedIds: sortedIds
		});
		let moveWorkspaceBr = this.server.create('business-rule', SAMPLE_BR);

		
		this.server.get('/api/_/ws/12/business_rules', () => {
			return {
				business_rules: [ moveWorkspaceBr ],
				user: {}
			}
		});
		
		await renderComponent.bind(this)();
		
		await clickTrigger('[data-test-id="workspace-select"]');
		await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '0');

		await clickTrigger('[data-test-id="group-select"]');
		assert.dom('[data-test-id="group-select"] .ember-power-select-options > li').exists({ count: 2 }, 'Empty + 1 Group related to the selected workspace is listed');

		await clickTrigger('[data-test-id="workspace-select"]');
		await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '3');

		await clickTrigger('[data-test-id="group-select"]');
		assert.dom('[data-test-id="group-select"] .ember-power-select-options > li').exists({ count: 9 }, 'Empty + Groups related to the selected workspace is listed');
		 
	});

	test('Move workspace should respect configured BR', async function(assert) {
    const sortedIds = this.server.db.workspaces.map(ws => ws.id);
		stubCurrentAccount({
			features: ['business_rules'],
			...TEST_ESM_ACCOUNT,
      workspaceOrderedIds: sortedIds
		});
		let moveWorkspaceBr = this.server.create('business-rule', {
			...SAMPLE_BR,
			action_data: {
				action: [{
						name: ["group_id"],
						values: [14,15,16,17,18,19],
						property: "remove"
					}]
			}
		});

		
		this.server.get('/api/_/ws/12/business_rules', () => {
			return {
				business_rules: [ moveWorkspaceBr ],
				user: {}
			}
		});
		
		await renderComponent.bind(this)();
		
		await clickTrigger('[data-test-id="workspace-select"]');
		await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '0');

		await clickTrigger('[data-test-id="group-select"]');
		assert.dom('[data-test-id="group-select"] .ember-power-select-options > li').exists({ count: 2 }, 'Empty option + 1 Group related to the selected workspace is listed');

		await clickTrigger('[data-test-id="workspace-select"]');
		await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '3');

		await clickTrigger('[data-test-id="group-select"]');
		assert.dom('[data-test-id="group-select"] .ember-power-select-options > li').exists({ count: 3 }, 'Empty option + 2 Groups allowed as per Business rules are listed');
		 
	});

});
