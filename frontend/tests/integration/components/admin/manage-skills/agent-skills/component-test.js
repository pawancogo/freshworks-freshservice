import sinon from 'sinon';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import page from 'freshservice/tests/pages/components/admin/manage-skills/agent-skills';
import manageSkillsList from 'freshservice/tests/pages/components/admin/manage-skills/list';

import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

// Helper to generate agent skills data
function generateAgentSkills(count = 2, overrides = {}) {
	return Array.from({ length: count }, (_, i) => ({
		id: 1000 + i,
		intent: 'request',
		entities: `entity_${i}`,
		proficiency: 1,
		enable: true,
		associated_by_system: false,
		fs_proficiency_suggestion: 2,
		can_be_disassociated: true,
		...overrides,
	}));
}

// spy for fetchAgentSkills method in manageSkillsService
const spyOnFetchAgentSkills = (context, resultProviderFn) => {
	sinon.stub(context.manageSkillsService, 'fetchAgentSkills').callsFake(() => {
		let data = resultProviderFn();
		return Promise.resolve({ skills: data, meta: { count: data.length, totalItems: data.length } })
	});
}

async function renderComponent(context, args = {}) {
	context.setProperties(args);
	await render(hbs`
		<UiComponents::UiModal
			@toggleModal={{true}}
			@defaultModal={{false}}
			@modalTitle="Agent Skills"
			@showSubmit={{false}}
			@showCancel={{false}}
			@sideModalDirection="right"
			as |uiModal|>
			<div class="manage-agent-skills-slider">
				<Admin::ManageSkills::AgentSkills
				@uiModal={{uiModal}}
				@selectedAgent={{this.agent}}
				@onBack={{this.onBack}}
			/>
			</div>
		</UiComponents::UiModal>
  `);
}

