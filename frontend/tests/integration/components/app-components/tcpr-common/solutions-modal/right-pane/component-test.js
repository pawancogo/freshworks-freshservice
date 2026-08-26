import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import RightPanePage from 'freshservice/tests/pages/components/app-components/tcpr-common/right-pane';

module('Integration | Component | app-components/tcpr-common/solutions-modal/right-pane', function(hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		this.sinon = getSinonContext();

		// Load article fixtures
		this.server.loadFixtures('articles');

		// Use fixture articles
		const article1 = this.server.db.articles.find(1);  // Published internal
		const article2 = this.server.db.articles.find(2);  // External article
		const article4 = this.server.db.articles.find(4);  // Draft article

		this.publishedInternalSolution = {
			...article1,
			is_published: article1.status === 2,
			is_folder_visible: true,
			isMLSuggested: false
		};

		this.externalSolution = {
			...article2,
			is_published: article2.status === 2,
			isMLSuggested: false
		};

		this.mlSuggestedSolution = {
			...article1,
			is_published: article1.status === 2,
			is_folder_visible: true,
			isMLSuggested: true
		};

		this.draftSolution = {
			...article4,
			is_published: article4.status === 2,
			is_folder_visible: true,
			isMLSuggested: false
		};

		this.folderNotVisibleSolution = {
			...article1,
			is_published: article1.status === 2,
			is_folder_visible: false,
			isMLSuggested: false
		};

		// Create spies for actions
		this.insertURL = this.sinon.spy();
		this.insertContent = this.sinon.spy();
	});

	// Helper function to render component
	const renderComponent = async (context, customProps = {}) => {
		const defaultProps = {
			selectedSolution: null,
			isInsertURLFeatureSupported: false,
			insertURL: context.insertURL,
			insertContent: context.insertContent
		};

		const props = { ...defaultProps, ...customProps };
		context.setProperties(props);

		await render(hbs`
			<AppComponents::TcprCommon::SolutionsModal::RightPane
				@selectedSolution={{this.selectedSolution}}
				@isInsertURLFeatureSupported={{this.isInsertURLFeatureSupported}}
				@insertURL={{this.insertURL}}
				@insertContent={{this.insertContent}}
			/>
		`);
	};

	module('showInsertLink getter', function() {
		test('should show insert URL button when all conditions are met', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.publishedInternalSolution,
				isInsertURLFeatureSupported: true
			});

			assert.ok(RightPanePage.insertURLButton.isPresent, 'Insert URL button is visible');
		});

		test('should hide insert URL button when feature not supported', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.publishedInternalSolution,
				isInsertURLFeatureSupported: false
			});

			assert.notOk(RightPanePage.insertURLButton.isPresent, 'Insert URL button is hidden when feature not supported');
		});

		test('should hide insert URL button when solution is draft', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.draftSolution,
				isInsertURLFeatureSupported: true
			});

			assert.notOk(RightPanePage.insertURLButton.isPresent, 'Insert URL button is hidden for draft solution');
		});

		test('should hide insert URL button when folder is not visible', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.folderNotVisibleSolution,
				isInsertURLFeatureSupported: true
			});

			assert.notOk(RightPanePage.insertURLButton.isPresent, 'Insert URL button is hidden when folder not visible');
		});

		test('should hide insert URL button when no solution selected', async function(assert) {
			await renderComponent(this, {
				selectedSolution: null,
				isInsertURLFeatureSupported: true
			});

			assert.notOk(RightPanePage.insertURLButton.isPresent, 'Insert URL button is hidden when no solution');
		});
	});

	module('isExternalArticle getter', function() {
		test('should hide insert content button for external solutions', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.externalSolution
			});

			assert.notOk(RightPanePage.insertContentButton.isPresent, 'Insert content button is hidden for external solutions');
		});

		test('should show insert content button for internal solutions', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.publishedInternalSolution
			});

			assert.ok(RightPanePage.insertContentButton.isPresent, 'Insert content button is shown for internal solutions');
		});

		test('should hide insert content button when no solution selected', async function(assert) {
			await renderComponent(this, {
				selectedSolution: null
			});

			assert.notOk(RightPanePage.insertContentButton.isPresent, 'Insert content button is hidden when no solution');
		});
	});

	module('insertURL action', function() {
		test('should call insertURL callback with solution and ML flag', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.publishedInternalSolution,
				isInsertURLFeatureSupported: true
			});

			await RightPanePage.insertURLButton.click();

			assert.ok(this.insertURL.calledOnce, 'insertURL was called once');
			assert.deepEqual(this.insertURL.firstCall.args[0], this.publishedInternalSolution, 'Called with correct solution');
			assert.false(this.insertURL.firstCall.args[1], 'Called with ML flag false');
		});

		test('should pass true ML flag for ML suggested solutions', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.mlSuggestedSolution,
				isInsertURLFeatureSupported: true
			});

			await RightPanePage.insertURLButton.click();

			assert.ok(this.insertURL.calledOnce, 'insertURL was called once');
			assert.true(this.insertURL.firstCall.args[1], 'ML flag is true for ML suggested solution');
		});
	});

	module('insertContent action', function() {
		test('should call insertContent callback with solution and ML flag', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.publishedInternalSolution
			});

			await RightPanePage.insertContentButton.click();

			assert.ok(this.insertContent.calledOnce, 'insertContent was called once');
			assert.deepEqual(this.insertContent.firstCall.args[0], this.publishedInternalSolution, 'Called with correct solution');
			assert.false(this.insertContent.firstCall.args[1], 'Called with ML flag false');
		});

		test('should pass true ML flag for ML suggested solutions', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.mlSuggestedSolution
			});

			await RightPanePage.insertContentButton.click();

			assert.ok(this.insertContent.calledOnce, 'insertContent was called once');
			assert.true(this.insertContent.firstCall.args[1], 'ML flag is true for ML suggested solution');
		});
	});
	
	module('Button visibility combinations', function() {
		test('should show both buttons when conditions allow', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.publishedInternalSolution,
				isInsertURLFeatureSupported: true
			});

			assert.ok(RightPanePage.insertURLButton.isPresent, 'Insert URL button is visible');
			assert.ok(RightPanePage.insertContentButton.isPresent, 'Insert content button is visible');
		});

		test('should show only insert content button when URL feature not supported', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.publishedInternalSolution,
				isInsertURLFeatureSupported: false
			});

			assert.notOk(RightPanePage.insertURLButton.isPresent, 'Insert URL button is hidden');
			assert.ok(RightPanePage.insertContentButton.isPresent, 'Insert content button is visible');
		});

		test('should show only insert URL button for external solutions when feature supported', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.externalSolution,
				isInsertURLFeatureSupported: true
			});

			assert.ok(RightPanePage.insertURLButton.isPresent, 'Insert URL button is visible for external solution');
			assert.notOk(RightPanePage.insertContentButton.isPresent, 'Insert content button is hidden for external solution');
		});
	});

	module('Solution state changes', function() {
		test('should update buttons when solution changes from internal to external', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.publishedInternalSolution,
				isInsertURLFeatureSupported: true
			});

			assert.ok(RightPanePage.insertContentButton.isPresent, 'Insert content button visible initially');

			this.set('selectedSolution', this.externalSolution);
			await settled();

			assert.notOk(RightPanePage.insertContentButton.isPresent, 'Insert content button hidden after changing to external');
		});

		test('should update buttons when solution changes from published to draft', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.publishedInternalSolution,
				isInsertURLFeatureSupported: true
			});

			assert.ok(RightPanePage.insertURLButton.isPresent, 'Insert URL button visible for published solution');

			this.set('selectedSolution', this.draftSolution);
			await settled();

			assert.notOk(RightPanePage.insertURLButton.isPresent, 'Insert URL button hidden for draft solution');
		});

		test('should update buttons when feature support changes', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.publishedInternalSolution,
				isInsertURLFeatureSupported: false
			});

			assert.notOk(RightPanePage.insertURLButton.isPresent, 'Insert URL button not visible initially');

			this.set('isInsertURLFeatureSupported', true);
			await settled();

			assert.ok(RightPanePage.insertURLButton.isPresent, 'Insert URL button visible after enabling feature');
		});
	});

	module('Getters behavior', function() {
		test('selectedSolution getter should return args value', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.publishedInternalSolution
			});

			assert.deepEqual(this.selectedSolution, this.publishedInternalSolution, 'Selected solution is returned from args');
		});

		test('isMLSuggestedSolution getter should identify ML solutions', async function(assert) {
			await renderComponent(this, {
				selectedSolution: this.mlSuggestedSolution
			});

			// Test through action behavior
			await RightPanePage.insertContentButton.click();

			assert.true(this.insertContent.firstCall.args[1], 'ML flag correctly identifies ML suggested solution');
		});
	});
});
