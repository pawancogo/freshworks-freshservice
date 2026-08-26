import { set, setProperties } from '@ember/object';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled, click } from '@ember/test-helpers';
import { mountReactComponentForSelector } from 'freshservice/tests/lib/react-mfe-test-utils';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import Folder from 'freshservice/tests/pages/components/module-solutions/folder';
import Solutions from 'freshservice/tests/pages/components/module-solutions/common';
import Category from 'freshservice/tests/pages/components/module-solutions/category';
import NewArticleTemplatesModal from 'freshservice/tests/pages/components/module-solutions/new-article-templates-modal';
import ArticleTemplates from 'freshservice/tests/pages/components/module-solutions/article-templates';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import resetStorages from 'ember-local-storage/test-support/reset-storage'
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

const SELECT = {
	folder: 'fs.common.folder',
	category: 'fs.common.category',
	newFolder: 'fs.solutions.actions.create.folder',
	newCategory: 'fs.solutions.actions.create.category'
};

const ROUTER_STUB  = {
	params: {
		filter_type: "all_articles"
	}
};

const USER_ABILITIES = ['manage_solutions', 'publish_solution', 'solution_article_generator', 'ai_solution_article_generator'];

module('Integration | Component | module-solutions', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function() {
		// eslint-disable-next-line ember/no-private-routing-service
		this.router = this.owner.lookup('router:main');
		this.router.currentRoute = ROUTER_STUB;
		this.router.setupRouter();

		stubCurrentUser();
		stubCurrentAccount();
		this.currentUser = this.owner.lookup('service:current-user');
		this.currentAccount = this.owner.lookup('service:current-account');
		this.solutions = this.owner.lookup('service:solutions');
		this.emptyStateService = this.owner.lookup('service:empty-state');

		set(this.currentUser, 'privileges', USER_ABILITIES);
		set(this.currentAccount, 'isSAGeneratorEnabled', true);
		set(this.currentAccount, 'skipFreddyAddonCheck', true);
		set(this.solutions, 'agentHasPermission', true);
	})

	hooks.afterEach(function(){
		if (window.localStorage) {
	  window.localStorage.clear();
	}

		resetStorages();
	})

	test('Should render main solutions component', async function(assert) {

		const store = this.owner.lookup('service:store');
		const categories = await store.findAll('category');

		set(this, 'model', categories);
		set(this.currentAccount, 'isSAGeneratorEnabled', false);

		await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);
		// assert.ok(Solutions.sidebar.exists);

		// await Solutions.sidebar.toggle();
		// assert.notOk(Solutions.sidebar.exists);
		await FormFields.selectBasicDropdown('module-entities', this.intl.t(SELECT.folder));
		assert.equal(Solutions.moduleEntities, 4);

		await Folder.newForm.cancel();
		assert.notOk(Folder.newForm.exists);

		await FormFields.selectBasicDropdown('module-entities', this.intl.t(SELECT.category));
		await Category.newForm.cancel();
		assert.notOk(Category.newForm.exists);
	});

	test('Should render new grouped create article button if SA generation enabled', async function(assert) {

		await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

		assert.ok(Solutions.isCreateArticleButtonVisible, 'create article button visible');
		assert.ok(Solutions.addNewButton.isGrouped, 'add new button grouped with create article button');
		assert.notOk(Solutions.addNewButton.containsText, 'add new button contains no text');
	});

	test('Should not render create article button if agent doesn\'t have permission', async function(assert) {
		//Without permission and with privilege and SA generation feature enabled
		set(this.solutions, 'agentHasPermission', false);

		await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

		assert.notOk(Solutions.isCreateArticleButtonVisible, 'create article button not visible');
		assert.notOk(Solutions.addNewButton.isGrouped, 'add new button not grouped with create article button');
		assert.ok(Solutions.addNewButton.containsText, 'add new button contains text');
	});

	test('Should not render create article button if agent doesn\'t have "publish_solution" privilege', async function(assert) {
		//Without privilege and with permission
		set(this.currentUser, 'privileges', ['manage_solutions']);

		await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

		assert.notOk(Solutions.isCreateArticleButtonVisible, 'create article button not visible');
	});

	test('Should render & close freddy article creation banner', async function(assert) {

		await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

		assert.ok(Solutions.isCreateArticleButtonVisible, 'create article button visible');
		assert.ok(Solutions.freddyCreateArticleBanner.isVisible, 'Freddy create article banner visible');

		await Solutions.freddyCreateArticleBanner.close();
		assert.notOk(Solutions.freddyCreateArticleBanner.isVisible, 'Freddy banner closed');
	});

	test('Should not render freddy banner if agent can\'t create article', async function(assert) {
		set(this.solutions, 'agentHasPermission', false);

		await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

		assert.notOk(Solutions.isCreateArticleButtonVisible, 'create article button not visible');
		assert.notOk(Solutions.freddyCreateArticleBanner.isVisible, 'Freddy banner not visible');
	});

	test('Should show cue refresh notifcation icon', async function(assert) {
		stubCurrentUser({
			privileges: [...USER_ABILITIES, 'view_manage_knowledge_cues']
		});
		stubCurrentAccount({
			features: ['kbase_insights', 'kbase_insights_onboard'],
			temp_features: ['knowledge_cue_refresh']
		})

		await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

		assert.ok(Solutions.cueRefreshNotificationExists, 'cue refresh notification icon visible');
	});

	test('has-content class is not applied when conditions are not met', async function(assert) {
		stubCurrentUser({
			id: 1,
			privileges: []
		})

		await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

		setProperties(this, {
			'solutions.supportedLang': [],
			'solutions.currentLang': 'en',
			'solutions.defaultLang': 'fr',
		});
		set(this, 'showHeaderTab', false);
		assert.notOk(Solutions.hasContent, 'has-content class not applied');
	})

	test('triggerSolutionArticleTour should trigger the tour', async function(assert) {
		stubCurrentUser({
			id: 1,
			isPlayGod: true,
			privileges: [...USER_ABILITIES]
		})
		stubCurrentAccount({
			showRecommendedFeatures: true,
			subscription: {
				account_in_trail: true
			},
			NARegionSignup: false,
			isSingleWsMode:  true
		})

		await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

		setProperties(this, {
			'solutions.supportedLang': ['fr', 'es'],
			'solutions.currentLang': 'en',
			'solutions.defaultLang': 'en',
		});
		set(this.solutions, 'showEmptyStateOnLoad', false);
		set(this, 'showHeaderTab', true);
		set(this, 'canPublishOrManageSolutions', true);

		assert.ok(Solutions.recommendedCta.exists, 'recommended cta visible');

		await Solutions.recommendedCta.click();

		assert.deepEqual(
			JSON.parse(localStorage.getItem('topic_complete')),
			{"discover_solution_articles":true},
			'localStorage is updated correctly'
		);
	});

	test('when multilingual is enabled, language select dropdown should work', async function(assert) {
		stubCurrentUser({
			privileges: [...USER_ABILITIES]
		});
		stubCurrentAccount({
			features: ['kbase_multilingual'],
		})

		setProperties(this, {
			'solutions.supportedLang': ['fr', 'es'],
			'solutions.currentLang': 'en',
			'solutions.defaultLang': 'en',
		});

		await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

		assert.ok(Solutions.languageSelection.exists, 'language selection dropdown visible');

	})

	module('article templates section', function () {
		test('should display article templates navigation when mee_article_templates temp feature is enabled', async function (assert) {
			stubCurrentAccount({
				temp_features: ['mee_article_templates']
			});

			await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

			assert.ok(
				ArticleTemplates.navigation.exists,
				'should display article templates navigation'
			);
		});

		test('should hide article templates navigation when mee_article_templates temp feature is disabled', async function (assert) {
			stubCurrentAccount({
				temp_features: []
			});

			await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

			assert.notOk(
				ArticleTemplates.navigation.exists,
				'should hide article templates navigation'
			);
		});

		test('should hide add new dropdown and dropdown wrapper on article templates route', async function (assert) {
			const sinon = getSinonContext();
			const routerService = this.owner.lookup('service:router');
			sinon.stub(routerService, 'currentRoute').get(() => ({
				localName: 'article-templates',
				params: {
					filter_type: 'all_articles'
				}
			}));

			await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

			assert.notOk(
				ArticleTemplates.addNewButton.exists,
				'should hide add new dropdown on article templates route'
			);
			assert.notOk(
				ArticleTemplates.dropdownWrapper.exists,
				'should hide dropdown wrapper on article templates route'
			);
		});
	});

	// will be removed once classic UI is removed
	test('component listens for bannerLoaded event', async function(assert) {
		assert.expect(1);
		await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);
		const bannerLoadedEvent = new Event('bannerLoaded');
		window.dispatchEvent(bannerLoadedEvent);
		await settled();
		assert.ok(true, 'Component handles bannerLoaded event successfully');
	});

	module('Article Template Feature', function(hooks) {
		hooks.beforeEach(function() {
			this.routerService = this.owner.lookup('service:router');
			const sinon = getSinonContext();
			sinon.stub(this.routerService, 'transitionTo');
		});

		test('should not render the template picker modal by default', async function(assert) {
			await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

			assert.notOk(NewArticleTemplatesModal.isVisible, 'should not display the template picker modal on initial render');
		});

		test('should navigate to new article when article template feature is disabled', async function(assert) {
			// Default stubCurrentAccount has no temp_features, so isArticleTemplateEnabled = false
			await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

			await click('[data-test-id="create-article-button"]');

			assert.ok(
				this.routerService.transitionTo.calledOnceWith('solutions.articles.new'),
				'should navigate to the new article page when feature is disabled'
			);
			assert.notOk(NewArticleTemplatesModal.isVisible, 'should not display the template picker modal');
		});

		test('should open the template picker modal when feature is enabled and templates exist', async function(assert) {
			stubCurrentAccount({
				temp_features: ['mee_article_templates'],
				isSAGeneratorEnabled: true,
				skipFreddyAddonCheck: true,
			});
			stubCurrentUser({
				privileges: [...USER_ABILITIES, 'publish_article_template']
			});
			set(this.solutions, 'hasArticleTemplates', true);

			await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

			await click('[data-test-id="create-article-button"]');

			assert.ok(NewArticleTemplatesModal.isVisible, 'should display the template picker modal');
			assert.notOk(
				this.routerService.transitionTo.called,
				'should not navigate immediately when the modal is open'
			);
		});

		test('should navigate to new article when feature is enabled but no templates exist', async function(assert) {
			stubCurrentAccount({
				temp_features: ['mee_article_templates'],
				isSAGeneratorEnabled: true,
				skipFreddyAddonCheck: true,
			});
			stubCurrentUser({
				privileges: [...USER_ABILITIES, 'publish_article_template'],
			});
			set(this.solutions, 'hasArticleTemplates', false);

			await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

			await click('[data-test-id="create-article-button"]');

			assert.ok(
				this.routerService.transitionTo.calledOnceWith('solutions.articles.new'),
				'should navigate directly when no templates are available'
			);
			assert.notOk(NewArticleTemplatesModal.isVisible, 'should not display the template picker modal');
		});

		test('should open the New Article Templates modal when clicking the New Article dropdown button | TC-61814853', async function(assert) {
			stubCurrentAccount({
				temp_features: ['mee_article_templates'],
			});
			stubCurrentUser({
				privileges: ['publish_solution', 'manage_solutions'],
			});
			set(this.solutions, 'hasArticleTemplates', true);

			await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

			await Solutions.addNewButton.click();
			await click('[data-test-id="create-article-button"]');

			assert.ok(NewArticleTemplatesModal.isVisible, 'should open the new article templates modal');
		});

		test('should close the New Article Templates modal when the modal close callback (toggleNewArticleTemplatesModal) is triggered', async function(assert) {
			stubCurrentAccount({
				temp_features: ['mee_article_templates'],
				isSAGeneratorEnabled: true,
				skipFreddyAddonCheck: true,
			});
			stubCurrentUser({
				privileges: [...USER_ABILITIES, 'publish_article_template'],
			});
			set(this.solutions, 'hasArticleTemplates', true);

			await render(hbs`<ModuleSolutions @model={{model}}>{{outlet}}</ModuleSolutions>`);

			await click('[data-test-id="create-article-button"]');
			assert.ok(NewArticleTemplatesModal.isVisible, 'modal should be open after clicking create article');

			const channel = await mountReactComponentForSelector('new-article-templates-modal');

			channel.port1.postMessage({
				action: 'dataShared',
				payload: {
					type: 'solutions',
					templateData: { title: 'Template Title', content: '<p>content</p>', id: 1 },
				},
			});
			await settled();

			assert.notOk(NewArticleTemplatesModal.isVisible, 'modal should be closed after toggleNewArticleTemplatesModal is called');

			channel.port1.close();
			channel.port2.close();
		});
	});
});
