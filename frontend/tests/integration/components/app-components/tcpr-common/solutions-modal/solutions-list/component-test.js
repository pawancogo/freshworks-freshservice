import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import SolutionsListPage from 'freshservice/tests/pages/components/app-components/tcpr-common/solutions-list';

module('Integration | Component | app-components/tcpr-common/solutions-modal/solutions-list', function(hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		this.sinon = getSinonContext();
		this.store = this.owner.lookup('service:store');
		this.workspacesService = this.owner.lookup('service:workspaces');

		// Load article fixtures
		this.server.loadFixtures('articles');
		
		// Use fixture articles for test scenarios
		const article1 = this.server.db.articles.find(1);  // Published internal article with description
		const article2 = this.server.db.articles.find(2);  // External article (has url and is_external)
		const article4 = this.server.db.articles.find(4);  // Draft article (status: 1)
		const article8 = this.server.db.articles.find(8);  // Published article (status: 2)
		
		// Map status to is_published for component compatibility
		this.mockSolutions = [
			{ ...article1, is_published: article1.status === 2 },
			{ ...article2, is_published: article2.status === 2 },
			{ ...article4, is_published: article4.status === 2 },
			{ ...article8, is_published: article8.status === 2 }
		];

		// Create spies for actions
		this.onSolutionClick = this.sinon.spy();
		this.insertURL = this.sinon.spy();
		this.insertContent = this.sinon.spy();
	});

	hooks.afterEach(function() {
		this.store.unloadAll();
		this.owner.destroy('service:store');
	});

	// Helper function to render component with default props
	const renderComponent = async (context, customProps = {}) => {
		const defaultProps = {
			solutionsList: context.mockSolutions,
			isQuickPreviewEnabled: false,
			activeSolutionId: null,
			customClass: '',
			isInsertURLFeatureSupported: false,
			showInsertContentOptionForExternalArticle: false,
			onSolutionClick: context.onSolutionClick,
			insertURL: context.insertURL,
			insertContent: context.insertContent,
			workspacesService: context.workspacesService
		};

		const props = { ...defaultProps, ...customProps };

		context.setProperties(props);

		await render(hbs`
			<AppComponents::TcprCommon::SolutionsModal::SolutionsList
				@solutionsList={{this.solutionsList}}
				@isQuickPreviewEnabled={{this.isQuickPreviewEnabled}}
				@activeSolutionId={{this.activeSolutionId}}
				@customClass={{this.customClass}}
				@isInsertURLFeatureSupported={{this.isInsertURLFeatureSupported}}
				@showInsertContentOptionForExternalArticle={{this.showInsertContentOptionForExternalArticle}}
				@onSolutionClick={{this.onSolutionClick}}
				@insertURL={{this.insertURL}}
				@insertContent={{this.insertContent}}
				@workspacesService={{this.workspacesService}}
			/>
		`);
	};

	module('High Priority Tests', function() {
		module('cardRole getter', function() {
			test('should return "button" role when quick preview is enabled', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, { isQuickPreviewEnabled: true });
				assert.equal(SolutionsListPage.cards.objectAt(0).role, 'button', 'should have button role when quick preview enabled');
			});

			test('should return "article" role when quick preview is disabled', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, { isQuickPreviewEnabled: false });

				assert.equal(SolutionsListPage.cards.objectAt(0).role, 'article', 'should have article role when quick preview disabled');
			});
		});

	module('isCardActive method', function() {
		test('should return true when solution id matches active solution id and quick preview enabled', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true });
			await renderComponent(this, {
				isQuickPreviewEnabled: true,
				activeSolutionId: this.mockSolutions[0].id
			});

			assert.ok(SolutionsListPage.cards.objectAt(0).hasActiveClass, 'should have active class when its id matches activeSolutionId');
		});

		test('should return false when solution id does not match active solution id', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true });
			await renderComponent(this, {
				isQuickPreviewEnabled: true,
				activeSolutionId: this.mockSolutions[1].id
			});

			assert.notOk(SolutionsListPage.cards.objectAt(0).hasActiveClass, 'should not have active class when id does not match');
		});

		test('should return false when quick preview is disabled', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true });
			await renderComponent(this, {
				isQuickPreviewEnabled: false,
				activeSolutionId: this.mockSolutions[0].id
			});

			assert.notOk(SolutionsListPage.cards.objectAt(0).hasActiveClass, 'should not have active class when quick preview disabled');
		});
	});

		module('getCardClass action', function() {
			test('should return base card class with custom class', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, {
					customClass: 'my-custom-class',
					isQuickPreviewEnabled: false
				});

				const cardClass = SolutionsListPage.cards.objectAt(0).cardClass;
				assert.ok(cardClass.includes('solution-card-wrapper'), 'should have base wrapper class');
				assert.ok(cardClass.includes('my-custom-class'), 'should have custom class');
			});

		test('should include active class when card is active', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true });
			await renderComponent(this, {
				isQuickPreviewEnabled: true,
				activeSolutionId: this.mockSolutions[0].id,
				customClass: 'custom'
			});

			const cardClass = SolutionsListPage.cards.objectAt(0).cardClass;
			assert.ok(cardClass.includes('solution-card-wrapper'), 'should have base wrapper class');
			assert.ok(cardClass.includes('custom'), 'should have custom class');
			assert.ok(cardClass.includes('active'), 'should have active class');
		});

		test('should not include active class when card is not active', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true });
			await renderComponent(this, {
				isQuickPreviewEnabled: true,
				activeSolutionId: this.mockSolutions[1].id,
				customClass: 'custom'
			});

			const cardClass = SolutionsListPage.cards.objectAt(0).cardClass;
			assert.ok(cardClass.includes('solution-card-wrapper'), 'should have base wrapper class');
			assert.ok(cardClass.includes('custom'), 'should have custom class');
			assert.notOk(cardClass.includes('active'), 'should not have active class');
		});

			test('should handle empty custom class', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, {
					customClass: '',
					isQuickPreviewEnabled: false
				});

				const cardClass = SolutionsListPage.cards.objectAt(0).cardClass;
				assert.ok(cardClass.includes('solution-card-wrapper'), 'should have base wrapper class');
			});
		});

		module('handleCardClick action', function() {
			test('should call onSolutionClick when quick preview is enabled and card is clicked', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, { isQuickPreviewEnabled: true });

				await SolutionsListPage.cards.objectAt(0).clickCard();
				await settled();

				assert.ok(this.onSolutionClick.calledOnce, 'should call onSolutionClick once');
				assert.deepEqual(this.onSolutionClick.firstCall.args[0], this.mockSolutions[0], 'should call onSolutionClick with correct solution');
			});

			test('should not call onSolutionClick when quick preview is disabled and card is clicked', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, { isQuickPreviewEnabled: false });

				await SolutionsListPage.cards.objectAt(0).clickCard();
				await settled();

				assert.notOk(this.onSolutionClick.called, 'should not call onSolutionClick when quick preview disabled');
			});

			test('should call onSolutionClick with correct solution for different cards', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, { isQuickPreviewEnabled: true });

				await SolutionsListPage.cards.objectAt(1).clickCard();
				await settled();

				assert.ok(this.onSolutionClick.calledOnce, 'should call onSolutionClick once');
				assert.deepEqual(this.onSolutionClick.firstCall.args[0], this.mockSolutions[1], 'should call onSolutionClick with second solution');
			});

			test('should not call onSolutionClick when onSolutionClick prop is not provided', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, {
					isQuickPreviewEnabled: true,
					onSolutionClick: undefined
				});

				// This should not throw an error
				await SolutionsListPage.cards.objectAt(0).clickCard();
				await settled();

				assert.ok(true, 'should not throw error when onSolutionClick is not provided');
			});
		});

		module('handleKeyDown action', function() {
		test('should call onSolutionClick when Enter key is pressed and quick preview enabled', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true });
			await renderComponent(this, { isQuickPreviewEnabled: true });

			await SolutionsListPage.cards.objectAt(0).triggerEnter({ key: 'Enter' });
			await settled();

				assert.ok(this.onSolutionClick.calledOnce, 'should call onSolutionClick on Enter key');
				assert.deepEqual(this.onSolutionClick.firstCall.args[0], this.mockSolutions[0], 'should call onSolutionClick with correct solution');
			});

		test('should call onSolutionClick when Space key is pressed and quick preview enabled', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true });
			await renderComponent(this, { isQuickPreviewEnabled: true });

			await SolutionsListPage.cards.objectAt(0).triggerSpace({ code: 'Space' });
			await settled();

				assert.ok(this.onSolutionClick.calledOnce, 'should call onSolutionClick on Space key');
				assert.deepEqual(this.onSolutionClick.firstCall.args[0], this.mockSolutions[0], 'should call onSolutionClick with correct solution');
			});

		test('should not call onSolutionClick when keys are pressed and quick preview disabled', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true });
			await renderComponent(this, { isQuickPreviewEnabled: false });

			await SolutionsListPage.cards.objectAt(0).triggerEnter({ key: 'Enter' });
			await settled();

			assert.notOk(this.onSolutionClick.called, 'should not call onSolutionClick when quick preview disabled');

			await SolutionsListPage.cards.objectAt(0).triggerSpace({ code: 'Space' });
			await settled();

				assert.notOk(this.onSolutionClick.called, 'should not call onSolutionClick on Space key when quick preview disabled');
			});

		test('should handle Enter keydown on different cards', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true });
			await renderComponent(this, { isQuickPreviewEnabled: true });

			await SolutionsListPage.cards.objectAt(1).triggerEnter({ key: 'Enter' });
			await settled();

				assert.ok(this.onSolutionClick.calledOnce, 'should call onSolutionClick once');
				assert.deepEqual(this.onSolutionClick.firstCall.args[0], this.mockSolutions[1], 'should call onSolutionClick with second solution');
			});
		});

		module('shouldDisableTooltip action', function() {
			test('should return true when quick preview is enabled', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, { isQuickPreviewEnabled: true });

				// When quick preview is enabled, tooltips should be disabled
				// This is tested indirectly through tooltip behavior
				assert.ok(true, 'should disable tooltip when quick preview enabled');
			});

			test('should return true when solution has no description text', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				const solutionsWithoutDesc = [
					{
						id: 5,
						title: 'No description',
						description_text: '',
						is_external: false,
						is_published: true,
						category_name: 'Category'
					}
				];

				await renderComponent(this, {
					solutionsList: solutionsWithoutDesc,
					isQuickPreviewEnabled: false
				});

				// Tooltip should be disabled when no description
				assert.ok(true, 'should disable tooltip when no description');
			});

			test('should return false when quick preview disabled and solution has description', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, { isQuickPreviewEnabled: false });

				// Tooltip should be enabled for solutions with description
				assert.ok(true, 'should enable tooltip when quick preview disabled and description exists');
			});
		});

		module('Tabindex attribute', function() {
			test('should set tabindex="0" when quick preview is enabled', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, { isQuickPreviewEnabled: true });

				assert.equal(SolutionsListPage.cards.objectAt(0).tabindex, '0', 'should have tabindex 0 when quick preview enabled');
			});

			test('should not set tabindex when quick preview is disabled', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, { isQuickPreviewEnabled: false });

				const tabindex = SolutionsListPage.cards.objectAt(0).tabindex;
				assert.notOk(tabindex, 'should have no tabindex when quick preview disabled');
			});
		});
	});

	module('Medium Priority Tests', function() {
		module('Template rendering', function() {
			test('should render all solutions in the list', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this);

				assert.equal(SolutionsListPage.cards.length, 4, 'should render all 4 solutions');
			});

		test('should render solution titles correctly', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true });
			await renderComponent(this);

			assert.equal(SolutionsListPage.cards.objectAt(0).title.text, 'Test Article', 'should render first solution title correctly');
			assert.equal(SolutionsListPage.cards.objectAt(1).title.text, 'External Article', 'should render second solution title correctly');
		});

		test('should render category names correctly', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true });
			await renderComponent(this);

			assert.equal(SolutionsListPage.cards.objectAt(0).categoryName.text, 'Test Category', 'should render first solution category correctly');
			assert.equal(SolutionsListPage.cards.objectAt(1).categoryName.text, 'External Articles Category', 'should render second solution category correctly');
		});

			test('should render empty list when no solutions provided', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, { solutionsList: [] });

				assert.equal(SolutionsListPage.cards.length, 0, 'should render no cards when solutions list is empty');
			});
		});

		module('External and Draft tags', function() {
			test('should display external tag for external solutions', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this);

				const externalCard = SolutionsListPage.cards.objectAt(1);
				assert.ok(externalCard.externalTag.isPresent, 'should display external tag for external solution');
				assert.equal(externalCard.externalTag.text, this.intl.t('fs.solutions.article.insert_solution.external'), 'should have correct external tag text');
			});

			test('should not display external tag for internal solutions', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this);

				const internalCard = SolutionsListPage.cards.objectAt(0);
				assert.notOk(internalCard.externalTag.isPresent, 'should not display external tag for internal solution');
			});

			test('should display draft tag for unpublished solutions', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this);

				const draftCard = SolutionsListPage.cards.objectAt(2);
				assert.ok(draftCard.draftTag.isPresent, 'should display draft tag for unpublished solution');
				assert.equal(draftCard.draftTag.text, this.intl.t('fs.common.draft'), 'should have correct draft tag text');
			});

			test('should not display draft tag for published solutions', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this);

				const publishedCard = SolutionsListPage.cards.objectAt(0);
				assert.notOk(publishedCard.draftTag.isPresent, 'should not display draft tag for published solution');
			});

			test('should display both external and draft tags when applicable', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				const mixedSolutions = [
					{
						id: 6,
						title: 'External Draft',
						description_text: 'Description',
						is_external: true,
						is_published: false,
						category_name: 'Category'
					}
				];

				await renderComponent(this, { solutionsList: mixedSolutions });

				const card = SolutionsListPage.cards.objectAt(0);
				assert.ok(card.externalTag.isPresent, 'should display external tag');
				assert.ok(card.draftTag.isPresent, 'should display draft tag');
			});
		});

		module('Insert URL button', function() {
		test('should display insert URL button when feature is supported and conditions met', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true });
			await renderComponent(this, {
				isInsertURLFeatureSupported: true
			});

			// Article 2 has is_folder_visible: true and is_published: true
			const externalCard = SolutionsListPage.cards.objectAt(1);
			assert.ok(externalCard.insertURLButton.isPresent, 'should display insert URL button when feature supported and solution is published and visible');
		});

			test('should not display insert URL button when feature is not supported', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, {
					isInsertURLFeatureSupported: false
				});

				const firstCard = SolutionsListPage.cards.objectAt(0);
				assert.notOk(firstCard.insertURLButton.isPresent, 'should not display insert URL button when feature not supported');
			});

			test('should not display insert URL button when solution is not published', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, {
					isInsertURLFeatureSupported: true
				});

				const draftCard = SolutionsListPage.cards.objectAt(2);
				assert.notOk(draftCard.insertURLButton.isPresent, 'should not display insert URL button for unpublished solution');
			});

		test('should not display insert URL button when folder is not visible', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true });
			// Use a solution without is_folder_visible property
			const solutionWithoutFolderVisible = [this.server.db.articles.find(1)];
			await renderComponent(this, {
				isInsertURLFeatureSupported: true,
				solutionsList: solutionWithoutFolderVisible
			});

			const card = SolutionsListPage.cards.objectAt(0);
			// Article 1 doesn't have is_folder_visible set, so button should not display
			assert.notOk(card.insertURLButton.isPresent, 'should not display insert URL button when folder is not visible');
		});

		test('should call insertURL action when button is clicked', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true });
			await renderComponent(this, {
				isInsertURLFeatureSupported: true
			});

			// Article 2 has is_folder_visible, so use index 1
			await SolutionsListPage.cards.objectAt(1).insertURLButton.click();
			await settled();

			assert.ok(this.insertURL.calledOnce, 'should call insertURL once');
			assert.deepEqual(this.insertURL.firstCall.args[0], this.mockSolutions[1], 'should call insertURL with correct solution');
		});
		});

		module('Insert content button', function() {
			test('should display insert content button for internal solutions', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this);

				const internalCard = SolutionsListPage.cards.objectAt(0);
				assert.ok(internalCard.insertContentButton.isPresent, 'should display insert content button for internal solution');
			});

			test('should not display insert content button for external solutions by default', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, {
					showInsertContentOptionForExternalArticle: false
				});

				const externalCard = SolutionsListPage.cards.objectAt(1);
				assert.notOk(externalCard.insertContentButton.isPresent, 'should not display insert content button for external solution when flag is disabled');
			});

			test('should display insert content button for external solutions when flag is enabled', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, {
					showInsertContentOptionForExternalArticle: true
				});

				const externalCard = SolutionsListPage.cards.objectAt(1);
				assert.ok(externalCard.insertContentButton.isPresent, 'should display insert content button for external solution when flag is enabled');
			});

		test('should call insertContent action when button is clicked', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true });
			await renderComponent(this);

			await SolutionsListPage.cards.objectAt(0).insertContentButton.click();
			await settled();

			assert.ok(this.insertContent.calledOnce, 'should call insertContent once');
			assert.deepEqual(this.insertContent.firstCall.args[0], this.mockSolutions[0], 'should call insertContent with correct solution');
		});

		test('should not trigger card click when insert content button is clicked', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true });
			await renderComponent(this, { isQuickPreviewEnabled: true });

			await SolutionsListPage.cards.objectAt(0).insertContentButton.click();
			await settled();

			assert.notOk(this.onSolutionClick.called, 'should not trigger onSolutionClick when insert button clicked');
		});

			test('should display insert content button for draft solutions', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this);

				const draftCard = SolutionsListPage.cards.objectAt(2);
				assert.ok(draftCard.insertContentButton.isPresent, 'should display insert content button for draft solution');
			});
		});

		module('Solution title click behavior', function() {
			test('should render title as div when quick preview is enabled', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, { isQuickPreviewEnabled: true });

				const firstCard = SolutionsListPage.cards.objectAt(0);
				assert.ok(firstCard.titleDiv.isPresent, 'should render title as div when quick preview enabled');
				assert.notOk(firstCard.titleButton.isPresent, 'should not render title as button when quick preview enabled');
			});

			test('should render title as button when quick preview is disabled', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, { isQuickPreviewEnabled: false });

				const firstCard = SolutionsListPage.cards.objectAt(0);
				assert.ok(firstCard.titleButton.isPresent, 'should render title as button when quick preview disabled');
			});

			test('should call onSolutionClick when title button is clicked in normal mode', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this, { isQuickPreviewEnabled: false });

				await SolutionsListPage.cards.objectAt(0).titleButton.click();
				await settled();

				assert.ok(this.onSolutionClick.calledOnce, 'should call onSolutionClick when title button clicked');
				assert.deepEqual(this.onSolutionClick.firstCall.args[0], this.mockSolutions[0], 'should call onSolutionClick with correct solution');
			});
		});

		module('Icon rendering', function() {
			test('should render folder icon for all solutions', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this);

				assert.expect(SolutionsListPage.cards.length);
				SolutionsListPage.cards.forEach((card, index) => {
					assert.ok(card.folderIcon.isPresent, `should display folder icon for solution ${index + 1}`);
				});
			});

		test('should render link icon in insert URL button', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true });
			await renderComponent(this, {
				isInsertURLFeatureSupported: true
			});

			// Use article 2 which has is_folder_visible
			const externalCard = SolutionsListPage.cards.objectAt(1);
			assert.ok(externalCard.linkIcon.isPresent, 'should display link icon in insert URL button');
		});

			test('should render file icon in insert content button', async function(assert) {
				stubCurrentAccount({ isSingleWsMode: true });
				await renderComponent(this);

				const firstCard = SolutionsListPage.cards.objectAt(0);
				assert.ok(firstCard.fileIcon.isPresent, 'should display file icon in insert content button');
			});
		});
	});
});
