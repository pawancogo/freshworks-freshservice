import { set, setProperties } from '@ember/object';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, waitUntil, click, fillIn } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import StorageObject from 'ember-local-storage/local/object';
import Article from 'freshservice/tests/pages/components/module-solutions/article';
import cloneConfirmationModal from 'freshservice/tests/pages/components/module-solutions/clone/confirmation-modal';
import cloneLocationModal from 'freshservice/tests/pages/components/module-solutions/clone/location-modal';

const PRIVILEGES = {
	scoped_privileges: { 0: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'], 1: [], 2: [], 3: [] },
	privileges: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'],
	userData: {
		privileged_workspaces: { publish_solution: [12] }
	},
}

module('Integration | Component | module-solutions/article-show', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		this.server.loadFixtures('categories');
		this.server.loadFixtures('folders');
		this.server.loadFixtures('articles');
		this.server.loadFixtures('approvals');

		set(this, 'store', this.owner.lookup('service:store'));
		set(this, 'moment', this.owner.lookup('service:moment'));
		set(this, 'solutions', this.owner.lookup('service:solutions'));
		this.server.create('workspace', 'asDraftWs');
		this.store.pushPayload({'workspaces': this.server.db.workspaces, 'folders': this.server.db.folders});

		this.moment.setLocale('en');
	});

	hooks.afterEach(async function() {
		this.store.unloadAll('workspace');
		window.localStorage?.removeItem('storage:solutions/preferences');
		resetStorages();
	});

	test('Should render article in show page', async function(assert) {
		stubCurrentUser(PRIVILEGES);
		const folder = await this.store.findRecord('folder', 1);
		const loadedArticle = await this.store.findRecord('article', 1);
		await this.store.findRecord('category', folder.categoryId);

		set(this, 'model', { article: loadedArticle, folder });

		await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} />`);

		assert.ok(Article.showPage.articleProperties);
		assert.ok(Article.showPage.articleAnalytics);
		assert.equal(Article.showPage.properties.category, loadedArticle.category.get('name'));
		assert.equal(Article.showPage.properties.folder, loadedArticle.folder.get('name'));
		assert.equal(Article.showPage.properties.author, loadedArticle.author.value);
		assert.equal(Article.showPage.properties.type.toLowerCase(), this.intl.t('fs.common.permanent'));
		assert.equal(Article.showPage.properties.status.toLowerCase(), this.intl.t('fs.common.published'));
		assert.equal(Article.showPage.properties.title, loadedArticle.title);
		assert.equal(Article.showPage.properties.tags, loadedArticle.tags.map(tag => tag.value).join(','));
		assert.equal(Article.showPage.properties.keywords, loadedArticle.keywords.map(keyword => keyword.value).join(','));
		assert.equal(Article.showPage.properties.reviewDate, this.moment.moment(loadedArticle.reviewDate).format('DD MMM, YYYY'));
	});

	test('Should render review-expired banner when showExpiredReviewBanner articleActionsSection && showArticleEdit and lifecycle feature apply and article is expired', async function (assert) {
		stubCurrentUser(PRIVILEGES);
		stubCurrentAccount({
			temp_features: ['mee_article_lifecycle']
		});

		const folder = await this.store.findRecord('folder', 1);
		const loadedArticle = await this.store.findRecord('article', 1);
		await this.store.findRecord('category', folder.categoryId);

		loadedArticle.set('expired', true);

		set(this, 'model', { article: loadedArticle, folder });

		await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} />`);

		assert.ok(
			Article.showPage.reviewExpiredRenewal.bannerExists,
			'should show review-expired banner'
		);
	});

	test('Should check highlightTinyMceCode when modernTextEditorEnabledPreviously is true', async function(assert) {
		stubCurrentUser(PRIVILEGES);
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false,
			modernTextEditorEnabledPreviously: true,
		});
		const folder = await this.store.findRecord('folder', 1);
		const loadedArticle = await this.store.findRecord('article', 1);
		set(
			loadedArticle,
			'description',
			'<pre class="language-javascript"><code>const x = 1;</code></pre>'
		);
		await this.store.findRecord('category', folder.categoryId);

		set(this, 'model', { article: loadedArticle, folder });

		await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} />`);

		let pre;
		await waitUntil(
			() => {
				const el = document.querySelector('[data-test-id="rich-text-content"] pre[class*="language-"]');
				return Boolean(el?.hasAttribute('highlighted'));
			},
			{ timeout: 2000 }
		);
		pre = document.querySelector('[data-test-id="rich-text-content"] pre[class*="language-"]');

		assert.ok(pre, 'TinyMCE-style code block is in rendered article HTML');
		assert.ok(pre.hasAttribute('highlighted'), 'highlightTinyMceCode ran from highlightCode');
		assert.ok(pre.classList.contains('line-numbers'));
		const codeEl = pre.querySelector('code');
		assert.ok(codeEl, 'code element present');
		assert.ok(codeEl.classList.contains('language-javascript'));
	});

	test('Should throw error when publishing article', async function(assert) {
		stubCurrentUser(PRIVILEGES);
		const dangerFlash = spyFlashMessage('danger');

		const folder = await this.store.findRecord('folder', 2);
		const loadedArticle = await this.store.findRecord('article', 4);
		await this.store.findRecord('category', folder.categoryId);

		set(this, 'model', { article: loadedArticle, folder });

		await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} />`);

		await Article.showPage.publishArticle();
		assert.ok(dangerFlash.calledOnce);
	});

	test('Should publish article when not author of article', async function(assert) {
		stubCurrentUser(PRIVILEGES);
		const successFlash = spyFlashMessage('success');

		const folder = await this.store.findRecord('folder', 2);
		const loadedArticle = await this.store.findRecord('article', 6);
		await this.store.findRecord('category', folder.categoryId);

		set(this, 'model', { article: loadedArticle, folder });

		await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} />`);

		await Article.showPage.publishArticle();
		assert.ok(successFlash.calledOnce);
	});

	test('Show send for approval when condition is met', async function(assert) {
		stubCurrentUser(PRIVILEGES);
		stubCurrentAccount({
			features: ['solution_approvals']
		});

		const successFlash = spyFlashMessage('success');
		const folder = await this.store.findRecord('folder', 2);
		const loadedArticle = await this.store.findRecord('article', 4);
		await this.store.findRecord('category', folder.categoryId);

		set(this, 'model', { article: loadedArticle, folder, author: loadedArticle.author });

		await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} />`);

		assert.ok(Article.showPage.sendForApprovalExists, 'send the article for approval');
		await Article.showPage.sendForApproval();
		assert.ok(successFlash.calledOnce);
	});

	test('Approval flow should work', async function(assert) {
		stubCurrentUser(PRIVILEGES);
		stubCurrentAccount({
			features: ['solution_approvals', 'publish_solution']
		});

		const successFlash = spyFlashMessage('success');
		const folder = await this.store.findRecord('folder', 13);
		const loadedArticle = await this.store.findRecord('article', 4);
		await this.store.findRecord('category', folder.categoryId);
		set(this, 'model', { article: loadedArticle, folder, author: loadedArticle.author });

		await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} />`);

		await this.model.article.approvals;

		await Article.showPage.clickArticleApprovalDropdown();
		assert.ok(Article.showPage.approveArticleExists, 'approve article button exists');
		await Article.showPage.sendForApproval();
		assert.ok(successFlash.calledOnce);
	});

	test('Edit flow should work', async function(assert) {
		stubCurrentUser(PRIVILEGES);
		stubCurrentAccount({
			features: ['solution_approvals', 'publish_solution']
		});

		const successFlash = spyFlashMessage('success');
		const folder = await this.store.findRecord('folder', 13);
		const loadedArticle = await this.store.findRecord('article', 4);
		await this.store.findRecord('category', folder.categoryId);
		set(this, 'model', { article: loadedArticle, folder, author: loadedArticle.author });

		await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} />`);

		await this.model.article.approvals;
		await Article.showPage.clickArticleApprovalDropdown();
		await Article.showPage.clickEditsRequired();
		await Article.showPage.cancelEdits();
		await Article.showPage.clickArticleApprovalDropdown();
		await Article.showPage.clickEditsRequired();
		await fillIn('[data-test-id="remark-field"]', 'Test remark');
		await Article.showPage.submitEdits();
		assert.ok(successFlash.calledOnce);
	});

	test('Approval and publish flow should work', async function(assert) {
		stubCurrentUser(PRIVILEGES);
		stubCurrentAccount({
			features: ['solution_approvals', 'publish_solution']
		});

		const successFlash = spyFlashMessage('success');
		const folder = await this.store.findRecord('folder', 13);
		const loadedArticle = await this.store.findRecord('article', 4);
		await this.store.findRecord('category', folder.categoryId);

		set(this, 'model', { article: loadedArticle, folder, author: loadedArticle.author });

		await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} />`);

		await Article.showPage.clickArticleApprovalDropdown();
		assert.ok(Article.showPage.approveAndPublishArticleExists, 'Approve and publish article button exists');
		await Article.showPage.approveAndPublishArticle();
		assert.ok(successFlash.calledOnce);
	});

	test('Change folder modal flow should work', async function(assert) {
		stubCurrentUser(PRIVILEGES);
		stubCurrentAccount({
			features: ['solution_approvals', 'publish_solution']
		})
		const folder = await this.store.findRecord('folder', 13);
		const loadedArticle = await this.store.findRecord('article', 42);
		await this.store.findRecord('category', folder.categoryId);

		set(this, 'model', { article: loadedArticle, folder });

		await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} />`);

		await Article.showPage.changeFolderModaltriggerClick();
		await Article.showPage.changeFolderModalCancel();
		await Article.showPage.changeFolderModaltriggerClick();
		await clickTrigger('[data-test-field-name="folderId"]');
		await fillIn('[data-test-field-name="folderId"] .ember-power-select-search-input', 'Another Folder');
		await click('[data-option-index="0"]');
		await Article.showPage.changeFolderModalSubmit();

		assert.notOk(Article.showPage.changeFolderModalExist, 'Change folder modal is closed');
	});

	test('test multi-lingual flow with parent article', async function(assert) {
		stubCurrentUser(PRIVILEGES);
		stubCurrentAccount({
			features: ['solution_approvals', 'publish_solution','kbase_multilingual'],
			isSolutionFolderHierarchyAllowed: true
		})

		setProperties(this, {
			'solutions.supportedLang': ['fr', 'es'],
			'solutions.currentLang': 'en',
			'solutions.defaultLang': 'en',
		});

		const folder = await this.store.findRecord('folder', 3);
		const loadedArticle = await this.store.findRecord('article', 40);
		const parentArticle = await this.store.findRecord('article', 37);
		await this.store.findRecord('category', folder.categoryId);

		set(this, 'model', { article: loadedArticle, folder, parentArticle });

		await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} @parentArticle={{this.model.parentArticle}}/>`);

		await click('[data-test-id="show-parent-btn"]');
		assert.dom('.show-parent').exists('Parent article is shown');
	});

	test('MSP_ENV: Should remove workspace details from article properties', async function(assert) {
        stubCurrentUser(PRIVILEGES);
        stubCurrentAccount({
            isSingleWsMode: false,
            isMultiWorkspaceMode: true,
            msp: true
        });
        const folder = await this.store.findRecord('folder', 1);
        const loadedArticle = await this.store.findRecord('article', 1);
        await this.store.findRecord('category', folder.categoryId);

        set(this, 'model', { article: loadedArticle, folder });

        await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} />`);

        assert.ok(Article.showPage.articleProperties, 'Article properties are visible');
        assert.notOk(Article.showPage.articleWorkspace, 'Category workspace is hidden');
    });

	module('Clone Article', function(hooks) {
		hooks.beforeEach(async function() {
			stubCurrentUser(PRIVILEGES);
			stubCurrentAccount({
				temp_features: ['mee_article_clone']
			});

			this.folder = await this.store.findRecord('folder', 1);
			this.loadedArticle = await this.store.findRecord('article', 1);
			set(this.loadedArticle, 'parentId', null);

			// Seed the category the folder points to
			this.store.push({
				data: {
					type: 'category',
					id: this.folder.categoryId,
					attributes: {
						displayName: 'General'
					}
				}
			});

			this.router = this.owner.lookup('service:router');
			this.sinon = getSinonContext();
		});

		// Helper to set article child count and render component
		async function setupAndRender(context, childArticlesCount) {
			set(context.loadedArticle, 'childArticlesCount', childArticlesCount);
			set(context, 'model', { article: context.loadedArticle, folder: context.folder });
			await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} />`);
		}

		// Helper to confirm clone with translations
		async function confirmCloneWithTranslations() {
			await cloneConfirmationModal.checkbox.input.click();
			await cloneConfirmationModal.confirmButton.click();
		}

		test('should show clone confirmation modal when article has child articles', async function(assert) {
			await setupAndRender(this, 5);

			assert.ok(Article.showPage.cloneArticleButtonExists, 'should display the clone article button');

			await Article.showPage.clickCloneArticle();

			assert.ok(Article.showPage.cloneConfirmationModalExists, 'should display the clone confirmation modal');
		});

		test('should redirect to new article page when article has no child articles', async function(assert) {
			const transitionToSpy = this.sinon.spy(this.router, 'transitionTo');

			await setupAndRender(this, 0);

			assert.ok(Article.showPage.cloneArticleButtonExists, 'should display the clone article button');

			await Article.showPage.clickCloneArticle();

			assert.ok(transitionToSpy.calledOnce, 'should call router.transitionTo');
			assert.ok(
				transitionToSpy.calledWith('solutions.articles.new', { queryParams: { cloneFrom: this.loadedArticle.id } }),
				'should transition to new article page with cloneFrom query param'
			);
		});

		test('should show clone location modal when user confirms clone with translations', async function(assert) {
			await setupAndRender(this, 5);

			await Article.showPage.clickCloneArticle();
			assert.ok(Article.showPage.cloneConfirmationModalExists, 'should display the clone confirmation modal');

			await confirmCloneWithTranslations();

			assert.ok(Article.showPage.cloneLocationModalExists, 'should display the clone location modal');
		});

		test('should redirect to new article page when user confirms clone without translations', async function(assert) {
			const transitionToSpy = this.sinon.spy(this.router, 'transitionTo');

			await setupAndRender(this, 5);

			await Article.showPage.clickCloneArticle();
			assert.ok(Article.showPage.cloneConfirmationModalExists, 'should display the clone confirmation modal');

			await cloneConfirmationModal.confirmButton.click();

			assert.ok(transitionToSpy.calledOnce, 'should call router.transitionTo');
			assert.ok(
				transitionToSpy.calledWith('solutions.articles.new', { queryParams: { cloneFrom: this.loadedArticle.id } }),
				'should transition to new article page with cloneFrom query param'
			);
		});

		test('should close clone location modal when toggled', async function(assert) {
			await setupAndRender(this, 5);

			await Article.showPage.clickCloneArticle();
			await confirmCloneWithTranslations();

			assert.ok(Article.showPage.cloneLocationModalExists, 'should display the clone location modal');

			await cloneLocationModal.cancelButton.click();

			assert.notOk(Article.showPage.cloneLocationModalExists, 'should close the clone location modal');
		});

		module('Translated Article', function(hooks) {
			hooks.beforeEach(function() {
				set(this.loadedArticle, 'parentId', 123);
			});

			test('should show clone confirmation modal', async function(assert) {
				await setupAndRender(this, 0);

				await Article.showPage.clickCloneArticle();
				assert.ok(Article.showPage.cloneConfirmationModalExists, 'should display the clone confirmation modal');
			});

			test('should show clone location modal when confirmed', async function(assert) {
				await setupAndRender(this, 0);

				await Article.showPage.clickCloneArticle();
				await cloneConfirmationModal.confirmButton.click();

				assert.ok(Article.showPage.cloneLocationModalExists, 'should display the clone location modal');
			});

			test('should skip confirmation modal and show clone location modal when dontShowAgain is enabled', async function(assert) {
				const currentUser = this.owner.lookup('service:currentUser');
				const preferencesKey = 'storage:solutions/preferences';

				const MockPreferences = StorageObject.extend();
				MockPreferences.reopenClass({
					initialState() {
						return {
							skipCloneConfirmation: { [currentUser.userId]: true }
						};
					}
				});

				this.owner.register(preferencesKey, MockPreferences);

				await setupAndRender(this, 0);

				await Article.showPage.clickCloneArticle();

				assert.notOk(Article.showPage.cloneConfirmationModalExists, 'should not display the clone confirmation modal');
				assert.ok(Article.showPage.cloneLocationModalExists, 'should display the clone location modal');
			});
		});
	});

	module('ITSM multiple portals / portal preview and copy URL', function () {
		const ITSM_MULTIPORTAL_ACCOUNT = {
			features: ['multiple_portals_itsm'],
			temp_features: ['esm_multiple_portals_itsm'],
		};

		test('disables view-on-portal preview and copy URL when ITSM multiple portals is on, article is not in a portal, and account is not MSP', async function (assert) {
			assert.expect(3);

			stubCurrentUser(PRIVILEGES);
			stubCurrentAccount({ ...ITSM_MULTIPORTAL_ACCOUNT, msp: false });

			const folder = await this.store.findRecord('folder', 1);
			const loadedArticle = await this.store.findRecord('article', 1);
			await this.store.findRecord('category', folder.categoryId);
			set(loadedArticle, 'accessibleInPortal', false);
			set(this, 'model', { article: loadedArticle, folder });

			await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} />`);

			assert
				.dom('[data-test-id="article-show-preview-disabled"]')
				.exists('Preview is not linked when the article is not available on the portal in ITSM multi-portal mode');
			assert
				.dom('[data-test-id="article-show-preview-link"]')
				.doesNotExist('No preview link when access is disabled');
			assert
				.dom('[data-test-id="article-show-copy-url"]')
				.hasClass('disabled', 'Copy article URL is disabled in line with preview rules');
		});

		test('enables view-on-portal preview and copy URL when msp is true (MSP treats ITSM multi-portal as off for this gate)', async function (assert) {
			assert.expect(3);

			stubCurrentUser(PRIVILEGES);
			stubCurrentAccount({ ...ITSM_MULTIPORTAL_ACCOUNT, msp: true });

			const folder = await this.store.findRecord('folder', 1);
			const loadedArticle = await this.store.findRecord('article', 1);
			await this.store.findRecord('category', folder.categoryId);
			set(loadedArticle, 'accessibleInPortal', false);
			set(this, 'model', { article: loadedArticle, folder });

			await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} />`);

			assert
				.dom('[data-test-id="article-show-preview-link"]')
				.hasAttribute('href', `/support/solutions/articles/${loadedArticle.id}`);
			assert
				.dom('[data-test-id="article-show-preview-disabled"]')
				.doesNotExist();
			assert
				.dom('[data-test-id="article-show-copy-url"]')
				.doesNotHaveClass('disabled', 'Copy URL is not the disabled state when not under ITSM-only gating');
		});

		test('enables view-on-portal preview and copy URL when msp_plugin feature is set (treated as MSP for portal gating)', async function (assert) {
			assert.expect(3);

			stubCurrentUser(PRIVILEGES);
			stubCurrentAccount({
				...ITSM_MULTIPORTAL_ACCOUNT,
				msp: false,
				features: ['multiple_portals_itsm', 'msp_plugin'],
			});

			const folder = await this.store.findRecord('folder', 1);
			const loadedArticle = await this.store.findRecord('article', 1);
			await this.store.findRecord('category', folder.categoryId);
			set(loadedArticle, 'accessibleInPortal', false);
			set(this, 'model', { article: loadedArticle, folder });

			await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} />`);

			assert
				.dom('[data-test-id="article-show-preview-link"]')
				.hasAttribute('href', `/support/solutions/articles/${loadedArticle.id}`);
			assert
				.dom('[data-test-id="article-show-preview-disabled"]')
				.doesNotExist();
			assert
				.dom('[data-test-id="article-show-copy-url"]')
				.doesNotHaveClass('disabled', 'Copy URL is not the disabled state when MSP plugin account');
		});
	});

	module('Trashed article view', function (hooks) {
		hooks.beforeEach(function () {
			this.sinon = getSinonContext();
		});

		test('[test-id: 61803526] Should render trash UI when article is deleted', async function (assert) {
			stubCurrentUser(PRIVILEGES);

			const folder = await this.store.findRecord('folder', 1);
			const loadedArticle = await this.store.findRecord('article', 1);
			await this.store.findRecord('category', folder.categoryId);
			set(loadedArticle, 'deleted', true);

			set(this, 'model', { article: loadedArticle, folder });

			await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} />`);

			assert.dom('.trashed-article').exists('Trashed article class is applied');
			assert.dom('[data-test-id="article-restore-button"]').exists('Restore button is rendered for trashed article');
		});

		test('[test-id: 61803529] Clicking restore button opens restore modal', async function (assert) {
			stubCurrentUser(PRIVILEGES);

			const folder = await this.store.findRecord('folder', 1);
			const loadedArticle = await this.store.findRecord('article', 1);
			await this.store.findRecord('category', folder.categoryId);
			set(loadedArticle, 'deleted', true);

			set(this, 'model', { article: loadedArticle, folder });

			await render(hbs`<ModuleSolutions::ArticleShow @model={{this.model.article}} @folder={{this.model.folder}} />`);

			await click('[data-test-id="article-restore-button"]');

			assert.dom('.solution-restore-confirm-modal').exists('Restore modal is opened');
		});

		test('[test-id: 61803526] transitionToTrashAfterDelete transitions to trash route', function (assert) {
			const ComponentClass = this.owner.factoryFor('component:module-solutions/article-show').class;
			const component = Object.create(ComponentClass.prototype);

			const routerStub = { transitionTo: this.sinon.stub() };
			component.router = routerStub;

			component.transitionToTrashAfterDelete();

			assert.ok(routerStub.transitionTo.calledOnce, 'transitionTo was called');
			assert.ok(routerStub.transitionTo.calledWith('solutions.index.trash'), 'transitions to solutions.index.trash');
		});

		test('hasDataRecovery returns true when feature flag is enabled', function (assert) {
			const ComponentClass = this.owner.factoryFor('component:module-solutions/article-show').class;
			const component = Object.create(ComponentClass.prototype);

			component.currentAccount = { hasTempFeature: this.sinon.stub().returns(true) };

			assert.ok(component.hasDataRecovery, 'hasDataRecovery is true when feature is enabled');
		});

		test('hasDataRecovery returns false when feature flag is disabled', function (assert) {
			const ComponentClass = this.owner.factoryFor('component:module-solutions/article-show').class;
			const component = Object.create(ComponentClass.prototype);

			component.currentAccount = { hasTempFeature: this.sinon.stub().returns(false) };

			assert.notOk(component.hasDataRecovery, 'hasDataRecovery is false when feature is disabled');
		});
	});
});
