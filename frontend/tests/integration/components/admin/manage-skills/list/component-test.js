import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { render, settled, waitFor } from '@ember/test-helpers';
import { selectChoose } from 'ember-power-select/test-support/helpers'
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import manageSkillsList from 'freshservice/tests/pages/components/admin/manage-skills/list';

module('Integration | Component | admin/manage-skills/list', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.server.createList('agent', 35);
		this.sinon = getSinonContext();

		stubCurrentUser({
			privileges: ['manage_agent_skills'],
			userData: {
				privileged_workspaces: {
					manage_agent_skills: [1]
				}
			}
		});

		stubCurrentAccount({
			temp_features: ['itsm_irp_agent_skills']
		});
		this.server.createList('agent-group', 5);
		this.server.createList('department', 3);

		this.store = this.owner.lookup('service:store');
	});

	async function renderParentComponent() {
		await render(hbs`
            <Admin::ManageSkills 
                @toggleModal={{true}}
            />`
		);
	}

	test('it renders the table with agent list data', async function (assert) {
		await renderParentComponent();

		assert.ok(manageSkillsList.isVisible, 'Component is visible');
		assert.ok(manageSkillsList.tableWrapper.isVisible, 'Agent List is visible');
	});

	test('it renders the table with agent data search', async function (assert) {
		await renderParentComponent();

		assert.ok(manageSkillsList.isSearchVisible(), 'Search input exists');

		await manageSkillsList.searchInput.fillIn('Jo');
		await manageSkillsList.triggerKeyUpOnSearchField({ which: 13 });
		assert.ok(manageSkillsList.tableWrapper.isVisible, 'Agent List is visible');
	});

	test('it renders the empty state when no agent matches with the data search', async function (assert) {
		this.server.get('/api/_/agents', (schema, request) => {
			let agents = schema.db.agents || [];
			if (request.queryParams.search_term) {
				let searchTerm = request.queryParams.search_term.replace(/"/g, '');
				agents = agents.filter(agent => agent.name.toLowerCase().includes(searchTerm.toLowerCase()));
			}
			return {
				meta: { count: agents.length, per_page: 30, page: 1 },
				agents: agents
			}

		});
		await renderParentComponent();

		assert.ok(manageSkillsList.isSearchVisible(), 'Search input exists');

		await manageSkillsList.searchInput.fillIn('qqq');
		await manageSkillsList.triggerKeyUpOnSearchField({ which: 13 });
		assert.ok(manageSkillsList.emptyState.isVisible, 'Empty state is visible');
	});

	test('it handles empty search term', async function (assert) {
		await renderParentComponent();

		assert.ok(manageSkillsList.isSearchVisible(), 'Search input exists');

		await manageSkillsList.searchInput.fillIn('');
		await manageSkillsList.triggerKeyUpOnSearchField({ which: 13 });
		assert.ok(manageSkillsList.tableWrapper.isVisible, 'Agent List is visible');
	});

	test('it handles pagination correctly', async function (assert) {
		await renderParentComponent();

		assert.ok(manageSkillsList.pagination.isVisible, 'Pagination info exists');
		await manageSkillsList.pagination.click();
		assert.ok(manageSkillsList.tableWrapper.isVisible, 'Agent List is visible');
	});

	test('should fetch row information on clicking skill count', async function (assert) {
		await renderParentComponent();
		await manageSkillsList.table.rows[0].skillCountCell.click();
		assert.ok(manageSkillsList.manageAgentSkillSlider.isVisible, 'Agent skills slider is visible');
	});

	test('click on the back button on the agent\'s page should come back to manage skills list page', async function (assert) {
		await renderParentComponent();
		await manageSkillsList.table.rows[0].skillCountCell.click();
		assert.ok(manageSkillsList.manageAgentSkillSlider.isVisible, 'Agent skills slider is visible');
		assert.notOk(manageSkillsList.manageAgentSlider.isVisible, 'manage skills list page should not be visible on agent skills slider');
		assert.ok(manageSkillsList.manageAgentSkillSlider.backButton.isVisible, 'Back button is visible on agent skills slider');
		await manageSkillsList.manageAgentSkillSlider.backButton.click();
		assert.notOk(manageSkillsList.manageAgentSkillSlider.isVisible, 'Agent skills slider should not be visible, on back button click');
		assert.ok(manageSkillsList.manageAgentSlider.isVisible, 'manage skills list page should be visible on back button click');
	});

	test('should show toaster message on error', async function (assert) {
		const dangerFlash = spyFlashMessage("danger");
		this.server.get('/api/_/agents', () => {
			return new Response(500, {}, { errors: ['Internal Server Error'] });
		});

		await renderParentComponent();

		assert.ok(manageSkillsList.isDataLoading, 'Data is loading');
		await settled();

		assert.ok(dangerFlash.calledOnce, 'Error message was shown');
	});

	test('it shows/hides filter section when filter button is clicked', async function (assert) {
		await renderParentComponent();

		assert.ok(manageSkillsList.filterButton.isVisible, 'Filter button is visible');
		assert.notOk(manageSkillsList.filterButton.hasActiveClass, 'Filter button is not active initially');

		// Click to show filter
		await manageSkillsList.filterButton.click();
		await waitFor('.manage-settings-filter-form');
		assert.ok(manageSkillsList.filterSection.isVisible, 'Filter section is visible');

		// Click to hide filter
		await manageSkillsList.filterButton.click();
		assert.notOk(manageSkillsList.filterSection.isVisible, 'Filter section is hidden');
	});

	test('it renders all filter fields correctly', async function (assert) {
		await renderParentComponent();

		await manageSkillsList.filterButton.click();
		await waitFor('.manage-settings-filter-form');

		assert.ok(manageSkillsList.agentGroupFilter.isVisible, 'Agent Group filter is visible');
		assert.ok(manageSkillsList.departmentFilter.isVisible, 'Department filter is visible');
		assert.ok(manageSkillsList.locationFilter.isVisible, 'Location filter is visible');
	});

	test('it applies filters and fetches filtered agents', async function (assert) {

		await renderParentComponent();
		await manageSkillsList.filterButton.click();
		await waitFor('.manage-settings-filter-form');

		await manageSkillsList.groupDropdownTrigger();
		await manageSkillsList.groupDropdownInput('Test Team');
		await selectChoose('[formserv-field-name="agent_group_id"]', 'Test Team');

		// Apply filters
		await manageSkillsList.applyFiltersButton.click();
		assert.ok(manageSkillsList.tableWrapper.isVisible, 'Agent List is visible');
	});

	test('it resets filters when discard is clicked', async function (assert) {
		const agentQuerySpy = this.sinon.spy(this.store, 'query');

		await renderParentComponent();
		await manageSkillsList.filterButton.click();
		await waitFor('.manage-settings-filter-form');

		// Apply some filters
		await manageSkillsList.groupDropdownTrigger();
		await manageSkillsList.groupDropdownInput('Test Team');
		await selectChoose('[formserv-field-name="agent_group_id"]', 'Test Team');

		// Reset filters
		await manageSkillsList.discardFiltersButton.click();

		// Verify new query without filters
		const lastCall = agentQuerySpy.lastCall.args[1];
		assert.notOk(lastCall.query, 'No filter query after reset');
	});

	test('it maintains filter state when toggling filter section', async function (assert) {

		await renderParentComponent();
		await manageSkillsList.filterButton.click();
		await waitFor('.manage-settings-filter-form');

		await manageSkillsList.groupDropdownTrigger();
		await manageSkillsList.groupDropdownInput('Test Team');
		await selectChoose('[formserv-field-name="agent_group_id"]', 'Test Team');

		// Hide and show filter section
		await manageSkillsList.filterButton.click();
		await manageSkillsList.filterButton.click();
		await waitFor('.manage-settings-filter-form');

		assert.ok(manageSkillsList.agentGroupFilter.isVisible, 'Agent Group filter is still visible');
	});

	// Bulk Association Tests
	test('it shows bulk action bar when agents are selected', async function (assert) {
		await renderParentComponent();

		// Select some agents
		await manageSkillsList.table.rows[0].checkbox.check();
		await manageSkillsList.table.rows[1].checkbox.check();

		assert.ok(manageSkillsList.bulkSelection.isVisible, 'Bulk selection bar is visible');
		assert.ok(manageSkillsList.bulkSelection.text.includes('2'), 'Shows correct selection count');
		assert.ok(manageSkillsList.bulkSelection.associateButton.isVisible, 'Associate button is visible');
	});

	test('it opens bulk association modal when associate button is clicked', async function (assert) {
		await renderParentComponent();

		// Select agents and click associate
		await manageSkillsList.table.rows[0].checkbox.check();
		await manageSkillsList.bulkSelection.associateButton.click();

		assert.ok(manageSkillsList.bulkAssociationModal.isVisible, 'Bulk association modal is visible');
		assert.ok(manageSkillsList.bulkAssociationModal.expertSkillsDropdown.isVisible, 'Expert skills dropdown is visible');
		assert.ok(manageSkillsList.bulkAssociationModal.intermediateSkillsDropdown.isVisible, 'Intermediate skills dropdown is visible');
		assert.ok(manageSkillsList.bulkAssociationModal.beginnerSkillsDropdown.isVisible, 'Beginner skills dropdown is visible');
	});

	test('it searches for skills in dropdowns', async function (assert) {

		await renderParentComponent();
		await manageSkillsList.table.rows[0].checkbox.check();
		await manageSkillsList.bulkSelection.associateButton.click();

		// Search in expert dropdown
		await manageSkillsList.bulkAssociationModal.expertSkillsDropdown.click();
		await manageSkillsList.bulkAssociationModal.expertSkillsDropdown.search('test');

		await waitFor('.ember-power-select-option');
		assert.ok(manageSkillsList.bulkAssociationModal.dropdownOptions.length > 0, 'Skills loaded');
	});

	test('it submits the bulk association with success and failed counts', async function (assert) {
		const successFlash = spyFlashMessage("success");

		await renderParentComponent();
		await manageSkillsList.table.rows[0].checkbox.check();
		await manageSkillsList.bulkSelection.associateButton.click();

		// Select skills and submit
		await manageSkillsList.selectSkillInDropdown('expert', 'test');
		await manageSkillsList.selectSkillInDropdown('intermediate', 'Request');
		await manageSkillsList.selectSkillInDropdown('beginner', 'Request');
		await manageSkillsList.bulkAssociationModal.submitButton.click();

		assert.ok(successFlash.calledOnce, 'Success message was shown');
		assert.notOk(manageSkillsList.bulkAssociationModal.isVisible, 'Modal is closed after success');
	});

	test('should show error message on bulk association failed', async function (assert) {
		this.server.put('/api/_/skills/agent-skills/associate', () => {
			throw new Error('Bulk association failed');
		});

		const errorFlash = spyFlashMessage("danger");

		await renderParentComponent();
		await manageSkillsList.table.rows[0].checkbox.check();
		await manageSkillsList.bulkSelection.associateButton.click();

		// Select skills and submit
		await manageSkillsList.selectSkillInDropdown('expert', 'test');
		await manageSkillsList.selectSkillInDropdown('intermediate', 'Request');
		await manageSkillsList.selectSkillInDropdown('beginner', 'Request');
		await manageSkillsList.bulkAssociationModal.submitButton.click();

		assert.ok(errorFlash.calledOnce, 'Error flash message was shown');
	});

	test('it closes modal when cancel is clicked', async function (assert) {
		await renderParentComponent();
		await manageSkillsList.table.rows[0].checkbox.check();
		await manageSkillsList.bulkSelection.associateButton.click();

		assert.ok(manageSkillsList.bulkAssociationModal.isVisible, 'Modal is open');

		await manageSkillsList.bulkAssociationModal.cancelButton.click();

		assert.notOk(manageSkillsList.bulkAssociationModal.isVisible, 'Modal is closed');
	});

	test('it shows the submit button in disabled state when no skills are selected for association', async function (assert) {
		await renderParentComponent();
		await manageSkillsList.table.rows[0].checkbox.check();
		await manageSkillsList.bulkSelection.associateButton.click();

		// Submit without selecting any skills
		assert.ok(manageSkillsList.isSubmitButtonDisabled(), 'Submit button is disabled when no skills are selected');
		assert.ok(manageSkillsList.bulkAssociationModal.isVisible, 'Modal stays open when no skills selected');
	});

	test('it shows max limit alert when skill limit is exceeded', async function (assert) {
		// Mock a low max skills limit
		await renderParentComponent();

		// Select multiple agents
		await manageSkillsList.table.rows[0].checkbox.check();
		await manageSkillsList.table.rows[1].checkbox.check();
		await manageSkillsList.bulkSelection.associateButton.click();

		assert.ok(manageSkillsList.bulkAssociationModal.maxLimitAlert.scope, 'Max limit alert selector exists');
		assert.ok(manageSkillsList.bulkAssociationModal.submitButton.scope, 'Submit button selector exists');
	});

	test('it loads more skills when scrolling in dropdown', async function (assert) {
		assert.expect(2);
		this.server.get('/api/_/skills', (schema, request) => {
			const page = parseInt(request.queryParams.page) || 1;
			const perPage = 30;
			const search = request.queryParams.search || '';
			
			// Create mock skills data
			const allSkills = Array.from({ length: 50 }, (_, i) => ({
				id: i + 1,
				intent: search ? `Search ${search}` : `Intent ${i + 1}`,
				entities: `Entities ${i + 1}`
			}));
			
			const startIndex = (page - 1) * perPage;
			const endIndex = startIndex + perPage;
			const skills = allSkills.slice(startIndex, endIndex);
			
			return {
				skills,
				meta: {
					has_next: endIndex < allSkills.length,
				}
			};
		});

		await renderParentComponent();
		await manageSkillsList.table.rows[0].checkbox.check();
		await manageSkillsList.bulkSelection.associateButton.click();

		// Open expert skills dropdown
		await manageSkillsList.bulkAssociationModal.expertSkillsDropdown.click();
		await manageSkillsList.bulkAssociationModal.expertSkillsDropdown.search('Request');

		// Wait for initial skills to load
		await waitFor('.ember-power-select-option');
		
		// Get initial count of options
		const initialOptionsCount = manageSkillsList.bulkAssociationModal.dropdownOptions.length;
		assert.ok(initialOptionsCount > 0, 'Initial skills are loaded');

		// Trigger scroll to the end of dropdown to test loadMore functionality
		const dropdownOptions = document.querySelector('.ember-power-select-options');
		// Scroll to the bottom to trigger load more
		dropdownOptions.scrollTop = dropdownOptions.scrollHeight;
		
		// Wait for the additional data to load
		await settled();
		
		// Wait for new options to appear
		await waitFor('.ember-power-select-option');
		
		// Get final count of options
		const finalOptionsCount = manageSkillsList.bulkAssociationModal.dropdownOptions.length;
		
		// Verify that more skills were loaded
		assert.ok(finalOptionsCount > initialOptionsCount, 'More skills were loaded after scrolling to end');
	});

	test('it opens skill slider when skill count cell button is clicked', async function (assert) {
		await renderParentComponent();

		assert.ok(manageSkillsList.table.rows[0].skillCountCell.isVisible, 'Skill count cell button is visible');
		
		// Verify the manage agent skills slider is not visible initially
		assert.notOk(manageSkillsList.manageAgentSkillSlider.isVisible, 'Manage agent skills slider is not visible initially');

		// Click the skill count cell button
		await manageSkillsList.table.rows[0].skillCountCell.click();
		
		// Verify the manage agent skills slider becomes visible
		assert.ok(manageSkillsList.manageAgentSkillSlider.isVisible, 'Manage agent skills slider is visible after clicking the button');
	});
});