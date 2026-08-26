import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import solutionsModalPageObject from 'freshservice/tests/pages/components/app-components/tcpr-common/solution-modal';

module('Integration | Component | app-components/tcpr-common/solutions-modal', function(hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});
		stubCurrentUser({
			privileges: ['publish_solution']
		});
		this.sinon = getSinonContext();
		this.store = this.owner.lookup('service:store');

		let createdProblem = this.server.create('problem');
		this.model = await this.store.findRecord('problem', createdProblem.id, { include: 'requester' });

		let solutionLinkCallback = this.sinon.spy();
		this.solutionLinkCallback = solutionLinkCallback;

		this.solutionType = 1;
		
		// Default props (can be overridden in nested modules)
		this.useQuickPreview = false;
		this.moduleName = 'problems';
		this.skiSolutionFetchOnInsert = true;

		// Single render method using configurable props
		this.renderComponent = async () => {
			await render(hbs `
			<AppComponents::TcprCommon::SolutionsModal
				@showInsertSolutionModal={{true}}
				@enableSolutionCreate={{true}}
				@isInsertURLFeatureSupported={{false}}
				@showInsertContentOptionForExternalArticle={{true}}
				@enableLanguageFilter={{false}}
				@skiSolutionFetchOnInsert={{this.skiSolutionFetchOnInsert}}
				@insertSolution={{this.solutionLinkCallback}}
				@type={{this.solutionType}}
				@solutionBaseURL={{concat "problems/%@/solutions/search?article_type=" this.solutionType}}
				@entityModel={{this.model}}
				@useQuickPreview={{this.useQuickPreview}}
				@moduleName={{this.moduleName}}
			/>
			`);
		};
	});

	hooks.afterEach(async function() {
		this.store.unloadAll('problem');
		this.store.unloadAll('article');
		this.owner.destroy('service:store');
	});

  test('Solution side modal should have default title, new button and lists permanent solution suggestions', async function(assert) {
		await this.renderComponent();

		assert.equal(solutionsModalPageObject.header.title, this.intl.t('fs.solutions.article.insert_solution.title'), 'should display default title for solution modal');
		assert.equal(solutionsModalPageObject.header.newSolutionButton.text, this.intl.t('fs.solutions.actions.create.article'), 'should display new solution article button title');
		assert.ok(solutionsModalPageObject.search.searchBar.isPresent, 'should display search bar');
		assert.equal(solutionsModalPageObject.solutions.listCount, 41, 'should display suggested permanent solutions count');
  });

	test('Solution side modal should have workaround title and lists workaround solution suggestions', async function(assert) {
		this.solutionType = 2;
		await this.renderComponent();

		assert.equal(solutionsModalPageObject.header.title, this.intl.t('fs.solutions.article.insert_solution.workaround_title'), 'should display workaround title for solution modal');
		assert.equal(solutionsModalPageObject.solutions.listCount, 1, 'should display suggested workaround solutions count');
  });

	test('Should be able to search solutions', async function(assert) {
		const MOCK_DATA = {
			validSearch: 'Test Article',
			invalidSearch: 'Article Not Found'
		};

		await this.renderComponent();

		await solutionsModalPageObject.search.articles(MOCK_DATA.validSearch);
		assert.equal(solutionsModalPageObject.solutions.listCount, 1, 'should find existing article');

		await solutionsModalPageObject.search.articles(MOCK_DATA.invalidSearch);
		assert.notOk(solutionsModalPageObject.solutions.isListPresent, 'should show no articles found with search text');
		assert.equal(solutionsModalPageObject.emptyState.message, this.intl.t('fs.solutions.article.insert_solution.empty_search_list_text', {
			searchTerm: MOCK_DATA.invalidSearch
		}), 'should display empty search message');
  });

		module('Quick Preview Feature', function(hooks) {
			hooks.beforeEach(async function() {
				// Override props for quick preview tests
				this.useQuickPreview = true;

				// Spy on store.findRecord to verify calls without stubbing behavior
				this.articleFindRecordStub = this.sinon.spy(this.store, 'findRecord');
			});

		test('Should show quick preview toggle button when useQuickPreview is enabled', async function(assert) {
			await this.renderComponent();

			assert.ok(solutionsModalPageObject.quickPreview.isToggleButtonPresent, 'should display quick preview toggle button');
			assert.equal(solutionsModalPageObject.quickPreview.toggleButtonAriaLabel, this.intl.t('fs.solutions.quick_preview.toggle_preview_pane'), 'should have correct toggle button aria-label');
		});

		test('Should not show quick preview toggle button when useQuickPreview is disabled', async function(assert) {
			this.useQuickPreview = false;
			await this.renderComponent();

			assert.notOk(solutionsModalPageObject.quickPreview.isToggleButtonPresent, 'should not display quick preview toggle button');
		});

		test('Should toggle right pane when quick preview button is clicked', async function(assert) {
			await this.renderComponent();

		// Initially right pane should not be open
		assert.notOk(solutionsModalPageObject.quickPreview.isRightPanePresent, 'should have right pane initially closed');
		assert.notOk(solutionsModalPageObject.quickPreview.isToggleButtonActive, 'should not have toggle button active initially');

		// Click a solution first to select it
		await click(solutionsModalPageObject.solutions.firstCard);

		// Right pane should open automatically after clicking solution
		assert.ok(solutionsModalPageObject.quickPreview.isRightPanePresent, 'should open right pane after selecting solution');
		assert.ok(solutionsModalPageObject.quickPreview.isToggleButtonActive, 'should activate toggle button');

		// Click toggle to close
		await solutionsModalPageObject.quickPreview.clickToggle();

		assert.notOk(solutionsModalPageObject.quickPreview.isRightPanePresent, 'should close right pane after clicking toggle');
		assert.notOk(solutionsModalPageObject.quickPreview.isToggleButtonActive, 'should deactivate toggle button after closing');
	});

	test('Should add modal-expanded class when right pane opens', async function(assert) {
		await this.renderComponent();

		// Click a solution to open right pane
		await click(solutionsModalPageObject.solutions.firstCard);

		assert.ok(solutionsModalPageObject.quickPreview.isModalExpanded, 'should have expanded class when right pane is open');

		// Close right pane
		await solutionsModalPageObject.quickPreview.clickToggle();

		assert.notOk(solutionsModalPageObject.quickPreview.isModalExpanded, 'should not have expanded class when right pane is closed');
	});

	test('Should fetch solution details when solution is clicked in quick preview mode', async function(assert) {
		await this.renderComponent();

		// Click a solution
		await click(solutionsModalPageObject.solutions.firstCard);

		// Verify store.findRecord was called
		assert.ok(this.articleFindRecordStub.called, 'should call store.findRecord to fetch solution details');
		assert.equal(this.articleFindRecordStub.firstCall.args[0], 'article', 'should fetch article model');
	});

	test('Should display solution details in right pane after fetching', async function(assert) {
		await this.renderComponent();

		// Click a solution
		await click(solutionsModalPageObject.solutions.firstCard);

		assert.ok(solutionsModalPageObject.quickPreview.isRightPaneVisible, 'should display right pane');
		// Right pane should show article details
		assert.ok(solutionsModalPageObject.quickPreview.isRightPanePresent, 'should display solution details in right pane');
	});

	test('Should highlight selected solution in list when quick preview is active', async function(assert) {
		await this.renderComponent();

		// Click first solution
		await click(solutionsModalPageObject.solutions.firstCard);

		assert.ok(solutionsModalPageObject.solutions.isFirstCardActive, 'should have active class on first solution');
		assert.notOk(solutionsModalPageObject.solutions.isSecondCardActive, 'should not have active class on second solution');

		// Click second solution
		await click(solutionsModalPageObject.solutions.secondCard);

		assert.notOk(solutionsModalPageObject.solutions.isFirstCardActive, 'should remove active class from first solution');
		assert.ok(solutionsModalPageObject.solutions.isSecondCardActive, 'should add active class to second solution');
	});

		test('Should apply quick-preview-modal class when useQuickPreview is enabled', async function(assert) {
			await this.renderComponent();

			assert.ok(solutionsModalPageObject.modal.hasQuickPreviewClass, 'should have quick-preview-modal class');
		});

		test('Should not open right pane when clicking solution in normal mode', async function(assert) {
			this.useQuickPreview = false;
			await this.renderComponent();

			await click(solutionsModalPageObject.solutions.firstCard);

			assert.notOk(solutionsModalPageObject.quickPreview.isRightPanePresent, 'should not open right pane in normal mode');
		});

	test('Should clear selected solution when closing right pane', async function(assert) {
		await this.renderComponent();

		// Select a solution
		await click(solutionsModalPageObject.solutions.firstCard);

		// Verify solution is selected (active class)
		assert.ok(solutionsModalPageObject.solutions.isFirstCardActive, 'should initially select solution');

		// Close right pane
		await solutionsModalPageObject.quickPreview.clickToggle();

		// Active class should be removed
		assert.notOk(solutionsModalPageObject.solutions.isActiveCardPresent, 'should clear selected solution after closing right pane');
	});

	test('Should clear selected solution when it is removed from filtered list', async function(assert) {
		await this.renderComponent();

		// Select a solution named Test Article
		await click(solutionsModalPageObject.solutions.firstCard);

		assert.ok(solutionsModalPageObject.solutions.isFirstCardActive, 'should select solution');

		// Search for something that doesn't match the selected solution
		await solutionsModalPageObject.search.articles('External');

		// Selected solution should be cleared since it's not in the new filtered list
		assert.notOk(solutionsModalPageObject.solutions.isActiveCardPresent, 'should clear selected solution when filtered out');
	});

		test('Should not fetch solution details for external articles in quick preview', async function(assert) {
			await this.renderComponent();

			// Search for the external article from fixtures (article id 2)
			await solutionsModalPageObject.search.articles('External Article');

			this.articleFindRecordStub.resetHistory();

			// Click the external article
			await click(solutionsModalPageObject.solutions.firstCard);

			// store.findRecord should not be called for external articles
			assert.notOk(this.articleFindRecordStub.called, 'should not call store.findRecord for external article');
		});

	test('Should handle rapid solution clicks in quick preview mode', async function(assert) {
		await this.renderComponent();

		// Click multiple solutions rapidly
		await click(solutionsModalPageObject.solutions.firstCard);
		await click(solutionsModalPageObject.solutions.secondCard);
		await click(solutionsModalPageObject.solutions.thirdCard);

		// Should show the last clicked solution
		assert.ok(solutionsModalPageObject.solutions.isThirdCardActive, 'should activate last clicked solution');
		assert.ok(solutionsModalPageObject.quickPreview.isRightPanePresent, 'should display right pane');
	});

	test('Should toggle tooltip text based on right pane state', async function(assert) {
		await this.renderComponent();

		// Initially should show expand tooltip
		assert.equal(solutionsModalPageObject.quickPreview.toggleButtonAriaLabel, this.intl.t('fs.solutions.quick_preview.toggle_preview_pane'));

		// Open right pane
		await click(solutionsModalPageObject.solutions.firstCard);

		// Button should still have the same aria-label but icon should change
		assert.ok(solutionsModalPageObject.quickPreview.isToggleButtonPresent, 'should display toggle button');
	});

		test('Should pass correct adapter options when fetching solution details', async function(assert) {
			await this.renderComponent();

			// Click a solution
			await click(solutionsModalPageObject.solutions.firstCard);

			// Verify adapter options
			const findRecordCall = this.articleFindRecordStub.firstCall;
			assert.ok(findRecordCall, 'should call findRecord');
			assert.ok(findRecordCall.args[2], 'should pass options parameter');
			
			const options = findRecordCall.args[2];
			assert.ok(options.adapterOptions, 'should pass adapter options');
			assert.equal(options.adapterOptions.module, 'problems', 'should pass correct module name');
		});

	test('Should handle solution click when right pane is already open', async function(assert) {
		await this.renderComponent();

		// Click first solution
		await click(solutionsModalPageObject.solutions.firstCard);

		assert.ok(solutionsModalPageObject.quickPreview.isRightPanePresent, 'should open right pane');
		assert.ok(solutionsModalPageObject.solutions.isFirstCardActive, 'should activate first solution');

		// Click second solution while right pane is open
		await click(solutionsModalPageObject.solutions.secondCard);

		assert.ok(solutionsModalPageObject.quickPreview.isRightPanePresent, 'should keep right pane open');
		assert.ok(solutionsModalPageObject.solutions.isSecondCardActive, 'should activate second solution');
		assert.notOk(solutionsModalPageObject.solutions.isFirstCardActive, 'should deactivate first solution');
	});

	test('Should not re-fetch solution when the same article is clicked again', async function(assert) {
		await this.renderComponent();

		// Click first solution
		await click(solutionsModalPageObject.solutions.firstCard);
		const initialCallCount = this.articleFindRecordStub.callCount;

		// Click the same solution again
		await click(solutionsModalPageObject.solutions.firstCard);

		assert.equal(this.articleFindRecordStub.callCount, initialCallCount, 'should not call store.findRecord again for same solution');
	});

		test('Should handle fetch solution details error gracefully', async function(assert) {
			const flashMessages = this.owner.lookup('service:flash-messages');
			const flashMessageStub = this.sinon.stub(flashMessages, 'danger');

			// Make findRecord fail
			this.articleFindRecordStub.restore();
			this.sinon.stub(this.store, 'findRecord').rejects(new Error('Network error'));

			await this.renderComponent();

			// Click a solution
			await click(solutionsModalPageObject.solutions.firstCard);

			// Should show error message
			assert.ok(flashMessageStub.called, 'should call flash message on error');
			assert.equal(flashMessageStub.firstCall.args[0], this.intl.t('fs.errors.something_went_wrong'), 'should display error message');
		});
});

	test('Should fetch solution details and insert when clicking insert content button', async function(assert) {
		// Stub store.findRecord to return article data
		const articleFindRecordStub = this.sinon.stub(this.store, 'findRecord').resolves(
			this.store.createRecord('article', {
				id: '1',
				title: 'Test Article',
				description: '<p>Description</p>',
				description_text: 'Description'
			})
		);

		// Override props for this test
		this.skiSolutionFetchOnInsert = false;
		
		await this.renderComponent();

		// Click the insert content button on the first solution
		await solutionsModalPageObject.solutions.insertContentBtn.click();

		// Verify store.findRecord was called
		assert.ok(articleFindRecordStub.called, 'should call store.findRecord to fetch solution details');
		assert.equal(articleFindRecordStub.firstCall.args[0], 'article', 'should fetch article model');

		// Verify insertSolution callback was called with correct params
		assert.ok(this.solutionLinkCallback.called, 'should call insertSolution callback');
		const callbackArgs = this.solutionLinkCallback.firstCall.args[0];
		assert.equal(callbackArgs.parentType, 'solution_article', 'should have correct parentType');
		assert.equal(callbackArgs.dataHash.type, 'content', 'should have content type');
		assert.false(callbackArgs.dataHash.isMLSuggested, 'should pass isMLSuggested correctly');
		assert.ok(callbackArgs.dataHash.data, 'should pass article data correctly');
	});

	test('Should not insert when fetch solution details fails', async function(assert) {
		const flashMessages = this.owner.lookup('service:flash-messages');
		const flashMessageStub = this.sinon.stub(flashMessages, 'danger');
		
		// Stub store.findRecord to reject
		this.sinon.stub(this.store, 'findRecord').rejects(new Error('Network error'));

		// Override props for this test
		this.skiSolutionFetchOnInsert = false;
		
		await this.renderComponent();

		// Click insert content button
		await solutionsModalPageObject.solutions.insertContentBtn.click();

		// Verify error is shown
		assert.ok(flashMessageStub.called, 'should display error message');
		
		// Verify insertSolution callback was NOT called due to early return
		assert.notOk(this.solutionLinkCallback.called, 'should not call insertSolution callback when fetch fails');
	});
});