module('Integration | Component | admin/manage-skills/agent-skills', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser({
			privileges: ['manage_agent_skills'],
			userData: {
				privileged_workspaces: {
					manage_agent_skills: [1]
				}
			}
		});
		this.manageSkillsService = this.owner.lookup('service:manage-skills');
		this.agent = { id: 1, fullName: 'Agent 1' };
		this.onBack = () => { };
	});

	test('it renders agent skills list inside UiModal', async function (assert) {
		// spy for fetchAgentSkills method
		spyOnFetchAgentSkills(this, () => generateAgentSkills(2));
		await renderComponent(this);
		assert.ok(page.isTableVisible, 'Agent skills list table is rendered inside modal');
		assert.strictEqual(page.rows.length, 2, 'Two agent skill rows are rendered');
		assert.ok(page.associateSkillsButton.isVisible, 'Associate skills button is visible');
	});

	test('hide the associate skills button from header if all filter return empty result', async function (assert) {
		spyOnFetchAgentSkills(this, () => []);
		await renderComponent(this);
		assert.notOk(page.isTableVisible, 'Agent skills list table is not rendered as result were empty');
		assert.notOk(page.associateSkillsButton.isVisible, 'Associate skills button is not visible');
	});

	test('click on bulk dissociate button should show the confirm dissociate modal dialog', async function (assert) {
		let skills = [
			{ id: 15, intent: 'request', entities: 'entity_15', proficiency: 1, enable: true, can_be_disassociated: true },
			{ id: 16, intent: 'request', entities: 'entity_16', proficiency: 2, enable: true, can_be_disassociated: true }
		];
		spyOnFetchAgentSkills(this, () => skills);
		await renderComponent(this);
		await page.rows.objectAt(0).checkboxCell.click();
		await page.rows.objectAt(1).checkboxCell.click();
		// dissociate bulk should be enabled
		assert.ok(page.bulkDissociateButton.isVisible, 'Bulk dissociate button is visible after selecting a skill');
		// before clicking on bulk dissociate button, confirm dissociate modal should not be open
		assert.notOk(page.confirmDissociateModal.isOpen, 'Confirm dissociate modal is not open before clicking bulk dissociate button');
		await page.bulkDissociateButton.click();

		// should show the dissociate confirm dialog
		assert.true(page.confirmDissociateModal.isOpen, 'Confirm dissociate modal is open after clicking bulk dissociate button');
		// verify the dissociate confirm dialog message
		await page.confirmDissociateModal.cancelButtonClick();
		assert.notOk(page.confirmDissociateModal.isOpen, 'Confirm dissociate modal is closed after clicking cancel');
	});

	test('on confirm dissociate, should call the dissociateAgentSkills method', async function (assert) {
		const skills = [
			{ id: 15, intent: 'request', entities: 'entity_15', proficiency: 1, enable: true, can_be_disassociated: true },
			{ id: 16, intent: 'request', entities: 'entity_16', proficiency: 2, enable: true, can_be_disassociated: true }
		];
		spyOnFetchAgentSkills(this, () => skills);
		const successSpy = spyFlashMessage('success');
		const dissociateSpy = sinon.stub(this.manageSkillsService, 'dissociateAgentSkills').resolves({ successful_count: 2 });
		await renderComponent(this);
		await page.rows.objectAt(0).checkboxCell.click();
		await page.rows.objectAt(1).checkboxCell.click();
		// dissociate bulk should be enabled
		assert.ok(page.bulkDissociateButton.isVisible, 'Bulk dissociate button is visible after selecting a skill');
		// before clicking on bulk dissociate button, confirm dissociate modal should not be open
		assert.notOk(page.confirmDissociateModal.isOpen, 'Confirm dissociate modal is not open before clicking bulk dissociate button');
		await page.bulkDissociateButton.click();

		// should show the dissociate confirm dialog
		assert.true(page.confirmDissociateModal.isOpen, 'Confirm dissociate modal is open after clicking bulk dissociate button');
		// verify the dissociate confirm dialog message
		await page.confirmDissociateModal.confirmButtonClick();
		const dissociateApiArgs = dissociateSpy.getCall(0).args;
		assert.true(dissociateSpy.calledOnce, 'dissociateAgentSkills is called once on confirm dissociate');
		assert.equal(dissociateApiArgs[0], this.agent.id, 'dissociateAgentSkills is called with correct arguments, with agent id');
		assert.deepEqual(dissociateApiArgs[1], skills, 'dissociateAgentSkills is called with correct arguments, with skills');
		assert.ok(successSpy.calledOnce, 'call success flash message on success');
	});

	test('on confirm dissociate, should show error flash if the dissociateAgentSkills method throw error', async function (assert) {
		let skills = [
			{ id: 15, intent: 'request', entities: 'entity_15', proficiency: 1, enable: true, can_be_disassociated: true },
			{ id: 16, intent: 'request', entities: 'entity_16', proficiency: 2, enable: true, can_be_disassociated: true }
		];
		spyOnFetchAgentSkills(this, () => skills);
		const dangerSpy = spyFlashMessage('danger');
		const dissociateSpy = sinon.stub(this.manageSkillsService, 'dissociateAgentSkills').rejects(new Error('Dissociates error occurred!'));
		await renderComponent(this);
		await page.rows.objectAt(0).checkboxCell.click();
		await page.rows.objectAt(1).checkboxCell.click();
		// dissociate bulk should be enabled
		assert.ok(page.bulkDissociateButton.isVisible, 'Bulk dissociate button is visible after selecting a skill');
		// before clicking on bulk dissociate button, confirm dissociate modal should not be open
		assert.notOk(page.confirmDissociateModal.isOpen, 'Confirm dissociate modal is not open before clicking bulk dissociate button');
		await page.bulkDissociateButton.click();

		// should show the dissociate confirm dialog
		assert.true(page.confirmDissociateModal.isOpen, 'Confirm dissociate modal is open after clicking bulk dissociate button');
		// verify the dissociate confirm dialog message
		await page.confirmDissociateModal.confirmButtonClick();
		assert.true(dissociateSpy.calledOnce, 'dissociateAgentSkills is called once on confirm dissociate');
		assert.ok(dangerSpy.calledOnce, 'call danger flash message on error');
		await page.confirmDissociateModal.cancelButtonClick();
		assert.notOk(page.confirmDissociateModal.isOpen, 'Confirm dissociate modal is closed after clicking cancel');
	});

	test('click on inline dissociate button should show the confirm dissociate modal dialog', async function (assert) {
		let skills = [
			{ id: 15, intent: 'request', entities: 'entity_15', proficiency: 1, enable: true, can_be_disassociated: true },
			{ id: 16, intent: 'request', entities: 'entity_16', proficiency: 2, enable: true, can_be_disassociated: true }
		];
		spyOnFetchAgentSkills(this, () => skills);
		const successSpy = spyFlashMessage('success');
		const dissociateSpy = sinon.stub(this.manageSkillsService, 'dissociateAgentSkills').resolves({ successful_count: 1 });
		await renderComponent(this);
		// before clicking on bulk dissociate button, confirm dissociate modal should not be open
		assert.notOk(page.confirmDissociateModal.isOpen, 'Confirm dissociate modal is not open before clicking bulk dissociate button');
		// click on the first row's dissociate button
		await page.rows.objectAt(0).dissociateButton.click();

		// should show the dissociate confirm dialog
		assert.true(page.confirmDissociateModal.isOpen, 'Confirm dissociate modal is open after clicking bulk dissociate button');
		// verify the dissociate confirm dialog message
		await page.confirmDissociateModal.confirmButtonClick();
		const dissociateApiArgs = dissociateSpy.getCall(0).args;
		assert.true(dissociateSpy.calledOnce, 'dissociateAgentSkills is called once on confirm dissociate');
		assert.equal(dissociateApiArgs[0], this.agent.id, 'dissociateAgentSkills is called with correct arguments, with agent id');
		assert.deepEqual(dissociateApiArgs[1], [skills[0]], 'dissociateAgentSkills is called with correct arguments, with skills first row');
		assert.ok(successSpy.calledOnce, 'call success flash message on success');
		// dissociate confirm model should be closed once request success
		assert.notOk(page.confirmDissociateModal.isOpen, 'Confirm dissociate modal is closed after clicking cancel');
	});

	test('click on bulk enable button should show the confirm enable modal dialog', async function (assert) {
		let skills = [
			{ id: 21, intent: 'request', entities: 'entity_21', proficiency: 1, enable: false, can_be_disassociated: true },
			{ id: 22, intent: 'request', entities: 'entity_22', proficiency: 2, enable: false, can_be_disassociated: true }
		];
		spyOnFetchAgentSkills(this, () => skills);
		await renderComponent(this);
		await page.rows.objectAt(0).checkboxCell.click();
		await page.rows.objectAt(1).checkboxCell.click();
		// enable bulk should be enabled
		assert.ok(page.bulkEnableButton.isVisible, 'Bulk enable button is visible after selecting a skill');
		// before clicking on bulk enable button, confirm enable modal should not be open
		assert.notOk(page.confirmSkillEnableModal.isOpen, 'Confirm enable modal is not open before clicking bulk enable button');
		await page.bulkEnableButton.click();

		// should show the enable confirm dialog
		assert.true(page.confirmSkillEnableModal.isOpen, 'Confirm enable modal is open after clicking bulk enable button');
		// verify the enable confirm dialog message
		await page.confirmSkillEnableModal.cancelButtonClick();
		assert.notOk(page.confirmSkillEnableModal.isOpen, 'Confirm enable modal is closed after clicking cancel');
	});

	test('on confirm enable, should call the enableAgentSkills method, with default proficiency 1 and proficiency_updated_manually true', async function (assert) {
		const skills = [
			{ id: 23, intent: 'request', entities: 'entity_23', proficiency: 1, enable: false, can_be_disassociated: true },
			{ id: 24, intent: 'request', entities: 'entity_24', proficiency: 2, enable: false, can_be_disassociated: true }
		];
		spyOnFetchAgentSkills(this, () => skills);
		const successSpy = spyFlashMessage('success');
		const enableSpy = sinon.stub(this.manageSkillsService, 'enableAgentSkills').resolves({ successful_count: 2 });
		await renderComponent(this);
		await page.rows.objectAt(0).checkboxCell.click();
		await page.rows.objectAt(1).checkboxCell.click();
		// enable bulk should be enabled
		assert.ok(page.bulkEnableButton.isVisible, 'Bulk enable button is visible after selecting a skill');
		// before clicking on bulk enable button, confirm enable modal should not be open
		assert.notOk(page.confirmSkillEnableModal.isOpen, 'Confirm enable modal is not open before clicking bulk enable button');
		await page.bulkEnableButton.click();

		// should show the enable confirm dialog
		assert.true(page.confirmSkillEnableModal.isOpen, 'Confirm enable modal is open after clicking bulk enable button');
		// verify the enable confirm dialog message
		await page.confirmSkillEnableModal.confirmButtonClick();
		const enableApiArgs = enableSpy.getCall(0).args;
		assert.true(enableSpy.calledOnce, 'enableAgentSkills is called once on confirm enable');
		assert.deepEqual(enableApiArgs[0], skills.map((skill) => ({ agent_id:this.agent.id, skill_id: skill.id, proficiency: 1, proficiency_updated_manually: true })), 'enableAgentSkills is called with correct arguments, with skills');
		assert.ok(successSpy.calledOnce, 'call success flash message on success');
	});

	test('on confirm enable, should show error flash if the enableAgentSkills method throw error', async function (assert) {
		let skills = [
			{ id: 25, intent: 'request', entities: 'entity_25', proficiency: 1, enable: false, can_be_disassociated: true },
			{ id: 26, intent: 'request', entities: 'entity_26', proficiency: 2, enable: false, can_be_disassociated: true }
		];
		spyOnFetchAgentSkills(this, () => skills);
		const dangerSpy = spyFlashMessage('danger');
		const enableSpy = sinon.stub(this.manageSkillsService, 'enableAgentSkills').rejects(new Error('Enable error occurred!'));
		await renderComponent(this);
		await page.rows.objectAt(0).checkboxCell.click();
		await page.rows.objectAt(1).checkboxCell.click();
		// enable bulk should be enabled
		assert.ok(page.bulkEnableButton.isVisible, 'Bulk enable button is visible after selecting a skill');
		// before clicking on bulk enable button, confirm enable modal should not be open
		assert.notOk(page.confirmSkillEnableModal.isOpen, 'Confirm enable modal is not open before clicking bulk enable button');
		await page.bulkEnableButton.click();

		// should show the enable confirm dialog
		assert.true(page.confirmSkillEnableModal.isOpen, 'Confirm enable modal is open after clicking bulk enable button');
		// verify the enable confirm dialog message
		await page.confirmSkillEnableModal.confirmButtonClick();
		assert.true(enableSpy.calledOnce, 'enableAgentSkills is called once on confirm enable');
		assert.ok(dangerSpy.calledOnce, 'call danger flash message on error');
		await page.confirmSkillEnableModal.cancelButtonClick();
		assert.notOk(page.confirmSkillEnableModal.isOpen, 'Confirm enable modal is closed after clicking cancel');
	});

	test('on confirm enable from inline, should call the enableAgentSkills method, as proficiency_updated_manually: true, and current skill proficiency:3 ', async function (assert) {
		const skills = [
			{ id: 18, intent: 'request', entities: 'entity_18', proficiency: 3, enable: false, can_be_disassociated: true, fs_proficiency_suggestion: 2 }
		];
		spyOnFetchAgentSkills(this, () => skills);
		const successSpy = spyFlashMessage('success');
		const enableSpy = sinon.stub(this.manageSkillsService, 'enableAgentSkills').resolves({ successful_count: 1 });
		await renderComponent(this);
		// click on the first row's status switch to enable
		await page.rows.objectAt(0).statusCell.toggleSwitch.click();

		// should show the enable confirm dialog
		assert.true(page.confirmSkillEnableModal.isOpen, 'Confirm enable modal is open after clicking inline enable button');
		await page.confirmSkillEnableModal.confirmButtonClick();
		const enableApiArgs = enableSpy.getCall(0).args;
		assert.true(enableSpy.calledOnce, 'enableAgentSkills is called once on confirm enable');
		assert.deepEqual(enableApiArgs[0], [{ agent_id: this.agent.id, skill_id: skills[0].id, proficiency: skills[0].proficiency, proficiency_updated_manually: true }], 'enableAgentSkills is called with correct arguments, with single skill');
		assert.ok(successSpy.calledOnce, 'call success flash message on success');
		assert.notOk(page.confirmSkillEnableModal.isOpen, 'Confirm enable modal is closed after success');
	});

	test('should send with proficiency_updated_manually:false if select the go with freshservice suggestion', async function (assert) {
		const skills = [
			{ id: 18, intent: 'request', entities: 'entity_18', proficiency: 3, enable: false, can_be_disassociated: true, fs_proficiency_suggestion: 2 }
		];
		spyOnFetchAgentSkills(this, () => skills);
		const successSpy = spyFlashMessage('success');
		const enableSpy = sinon.stub(this.manageSkillsService, 'enableAgentSkills').resolves({ successful_count: 1 });
		await renderComponent(this);
		// click on the first row's status switch to enable
		await page.rows.objectAt(0).statusCell.toggleSwitch.click();

		// should show the enable confirm dialog
		assert.true(page.confirmSkillEnableModal.isOpen, 'Confirm enable modal is open after clicking inline enable button');
		// manual should be selected by default
		assert.true(page.confirmSkillEnableModal.proficiencyUpdateTypeManual.isSelected, 'Proficiency update type manual is selected by default');
		// click on the auto proficiency update type
		await page.confirmSkillEnableModal.proficiencyUpdateTypeAuto.clickRadioOption();
		// click on confirm button
		await page.confirmSkillEnableModal.confirmButtonClick();
		const enableApiArgs = enableSpy.getCall(0).args;
		assert.true(enableSpy.calledOnce, 'enableAgentSkills is called once on confirm enable');
		assert.deepEqual(enableApiArgs[0], [{ agent_id: this.agent.id, skill_id: skills[0].id, proficiency_updated_manually: false }], 'enableAgentSkills is called with correct arguments, with single skill');
		assert.ok(successSpy.calledOnce, 'call success flash message on success');
		assert.notOk(page.confirmSkillEnableModal.isOpen, 'Confirm enable modal is closed after success');
	});

	test('should send the new proficiency if select the manual proficiency update type', async function (assert) {
		const skills = [
			{ id: 18, intent: 'request', entities: 'entity_18', proficiency: 1, enable: false, can_be_disassociated: true, fs_proficiency_suggestion: 2 }
		];
		spyOnFetchAgentSkills(this, () => skills);
		const successSpy = spyFlashMessage('success');
		const enableSpy = sinon.stub(this.manageSkillsService, 'enableAgentSkills').resolves({ successful_count: 1 });
		await renderComponent(this);
		// click on the first row's status switch to enable
		await page.rows.objectAt(0).statusCell.toggleSwitch.click();

		// should show the enable confirm dialog
		assert.true(page.confirmSkillEnableModal.isOpen, 'Confirm enable modal is open after clicking inline enable button');
		// manual should be selected by default
		assert.true(page.confirmSkillEnableModal.proficiencyUpdateTypeManual.isSelected, 'Proficiency update type manual is selected by default');
		await page.confirmSkillEnableModal.proficiencyUpdateTypeManual.clickRadioOption();
		await page.confirmSkillEnableModal.proficiencyUpdateTypeManual.openDropdown();
		await page.confirmSkillEnableModal.proficiencyUpdateTypeManual.proficiencyOptions.objectAt(1).click(); // select proficiency intermediate(2)
		await page.confirmSkillEnableModal.confirmButtonClick();
		const enableApiArgs = enableSpy.getCall(0).args;
		assert.true(enableSpy.calledOnce, 'enableAgentSkills is called once on confirm enable');
		assert.deepEqual(enableApiArgs[0], [{ agent_id: this.agent.id, skill_id: skills[0].id, proficiency: 2, proficiency_updated_manually: true }], 'enableAgentSkills is called with correct arguments, with single skill');
		assert.ok(successSpy.calledOnce, 'call success flash message on success');
		assert.notOk(page.confirmSkillEnableModal.isOpen, 'Confirm enable modal is closed after success');
	});

	test('should show associate skills modal when clicking on associate skills button', async function (assert) {
		spyOnFetchAgentSkills(this, () => generateAgentSkills(2));
		await renderComponent(this);
		assert.ok(page.isTableVisible, 'Agent skills list table is rendered inside modal');
		assert.strictEqual(page.rows.length, 2, 'Two agent skill rows are rendered');
		assert.ok(page.associateSkillsButton.isVisible, 'Associate skills button is visible');

		await page.associateSkillsButton.click();
		assert.true(manageSkillsList.bulkAssociationModal.isVisible, 'Associate skills modal is open after clicking associate skills button');
	});

	test('should able to save associate skills for the agent', async function (assert) {
		spyOnFetchAgentSkills(this, () => generateAgentSkills(2));
		const successFlash = spyFlashMessage("success");
		await renderComponent(this);
		assert.ok(page.isTableVisible, 'Agent skills list table is rendered inside modal');
		assert.strictEqual(page.rows.length, 2, 'Two agent skill rows are rendered');
		assert.ok(page.associateSkillsButton.isVisible, 'Associate skills button is visible');

		await page.associateSkillsButton.click();
		assert.true(manageSkillsList.bulkAssociationModal.isVisible, 'Associate skills modal is open after clicking associate skills button');
		// Select skills and submit
		await manageSkillsList.selectSkillInDropdown('expert', 'test');
		await manageSkillsList.selectSkillInDropdown('intermediate', 'Request');
		await manageSkillsList.selectSkillInDropdown('beginner', 'Request');
		await manageSkillsList.bulkAssociationModal.submitButton.click();
		assert.true(successFlash.calledOnce, 'Success flash message is shown after association saved');
		assert.false(manageSkillsList.bulkAssociationModal.isVisible, 'Associate skills modal is closed after submitting');
	});

	test('should able to save associate skills from the empty skills', async function (assert) {
		spyOnFetchAgentSkills(this, () => []);
		const successFlash = spyFlashMessage("success");
		await renderComponent(this);
		assert.notOk(page.isTableVisible, 'Agent skills list table should not rendered');
		assert.notOk(page.associateSkillsButton.isVisible, 'header associate skills button should not visible');

		assert.ok(page.associateSkillBtnInEmptyState.isVisible, 'Associate skills button in empty state is visible');
		await page.associateSkillBtnInEmptyState.click();
		assert.true(manageSkillsList.bulkAssociationModal.isVisible, 'Associate skills modal is open after clicking associate skills button');
		// Select skills and submit
		await manageSkillsList.selectSkillInDropdown('expert', 'test');
		await manageSkillsList.selectSkillInDropdown('intermediate', 'Request');
		await manageSkillsList.selectSkillInDropdown('beginner', 'Request');
		await manageSkillsList.bulkAssociationModal.submitButton.click();
		assert.true(successFlash.calledOnce, 'Success flash message is shown after association saved');
		assert.false(manageSkillsList.bulkAssociationModal.isVisible, 'Associate skills modal is closed after submitting');
	});

	test('user without manage_agent_skills privilege should only view read only columns', async function (assert) {
		stubCurrentUser({
			privileges: ['view_agents'],
			userData: {
				privileged_workspaces: {
					view_agents: [1]
				}
			}
		});
		spyOnFetchAgentSkills(this, () => generateAgentSkills(2));
		await renderComponent(this);
		assert.ok(page.isTableVisible, 'Agent skills list table is rendered inside modal');
		assert.equal(page.headers.length, 3, 'Only 3 headers are rendered for read only columns');
		assert.equal(page.headers.objectAt(0).dataNameAttr, 'skill', 'Skill header is rendered');
		assert.equal(page.headers.objectAt(1).dataNameAttr, 'proficiency', 'proficiency header is rendered');
		assert.equal(page.headers.objectAt(2).dataNameAttr, 'status', 'Status header is rendered');

		// proficiency cell should be read only
		assert.ok(page.rows.objectAt(0).proficiencyCell.readonly.isVisible, 'should show proficiency in read-only mode for first row');	
		assert.ok(page.rows.objectAt(1).proficiencyCell.readonly.isVisible, 'should show proficiency in read-only mode for second row');

		// status cell should be read only
		assert.ok(page.rows.objectAt(0).statusCell.toggleSwitch.isDisabled, 'should be disabled for first row');
		assert.ok(page.rows.objectAt(1).statusCell.toggleSwitch.isDisabled, 'should be disabled for second row');
	});

	test('user with manage_agent_skills privilege should editable views', async function (assert) {
		spyOnFetchAgentSkills(this, () => generateAgentSkills(2));
		await renderComponent(this);
		assert.ok(page.isTableVisible, 'Agent skills list table is rendered inside modal');
		assert.equal(page.headers.length, 5, 'all 5 columns headers are rendered');
		assert.equal(page.headers.objectAt(0).dataNameAttr, 'isSelected', 'checkbox header is rendered');
		assert.equal(page.headers.objectAt(1).dataNameAttr, 'skill', 'Skill header is rendered');
		assert.equal(page.headers.objectAt(2).dataNameAttr, 'proficiency', 'proficiency header is rendered');
		assert.equal(page.headers.objectAt(3).dataNameAttr, 'status', 'Status header is rendered');
		assert.equal(page.headers.objectAt(4).dataNameAttr, 'row_action', 'row_action header is rendered');

		// proficiency cell should be editable
		assert.notOk(page.rows.objectAt(0).proficiencyCell.readonly.isVisible, 'should show proficiency in edit mode for first row');	
		assert.notOk(page.rows.objectAt(1).proficiencyCell.readonly.isVisible, 'should show proficiency in edit mode mode for second row');

		// status cell should be editable
		assert.notOk(page.rows.objectAt(0).statusCell.toggleSwitch.isDisabled, 'should be enabled, and editable for first row');
		assert.notOk(page.rows.objectAt(1).statusCell.toggleSwitch.isDisabled, 'should be enabled, and editable for second row');
	});
});
