import sinon from 'sinon';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import page from 'freshservice/tests/pages/components/admin/manage-skills/agent-skills';

import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

// Helper to generate agent skills data
function generateAgentSkills(count = 5, overrides = {}) {
  return Array.from({ length: count }, (_, i) => ({
    id: 1000 + i,
    intent: 'request',
    entities: `entity_${i}`,
    proficiency: 1,
    enable: i % 2 === 0,
    associated_by_system: i % 4 === 0,
    fs_proficiency_suggestion: ((i + 1) % 3) + 1,
    can_be_disassociated: i % 5 !== 0,
    ...overrides,
  }));
}

// spy for fetchAgentSkills method in manageSkillsService
const spyOnFetchAgentSkills = (context, resultProviderFn) => {
  sinon.stub(context.manageSkillsService, 'fetchAgentSkills').callsFake((params = {}) => {
    const pageSize = 30;
    const start = (params.page - 1) * pageSize;
    const end = start + pageSize;

    let data = resultProviderFn();
    if (params.filter && params.filter !== 'all') {
      data = data.filter((d) => d.intent === params.filter);
    }
    if (params.search) {
      data = data.filter((d) => d.entities.includes(params.search));
    }

    const skills = data.slice(start, end);

    return Promise.resolve({ skills: skills, meta: { count: data.length, totalItems: data.length } })
  });
}

