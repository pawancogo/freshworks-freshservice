import agentGroups from 'freshservice/mirage/fixtures/agents_groups';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { click, find, render, fillIn, findAll } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";

const TEST_USER = { isAgent: true };
module('Integration | Component | module-calendar/agent-group-toggler', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('agents_groups');
		this.store.pushPayload({...agentGroups});
		this.set('agentGroups', this.owner.lookup('service:agents-groups'));
		this.set('store', this.owner.lookup('service:store'));
		stubCurrentUser(TEST_USER);
	});

	test('it should render the component', async function (assert) {
		await render(hbs`<ModuleCalendar::AgentGroupToggler @selectedAgentId={{'17'}} />`);
		assert.dom('[data-test-id="agent-group-toggler-agent-btn"]').exists('agent toggle button exist');
		assert.dom('[data-test-id="agent-group-toggler-group-btn"]').exists('group toggle button exist');
	});

	test('should select default to agent tab', async function (assert) {
		await render(hbs`<ModuleCalendar::AgentGroupToggler @selectedTab="agent" @selectedAgentId={{'17'}} />`);
		let agentTogglerBtn = this.element.querySelector('[data-test-id="agent-group-toggler-agent-btn"]');
		let groupTogglerBtn = this.element.querySelector('[data-test-id="agent-group-toggler-group-btn"]');
		assert.true(agentTogglerBtn.classList.contains('btn-primary'));
		assert.false(groupTogglerBtn.classList.contains('btn-primary'));
	});

	test('should set selected tab as group on sending the selectedTab as group', async function (assert) {
		await render(hbs`<ModuleCalendar::AgentGroupToggler @selectedAgentId={{'17'}} @selectedTab={{'group'}} />`);
		let agentTogglerBtn = this.element.querySelector('[data-test-id="agent-group-toggler-agent-btn"]');
		let groupTogglerBtn = this.element.querySelector('[data-test-id="agent-group-toggler-group-btn"]');
		assert.false(agentTogglerBtn.classList.contains('btn-primary'));
		assert.true(groupTogglerBtn.classList.contains('btn-primary'));
	});

	test('should show the selected agent on passing agent Id', async function (assert) {
		this.set('selectedAgentId', '17');
		await render(hbs`<ModuleCalendar::AgentGroupToggler @selectedTab={{'agent'}} @selectedAgentId={{this.selectedAgentId}} />`);
		let selectedOption = this.element.querySelector('.ember-power-select-selected-item');
		assert.ok(selectedOption);
		assert.equal(selectedOption.textContent.trim(), 'Agent One');
	});

	test('should send the selected agent on change', async function (assert) {
		this.set('selectedAgentId', '17');
		this.set('onSelectAgentGroup', (selectedObj) => {
			assert.equal(selectedObj.type, 'agent');
			assert.equal(selectedObj.userId, '18');
		});
		await render(hbs`<ModuleCalendar::AgentGroupToggler @selectedTab={{'agent'}} @selectedAgentId={{this.selectedAgentId}} @onChange={{this.onSelectAgentGroup}} />`);
		//click agent dropdown
		await click('.ember-power-select-trigger');
		await click('[data-option-index="3"]')
	});

	test('should set the selected group in the power select', async function (assert) {
		this.set('selectedAgentId', '17');
		this.set('selectedGroupId', '1');
		this.set('onSelectAgentGroup', (selectedObj) => {
			assert.equal(selectedObj.type, 'group');
			assert.equal(selectedObj.userId, '18');
		});
		await render(hbs`<ModuleCalendar::AgentGroupToggler @selectedAgentId={{this.selectedAgentId}} @selectedGroupId={{this.selectedGroupId}} @selectedTab={{'group'}} />`);
		let groupTogglerBtn = this.element.querySelector('[data-test-id="agent-group-toggler-group-btn"]');
		assert.true(groupTogglerBtn.classList.contains('btn-primary'), 'Group tab shoud be active');
		let selectedOption = this.element.querySelector('.ember-power-select-selected-item');
		assert.ok(selectedOption);
		assert.equal(selectedOption.textContent.trim(), 'Incident Team', 'Incident Team should be selected in group tab');
	});

	test('should send the selected group on change', async function (assert) {
		this.set('selectedAgentId', '17');
		this.set('selectedGroupId', '1');
		this.set('onSelectAgentGroup', (selectedObj) => {
			assert.equal(selectedObj.type, 'group', 'should send the selected type as group');
			assert.equal(selectedObj.userId, '17', 'should send the selected agentId as 17');
			assert.equal(selectedObj.groupId, '6', 'should send the selected groupId as 6');
		});
		await render(hbs`<ModuleCalendar::AgentGroupToggler @selectedAgentId={{this.selectedAgentId}} @selectedGroupId={{this.selectedGroupId}} @selectedTab={{'group'}} @onChange={{this.onSelectAgentGroup}}/>`);
		let selectedOption = this.element.querySelector('.ember-power-select-selected-item');
		assert.ok(selectedOption);
		assert.equal(selectedOption.textContent.trim(), 'Incident Team', 'Incident Team should be selected in group tab');

		//click group dropdown
		await click('.ember-power-select-trigger');

		await click('[data-option-index="8"]')
	});

	test('should have the all group option in group selection dropdown', async function (assert) {
		this.set('selectedAgentId', '17');
		this.set('selectedGroupId', '1');
		this.set('onSelectAgentGroup', (selectedObj) => {
			assert.equal(selectedObj.type, 'group', 'should send the selected type as group');
			assert.equal(selectedObj.userId, '17', 'should send the selected agentId as 17');
			assert.equal(selectedObj.groupId, '6', 'should send the selected groupId as 6');
		});
		await render(hbs`<ModuleCalendar::AgentGroupToggler @selectedAgentId={{this.selectedAgentId}} @selectedGroupId={{this.selectedGroupId}} @selectedTab={{'group'}} @onChange={{this.onSelectAgentGroup}}/>`);
		//click group dropdown
		await click('.ember-power-select-trigger');
		let allOption = find('[data-option-index="0"]')
		assert.equal(allOption.textContent.trim(), this.intl.t('fs.common.all'), 'All should be present in group dropdown')
	});

	test('should have the unassigned agent option in agent selection dropdown', async function (assert) {
		this.set('selectedAgentId', '17');
		this.set('selectedGroupId', '1');
		this.set('onSelectAgentGroup', (selectedObj) => {
			assert.equal(selectedObj.type, 'group', 'should send the selected type as group');
			assert.equal(selectedObj.userId, '17', 'should send the selected agentId as 17');
			assert.equal(selectedObj.groupId, '6', 'should send the selected groupId as 6');
		});
		await render(hbs`<ModuleCalendar::AgentGroupToggler @selectedAgentId={{this.selectedAgentId}} @selectedGroupId={{this.selectedGroupId}} @selectedTab={{'agent'}} @onChange={{this.onSelectAgentGroup}}/>`);
		//click group dropdown
		await click('.ember-power-select-trigger');
		let unassignedOption = find('[data-option-index="1"]')
		assert.equal(unassignedOption.textContent.trim(), this.intl.t('fs.common.unassigned'), 'Unassigned should be presetn in agent dropdown ')
	});

	test('should switch the tab on selecting group', async function (assert) {
		this.set('selectedAgentId', '17');
		this.set('selectedGroupId', '1');
		this.set('selectedTab', 'agent');
		this.set('onSelectAgentGroup', (selectedObj) => {
			assert.equal(selectedObj.type, 'group', 'should send the selected type as group');
			assert.equal(selectedObj.userId, '17', 'should send the selected agentId as 17');
			assert.equal(selectedObj.groupId, '1', 'should send the selected groupId as 6');
		});

		await render(hbs`<ModuleCalendar::AgentGroupToggler @selectedAgentId={{this.selectedAgentId}} @selectedGroupId={{this.selectedGroupId}} @selectedTab={{this.selectedTab}} @onChange={{this.onSelectAgentGroup}}/>`);
		let selectedOption = this.element.querySelector('.ember-power-select-selected-item');
		assert.ok(selectedOption);
		assert.equal(selectedOption.textContent.trim(), 'Agent One', 'should agent dropdown active');

		// click on the group toggle to switch
		await click('[data-test-id="agent-group-toggler-group-btn"]');
		this.set('selectedTab', 'group');
		selectedOption = this.element.querySelector('.ember-power-select-selected-item');
		assert.equal(selectedOption.textContent.trim(), 'Incident Team', 'Incident Team should be selected in group tab');
	});

	test('should search the agent in the dropdown', async function (assert) {
		this.set('selectedAgentId', '17');
		this.set('selectedGroupId', '1');
		await render(hbs`<ModuleCalendar::AgentGroupToggler @selectedAgentId={{this.selectedAgentId}} @selectedGroupId={{this.selectedGroupId}} @selectedTab={{'agent'}}/>`);
		//click group dropdown
		await click('.ember-power-select-trigger');
		// fill to Agent Four in search input
		await fillIn('.agent-group-dropdown .ember-power-select-search-input', 'Agent Four');
		let searchedOptions =  findAll('.agent-group-dropdown .ember-power-select-option')
		assert.equal(searchedOptions.length, 1);
	});

	test('should search the group in the dropdown', async function (assert) {
		this.set('selectedAgentId', '17');
		this.set('selectedGroupId', '1');
		await render(hbs`<ModuleCalendar::AgentGroupToggler @selectedAgentId={{this.selectedAgentId}} @selectedGroupId={{this.selectedGroupId}} @selectedTab={{'group'}}/>`);
		//click group dropdown
		await click('.ember-power-select-trigger');

		// fill to search
		await fillIn('.agent-group-dropdown .ember-power-select-search-input', 'Service Request Fulfillment Team');

		let searchedOptions =  findAll('.agent-group-dropdown .ember-power-select-option')
		assert.equal(searchedOptions.length, 1);
	});

	test('should default to current user', async function (assert) {
		this.set('selectedGroupId', '1');
		await render(hbs`<ModuleCalendar::AgentGroupToggler @selectedGroupId={{this.selectedGroupId}} @selectedTab={{'agent'}}/>`);
		let selectedOption = this.element.querySelector('.ember-power-select-selected-item');
		assert.equal(selectedOption.textContent.trim(), `Support Man (${this.intl.t('fs.common.me')})`, 'Support Man (Me) should be by default selected in agent');
	});

	test('should select the first group, but not all,  if passed the selected group', async function (assert) {
		this.set('selectedAgentId', '17');
		await render(hbs`<ModuleCalendar::AgentGroupToggler @selectedAgentId={{this.selectedAgentId}} @selectedTab={{'group'}}/>`);
		let selectedOption = this.element.querySelector('.ember-power-select-selected-item');
		assert.equal(selectedOption.textContent.trim(), 'Capacity Management Team', 'Capacity Management Team should be by default selected in agent, since this is first item in the group');
	});


});