module('Integration | Component | admin/manage-skills/agent-skills/list', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function() {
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
    this.onAssociateSkills = () => {};
    this.hideTopAssociateBtn = () => {};
    this.showConfirmDissociateModal = () => {};
    this.showConfirmSkillEnableModal = () => {}
    this.flashMessageHandler = null;
  });

  async function renderComponent(context, args = {}) {
    context.setProperties(args);
    await render(hbs`
		<div class="manage-agent-skills-slider">
			<Admin::ManageSkills::AgentSkills::List
				@listParentContainer=".manage-agent-skills-slider"
				@agent={{this.agent}}
				@showAssociateSkillsModal={{this.onAssociateSkills}}
				@hideTopAssociateBtn={{this.hideTopAssociateBtn}}
				@showConfirmDissociateModal={{this.showConfirmDissociateModal}}
				@showConfirmSkillEnableModal={{this.showConfirmSkillEnableModal}}
				@flashMessageHandler={{this.flashMessageHandler}}
			/>
		</div>`);
  }

  test('it renders empty state when no data', async function(assert) {
    let skills = [];
    spyOnFetchAgentSkills(this, () => skills);

    await renderComponent(this);
    assert.ok(page.isEmptyStateVisible, 'Shows empty state');
  });

  test('it renders table rows when data is present', async function(assert) {
    let skills = generateAgentSkills(5);
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);
    assert.ok(page.isTableVisible, 'Table is rendered');
  });

  test('search input triggers search and shows results', async function(assert) {
    let skills = generateAgentSkills(5);
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);
    assert.ok(page.agentSkillSearchInput, 'Search input exists');
    await page.fillSearch('entity_1');
    await page.triggerKeyUpOnSearchField({ which: 13 });
    assert.ok(page.isTableVisible, 'Table is rendered after search');
  });

  test('search input with no results shows empty state', async function(assert) {
    let skills = generateAgentSkills(5);
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);
    assert.ok(page.isTableVisible, 'Table is rendered initially');
    skills = []; // reset skills to empty for search
    await page.fillSearch('no-match');
    await page.triggerKeyUpOnSearchField({ which: 13 });
    assert.ok(page.isEmptyStateVisible, 'Shows empty state for no search results');
  });

  test('search result fetch all skills of an agent, if search term removed from search input', async function(assert) {
    let skills = generateAgentSkills(5);
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);
    assert.ok(page.isTableVisible, 'Table is rendered initially');
    await page.fillSearch('no-match');
    skills = []; // assign empty skills to simulate no results
    await page.triggerKeyUpOnSearchField({ which: 13 });
    assert.ok(page.isEmptyStateVisible, 'Shows empty state for no search results');
    skills = generateAgentSkills(5); // reset skills to original for full fetch
    await page.fillSearch('');
    await page.triggerKeyUpOnSearchField({ which: 13 });
    assert.ok(page.isTableVisible, 'Table is rendered after search');
  });

  test('filter dropdown works and filters data', async function(assert) {
    let skills = generateAgentSkills(5);
    spyOnFetchAgentSkills(this, () => skills);

    await renderComponent(this);
    await page.openFilter();
    await page.filterOptions[2].click(); // select 3rd option in the filter, that is intent of 'request'
    assert.ok(page.isTableVisible, 'Table is rendered after filter');
  });

  test('show empty state, on filter view return empty skills', async function(assert) {
    let skills = generateAgentSkills(5);
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);
    assert.ok(page.isTableVisible, 'Table is rendered after filter');
    skills = []; // assign empty skills to simulate no results on filter
    await page.openFilter();
    await page.filterOptions[1].click();
    assert.ok(page.isEmptyStateVisible, 'Shows empty state for no skills, for the filter view');
  });

  test('lists skill name, multiple entities, and max chars', async function(assert) {
    let longName = 'a'.repeat(255);
    let skills = [
      { id: 1, intent: 'request', entities: 'entity_1', proficiency: 1, enable: true, can_be_disassociated: true },
      { id: 2, intent: 'request', entities: 'entity_1,entity_2', proficiency: 1, enable: true, can_be_disassociated: true },
      { id: 3, intent: 'request', entities: longName, proficiency: 1, enable: true, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);
    assert.dom('.agent-skills-list-table').hasTextContaining('entity_1', 'Skill name listed');
    assert.dom('.agent-skills-list-table').hasTextContaining('entity_1,entity_2', 'Multiple entities listed');
    assert.dom('.agent-skills-list-table').hasTextContaining(longName, 'Max chars listed');
  });

  test('lists proficiency status for all levels', async function(assert) {
    const skills = [
      { id: 1, intent: 'request', entities: 'entity_1', proficiency: 1, enable: true, can_be_disassociated: true },
      { id: 2, intent: 'request', entities: 'entity_2', proficiency: 2, enable: true, can_be_disassociated: true },
      { id: 3, intent: 'request', entities: 'entity_3', proficiency: 3, enable: true, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);
    assert.ok(page.rows.objectAt(0).isBeginner, 'First row is beginner');
    assert.ok(page.rows.objectAt(1).isIntermediate, 'Second row is intermediate');
    assert.ok(page.rows.objectAt(2).isExpert, 'Third row is expert');
  });

  test('lists enabled and disabled status of skills', async function(assert) {
    let skills = [
      { id: 1, intent: 'request', entities: 'entity_1', proficiency: 1, enable: true, can_be_disassociated: true },
      { id: 2, intent: 'request', entities: 'entity_2', proficiency: 2, enable: false, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);

    await renderComponent(this);
    assert.ok(page.rows.objectAt(0).isEnabled, 'First row is enabled');
    assert.notOk(page.rows.objectAt(1).isEnabled, 'Second row is disabled');
  });

  test('shows error and resets state when fetchAgentSkills throws', async function(assert) {
    let dangerSpy = spyFlashMessage('danger');
    spyOnFetchAgentSkills(this, () => { throw new Error('Error occurred'); });
    await renderComponent(this);
    assert.ok(dangerSpy.called, 'Flash message danger called on error');
    assert.ok(page.isEmptyStateVisible, 'Empty state is shown on error');
  });

  test('pagination: clicking next loads next set of items', async function(assert) {
    const skills = generateAgentSkills(33);
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);
    assert.strictEqual(page.rows.length, 30, 'First page shows 30 items');
    assert.notEqual(page.rows.objectAt(0).skillTitle.indexOf(skills[0].intent), -1, 'First row is first skill');
    assert.notOk(page.pagination.next.disabled, 'Next button is not disabled, as it is the first page');
    assert.ok(page.pagination.prev.disabled, 'Prev button is disabled, as it is the first page');
    // click next button
    await page.pagination.next.click();
    assert.strictEqual(page.rows.length, 3, 'Second page shows next 3 items');
    assert.notEqual(page.rows.objectAt(0).skillTitle.indexOf(skills[30].intent), -1, 'First row on page 2 is 31st skill');
    assert.notOk(page.pagination.prev.disabled, 'Prev button is not disabled, after next');
    assert.ok(page.pagination.next.disabled, 'Next button is disabled, as it is the last page');
    // click prev button, to go to the first page
    await page.pagination.prev.click();
    assert.strictEqual(page.rows.length, 30, 'First page shows 30 items');
    assert.notEqual(page.rows.objectAt(0).skillTitle.indexOf(skills[0].intent), -1, 'First row is first skill');
    assert.notOk(page.pagination.next.disabled, 'Next button is not disabled, as it is the first page');
    assert.ok(page.pagination.prev.disabled, 'Prev button is disabled, as it is the first page');
  });

  test('dissociate button is disabled for skill with associated_by_system', async function(assert) {
    let skills = [
      { id: 1, intent: 'request', entities: 'entity_1', proficiency: 1, enable: true, can_be_disassociated: true, associated_by_system: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);

    await renderComponent(this);
    assert.ok(page.rows.objectAt(0).dissociateButton.isDisabled, 'Dissociate button is disabled for associated_by_system skill');
  });

  test('dissociate button is disabled for skill with can_be_disassociated false', async function(assert) {
    let skills = [
      { id: 2, intent: 'request', entities: 'entity_2', proficiency: 1, enable: true, can_be_disassociated: false, associated_by_system: false }
    ];
    spyOnFetchAgentSkills(this, () => skills);

    await renderComponent(this);
    assert.ok(page.rows.objectAt(0).dissociateButton.isDisabled, 'Dissociate button is disabled for can_be_disassociated false');
  });

  test('dissociate button is enabled for skill with can_be_disassociated true and not associated_by_system', async function(assert) {
    let skills = [
      { id: 3, intent: 'request', entities: 'entity_3', proficiency: 1, enable: true, can_be_disassociated: true, associated_by_system: false }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);
    assert.notOk(page.rows.objectAt(0).dissociateButton.isDisabled, 'Dissociate button is enabled when can_be_disassociated is true and not associated_by_system');
  });

  test('dissociate button is disabled for skill with associated_by_system and shows tooltip on hover with system associate message', async function(assert) {
    let skills = [
      { id: 1, intent: 'request', entities: 'entity_1', proficiency: 1, enable: true, can_be_disassociated: true, associated_by_system: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);

    await renderComponent(this);
    assert.ok(page.rows.objectAt(0).dissociateButton.isDisabled, 'Dissociate button is disabled');
    await page.rows.objectAt(0).dissociateButton.hover();
    assert.ok(page.rows.objectAt(0).dissociateButtonTooltip.isVisible, 'Tooltip is visible on hover');
    assert.notEqual(page.rows.objectAt(0).dissociateButtonTooltip.text.indexOf('by_system'), -1, 'recently used skill i18n text shown');
  });

  test('dissociate button is disabled for can_be_disassociated false and shows tooltip on hover', async function(assert) {
    let skills = [
      { id: 4, intent: 'request', entities: 'entity_4', proficiency: 1, enable: true, can_be_disassociated: false, associated_by_system: false }
    ];
    spyOnFetchAgentSkills(this, () => skills);

    await renderComponent(this);
    assert.ok(page.rows.objectAt(0).dissociateButton.isDisabled, 'Dissociate button is disabled');
    await page.rows.objectAt(0).dissociateButton.hover();
    assert.ok(page.rows.objectAt(0).learnMoreTooltip.isVisible, 'Tooltip is visible on hover');
    assert.notEqual(page.rows.objectAt(0).learnMoreTooltip.i18nTextWithLearnLink.indexOf('recently_used_skills'), -1, 'recently used skill i18n text shown');
  });

  test('on click of dissociate button, should call the passed action', async function(assert) {
    let skills = [
      { id: 4, intent: 'request', entities: 'entity_4', proficiency: 1, enable: true, can_be_disassociated: true, associated_by_system: false }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    const showConfirmDissociateModal = sinon.spy();
    await renderComponent(this, {showConfirmDissociateModal: showConfirmDissociateModal});
    assert.notOk(page.rows.objectAt(0).dissociateButton.isDisabled, 'Dissociate button should be enabled');
    await page.rows.objectAt(0).dissociateButton.click();
    assert.ok(showConfirmDissociateModal.calledOnce, 'onDissociateSkill action called once');
    const calledArgs = showConfirmDissociateModal.getCall(0).args[0];
    assert.deepEqual(calledArgs.skills, [skills[0]], 'onDissociateSkill action called with correct arguments with row clicked skill');
    assert.true(calledArgs.isInlineAction, 'onDissociateSkill action called with correct arguments with inlineAction as true');
  });

  test('if skill is enabled, proficiency is in edit mode; if disabled, proficiency is not in edit mode', async function(assert) {
    let skills = [
      { id: 1, intent: 'request', entities: 'entity_1', proficiency: 2, enable: true, can_be_disassociated: true },
      { id: 2, intent: 'request', entities: 'entity_2', proficiency: 1, enable: false, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);

    assert.notOk(page.rows.objectAt(0).proficiencyCell.readonly.isVisible, 'should not show proficiency in read-only mode for enabled skill');
    assert.ok(page.rows.objectAt(0).proficiencyCell.editable.isVisible, 'should show proficiency in edit mode for enabled skill');

    assert.ok(page.rows.objectAt(1).proficiencyCell.readonly.isVisible, 'should show proficiency in read-only mode for disabled skill');
    assert.notOk(page.rows.objectAt(1).proficiencyCell.editable.isVisible, 'should not show proficiency in edit mode for disabled skill');
  });

  test('on click of proficiency dropdown and save, calls manage-skills service update method', async function(assert) {
    let skills = [
      { id: 1, intent: 'request', entities: 'entity_1', proficiency: 1, enable: true, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    // spy for updateAgentSkill method
    let updateSpy = sinon.stub(this.manageSkillsService, 'updateAgentSkill').resolves({ successful_count: 1});

    await renderComponent(this);
    // open dropdown
    await page.rows.objectAt(0).proficiencyCell.editable.openDropdown();

    // Simulate selecting a new proficiency value, e.g., expert (3)
    await page.rows.objectAt(0).proficiencyCell.editable.options.objectAt(2).click();

    assert.ok(updateSpy.calledOnce, 'updateAgentSkills called on option select');
    assert.deepEqual(updateSpy.getCall(0).args[0],
      { agent_id: this.agent.id, skill_id: skills[0].id, proficiency: 3, proficiency_updated_manually: true }, 'updateAgentSkills called with correct params');
  });

  test('shows flash message on successful proficiency update', async function(assert) {
    let skills = [
      { id: 1, intent: 'request', entities: 'entity_1', proficiency: 1, enable: true, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    // spy for updateAgentSkill method
    sinon.stub(this.manageSkillsService, 'updateAgentSkill').resolves({ successful_count: 1});
    let successSpy = spyFlashMessage('success');

    await renderComponent(this);
    // open dropdown
    await page.rows.objectAt(0).proficiencyCell.editable.openDropdown();

    // Simulate selecting a new proficiency value, e.g., expert (3)
    await page.rows.objectAt(0).proficiencyCell.editable.options.objectAt(2).click();

    assert.ok(successSpy.called, 'Success flash message shown on update');
  });

  test('shows danger flash message on proficiency update failure', async function(assert) {
    let skills = [
      { id: 1, intent: 'request', entities: 'entity_1', proficiency: 1, enable: true, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    // spy for updateAgentSkill method
    sinon.stub(this.manageSkillsService, 'updateAgentSkill').rejects(new Error('Update failed'));
    let dangerSpy = spyFlashMessage('danger');

    await renderComponent(this);
    // open dropdown
    await page.rows.objectAt(0).proficiencyCell.editable.openDropdown();

    // Simulate selecting a new proficiency value, e.g., expert (3)
    await page.rows.objectAt(0).proficiencyCell.editable.options.objectAt(2).click();

    assert.ok(dangerSpy.called, 'Danger flash message shown on update failure');
  });

  test('should render status switch as enabled for skill enabled', async function(assert) {
    let skills = [
      { id: 1, intent: 'request', entities: 'entity_1', proficiency: 2, enable: true, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);
    assert.ok(page.rows.objectAt(0).statusCell.toggleSwitch.isChecked, 'Status switch is enabled for enabled skill');
  });

  test('should render status switch as disabled for skill disabled', async function(assert) {
    let skills = [
      { id: 2, intent: 'request', entities: 'entity_2', proficiency: 1, enable: false, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);
    assert.notOk(page.rows.objectAt(0).statusCell.toggleSwitch.isChecked, 'Status switch is disabled for disabled skill');
  });

  test('should disable the skill and show success flash', async function(assert) {
    let skills = [
      { id: 3, intent: 'request', entities: 'entity_3', proficiency: 1, enable: true, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    let updateSpy = sinon.stub(this.manageSkillsService, 'disableAgentSkills').resolves({ successful_count: 1 });
    let successSpy = spyFlashMessage('success');
    await renderComponent(this);

    await page.rows.objectAt(0).statusCell.toggleSwitch.click();
    assert.ok(updateSpy.calledOnce, 'disableAgentSkills called on status switch');
    assert.ok(successSpy.called, 'Success flash message shown on status update');
    assert.notOk(page.rows.objectAt(0).statusCell.toggleSwitch.isChecked, 'Status switch is disabled after update');
  });

  test('should revert status switch to enabled on failure when try to disable the skill and show error flash message', async function(assert) {
    let skills = [
      { id: 4, intent: 'request', entities: 'entity_4', proficiency: 1, enable: true, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    sinon.stub(this.manageSkillsService, 'disableAgentSkills').rejects(new Error('Update failed'));
    let dangerSpy = spyFlashMessage('danger');
    await renderComponent(this);
    // before clicking the switch, it should be enabled
    assert.ok(page.rows.objectAt(0).statusCell.toggleSwitch.isChecked, 'Status switch is enabled before click');
    // click the switch to disable the skill
    await page.rows.objectAt(0).statusCell.toggleSwitch.click();
    assert.ok(dangerSpy.called, 'Danger flash message shown on status update failure');
    // should revert the switch to enabled
    assert.ok(page.rows.objectAt(0).statusCell.toggleSwitch.isChecked, 'Status switch reverted to enabled after failure');
  });

  test('should not show proficiency update dialog if current proficiency and fs_suggested_proficiency are same and show success flash message', async function(assert) {
    let skills = [
      { id: 5, intent: 'request', entities: 'entity_5', proficiency: 2, fs_proficiency_suggestion: 2, enable: false, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    let updateSpy = sinon.stub(this.manageSkillsService, 'enableAgentSkills').resolves({ successful_count: 1 });
    const showConfirmSkillEnableModalSpy = sinon.spy();
    const successSpy = spyFlashMessage('success');
    await renderComponent(this, { showConfirmSkillEnableModal: showConfirmSkillEnableModalSpy });

    // should be unchecked before clicking the switch
    assert.notOk(page.rows.objectAt(0).statusCell.toggleSwitch.isChecked, 'Status switch is disabled before click');
    // click the switch to enable the skill
    await page.rows.objectAt(0).statusCell.toggleSwitch.click();
    assert.ok(updateSpy.calledOnce, 'enableAgentSkills called on status switch');
    assert.ok(successSpy.called, 'Success flash message shown on status update');
    assert.ok(showConfirmSkillEnableModalSpy.notCalled, 'Proficiency update dialog is not shown');
  });

  test('should not show proficiency update dialog if current proficiency and fs_proficiency_suggestion are same and should show error flash message if update method throw error', async function(assert) {
    let skills = [
      { id: 6, intent: 'request', entities: 'entity_6', proficiency: 2, fs_proficiency_suggestion: 2, enable: false, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    sinon.stub(this.manageSkillsService, 'enableAgentSkills').rejects(new Error('Update failed'));
    const dangerSpy = spyFlashMessage('danger');
    await renderComponent(this);
    // should be unchecked before clicking the switch
    assert.notOk(page.rows.objectAt(0).statusCell.toggleSwitch.isChecked, 'Status switch is disabled before click');
    // click the switch to enable the skill
    await page.rows.objectAt(0).statusCell.toggleSwitch.click();
    assert.ok(dangerSpy.called, 'Error flash message shown on status update failure');
    // should revert the switch to disabled status
    assert.notOk(page.rows.objectAt(0).statusCell.toggleSwitch.isChecked, 'Status switch reverted to disabled after failure');
  });

  test('should call parent method to show status enable modal if proficiency and fs_proficiency_suggestion are not equal', async function(assert) {
    let skills = [
      { id: 7, intent: 'request', entities: 'entity_7', proficiency: 1, fs_proficiency_suggestion: 2, enable: false, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    let showConfirmSkillEnableModalSpy = sinon.spy();
    await renderComponent(this, { showConfirmSkillEnableModal: showConfirmSkillEnableModalSpy });
    // should be unchecked before clicking the switch
    assert.notOk(page.rows.objectAt(0).statusCell.toggleSwitch.isChecked, 'Status switch is disabled before click');
    // click the switch to enable the skill
    await page.rows.objectAt(0).statusCell.toggleSwitch.click();
    assert.ok(showConfirmSkillEnableModalSpy.calledOnce, 'Parent method called to show status enable modal');
    const confirmEnableSkillModalArgs = showConfirmSkillEnableModalSpy.getCall(0).args[0];
    assert.deepEqual(confirmEnableSkillModalArgs.skills, skills, 'should call the parent method with skills array');
    assert.true(confirmEnableSkillModalArgs.isInlineAction, 'should call the parent method with isInlineAction as true');
    assert.strictEqual(typeof confirmEnableSkillModalArgs.onCancelConfirmCB, 'function', 'should call the parent method with onCancelConfirmCB as function');
  });

  test('should show bulk actions buttons when at least one skill is selected', async function(assert) {
    let skills = generateAgentSkills(5);
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);
    assert.notOk(page.bulkEnableButton.isVisible, 'Bulk enable button is not visible initially');
    assert.notOk(page.bulkDisableButton.isVisible, 'Bulk disable button is not visible initially');
    assert.notOk(page.bulkDissociateButton.isVisible, 'Bulk dissociate button is not visible initially');
    // select first skill
    await page.rows.objectAt(0).checkboxCell.click();
    assert.ok(page.bulkEnableButton.isVisible, 'Bulk enable button is visible after selecting a skill');
    assert.ok(page.bulkDisableButton.isVisible, 'Bulk disable button is visible after selecting a skill');
    assert.ok(page.bulkDissociateButton.isVisible, 'Bulk dissociate button is visible after selecting a skill');
  });

  test('bulk enable button should be disabled if only enabled skills are selected', async function(assert) {
    let skills = [
      { id: 1, intent: 'request', entities: 'entity_1', proficiency: 1, enable: true, can_be_disassociated: true },
      { id: 2, intent: 'request', entities: 'entity_2', proficiency: 2, enable: true, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);

    await page.rows.objectAt(0).checkboxCell.click();
    await page.rows.objectAt(1).checkboxCell.click();

    assert.ok(page.bulkEnableButton.isDisabled, 'Bulk enable button is disabled when only enabled skills are selected');
  });

  test('bulk disable button should be disabled if only disabled skills are selected', async function(assert) {
    let skills = [
      { id: 3, intent: 'request', entities: 'entity_3', proficiency: 1, enable: false, can_be_disassociated: true },
      { id: 4, intent: 'request', entities: 'entity_4', proficiency: 2, enable: false, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);

    await page.rows.objectAt(0).checkboxCell.click();
    await page.rows.objectAt(1).checkboxCell.click();

    assert.ok(page.bulkDisableButton.isDisabled, 'Bulk disable button is disabled when only disabled skills are selected');
  });

  test('bulk dissociate button should be disabled if selected skills have one associated_by_system true', async function(assert) {
    let skills = [
      { id: 5, intent: 'request', entities: 'entity_5', proficiency: 1, enable: true, can_be_disassociated: true, associated_by_system: true },
      { id: 6, intent: 'request', entities: 'entity_6', proficiency: 2, enable: true, can_be_disassociated: true, associated_by_system: false }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);

    await page.rows.objectAt(0).checkboxCell.click();
    await page.rows.objectAt(1).checkboxCell.click();

    assert.ok(page.bulkDissociateButton.isDisabled, 'Bulk dissociate button is disabled if any selected skill is associated by system');
  });

  test('bulk dissociate button should be disabled if selected skills have one can_be_disassociated false', async function(assert) {
    let skills = [
      { id: 7, intent: 'request', entities: 'entity_7', proficiency: 1, enable: true, can_be_disassociated: false, associated_by_system: false },
      { id: 8, intent: 'request', entities: 'entity_8', proficiency: 2, enable: true, can_be_disassociated: true, associated_by_system: false }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);

    await page.rows.objectAt(0).checkboxCell.click();
    await page.rows.objectAt(1).checkboxCell.click();

    assert.ok(page.bulkDissociateButton.isDisabled, 'Bulk dissociate button is disabled if any selected skill cannot be dissociated');
  });

  test('click on bulk disable button should call update method and show success flash message', async function(assert) {
    let skills = [
      { id: 9, intent: 'request', entities: 'entity_9', proficiency: 1, enable: true, can_be_disassociated: true },
      { id: 10, intent: 'request', entities: 'entity_10', proficiency: 2, enable: true, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    let updateSpy = sinon.stub(this.manageSkillsService, 'disableAgentSkills').resolves({ successful_count: 2 });
    let successSpy = spyFlashMessage('success');
    await renderComponent(this);

    await page.rows.objectAt(0).checkboxCell.click();
    await page.rows.objectAt(1).checkboxCell.click();
    await page.bulkDisableButton.click();
    assert.ok(updateSpy.calledOnce, 'disableAgentSkills called on bulk disable');
    assert.ok(successSpy.called, 'Success flash message shown on bulk disable');
    assert.deepEqual(updateSpy.getCall(0).args[0], [
      { agent_id: this.agent.id, skill_id: skills[0].id },
      { agent_id: this.agent.id, skill_id: skills[1].id }
    ], 'disableAgentSkills called with correct params for bulk disable');
    assert.notOk(page.bulkDisableButton.isVisible, 'Bulk button should not be visible after perform bulk actions');
  });

  test('click on bulk disable button should show error flash message on update call failure', async function(assert) {
    let skills = [
      { id: 11, intent: 'request', entities: 'entity_11', proficiency: 1, enable: true, can_be_disassociated: true },
      { id: 12, intent: 'request', entities: 'entity_12', proficiency: 2, enable: false, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    sinon.stub(this.manageSkillsService, 'disableAgentSkills').rejects(new Error('Update failed'));
    let dangerSpy = spyFlashMessage('danger');
    await renderComponent(this);

    await page.rows.objectAt(0).checkboxCell.click();
    await page.rows.objectAt(1).checkboxCell.click();
    await page.bulkDisableButton.click();

    assert.ok(dangerSpy.called, 'Error flash message shown on bulk disable failure');
  });

  test('click on bulk enable button should call the show confirm enable parent action', async function(assert) {
    let skills = [
      { id: 13, intent: 'request', entities: 'entity_13', proficiency: 1, enable: false, can_be_disassociated: true },
      { id: 14, intent: 'request', entities: 'entity_14', proficiency: 2, enable: false, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    const showConfirmSkillEnableModalSpy = sinon.spy();
    await renderComponent(this, { showConfirmSkillEnableModal: showConfirmSkillEnableModalSpy });

    await page.rows.objectAt(0).checkboxCell.click();
    await page.rows.objectAt(1).checkboxCell.click();
    await page.bulkEnableButton.click();

    assert.ok(showConfirmSkillEnableModalSpy.calledOnce, 'Parent method called to show confirm enable modal');
    const confirmEnableSkillModalArgs = showConfirmSkillEnableModalSpy.getCall(0).args[0];
    assert.deepEqual(confirmEnableSkillModalArgs.skills, skills, 'should call the parent method with skills array');
    assert.false(confirmEnableSkillModalArgs.isInlineAction, 'should call the parent method with isInlineAction as false, as it is bulk action');
    assert.notOk(confirmEnableSkillModalArgs.onCancelConfirmCB, 'onCancelConfirmCB as function should not be passed for bulk action');
  });

  test('click on bulk dissociate button should call the show confirm dissociate parent action', async function(assert) {
    let skills = [
      { id: 15, intent: 'request', entities: 'entity_15', proficiency: 1, enable: true, can_be_disassociated: true },
      { id: 16, intent: 'request', entities: 'entity_16', proficiency: 2, enable: true, can_be_disassociated: true }
    ];
    spyOnFetchAgentSkills(this, () => skills);
    const showConfirmDissociateModalSpy = sinon.spy();
    await renderComponent(this, { showConfirmDissociateModal: showConfirmDissociateModalSpy });

    await page.rows.objectAt(0).checkboxCell.click();
    await page.rows.objectAt(1).checkboxCell.click();
    await page.bulkDissociateButton.click();

    assert.ok(showConfirmDissociateModalSpy.calledOnce, 'Parent method called to show confirm dissociate modal');
    const confirmDissociateArgs = showConfirmDissociateModalSpy.getCall(0).args[0];
    assert.deepEqual(confirmDissociateArgs.skills, skills, 'should call the parent method with skills array');
  });

  test('should hide bulk actions buttons when no skills are selected', async function(assert) {
    let skills = generateAgentSkills(5);
    spyOnFetchAgentSkills(this, () => skills);
    await renderComponent(this);
    assert.notOk(page.bulkEnableButton.isVisible, 'Bulk enable button is not visible initially');
    assert.notOk(page.bulkDisableButton.isVisible, 'Bulk disable button is not visible initially');
    assert.notOk(page.bulkDissociateButton.isVisible, 'Bulk dissociate button is not visible initially');
  });

  test('should call the parent flashMessageHandler if send as template args', async function(assert) {
    const skills = [
      { id: 11, intent: 'request', entities: 'entity_11', proficiency: 1, enable: true, can_be_disassociated: true },
      { id: 12, intent: 'request', entities: 'entity_12', proficiency: 2, enable: false, can_be_disassociated: true }
    ];
    this.flashMessageHandler = sinon.spy();
    spyOnFetchAgentSkills(this, () => skills);
    sinon.stub(this.manageSkillsService, 'disableAgentSkills').rejects(new Error('Update failed'));
    await renderComponent(this);

    await page.rows.objectAt(0).checkboxCell.click();
    await page.rows.objectAt(1).checkboxCell.click();
    await page.bulkDisableButton.click();

    assert.ok(this.flashMessageHandler.called, 'call the parent flashMessageHandler');
  });
});
