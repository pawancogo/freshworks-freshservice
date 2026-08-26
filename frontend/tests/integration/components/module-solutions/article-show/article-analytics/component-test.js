import { set } from '@ember/object';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import Article from 'freshservice/tests/pages/components/module-solutions/article';

module('Integration | Component | module-solutions/article-show/article-analytics', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function() {
		this.server.loadFixtures('articles');
		set(this, 'store', this.owner.lookup('service:store'));
	});

	hooks.afterEach(function() {
		this.owner.destroy('service:current-user');
	});

	test('Should render the article analytics and article analytics does not exist', async function(assert) {
		stubCurrentUser();
		// do findRecord after stubbing current user, otherwise replaces stubbed user with actual current user
		set(this, 'model', await this.store.findRecord('article', 1));

		await render(hbs`<ModuleSolutions::ArticleShow::ArticleAnalytics @model={{model}} />`);

		await Article.showPage.openAccordion();
		assert.equal(Article.analytics.propertiesCount, 4);
		assert.notOk(Article.analytics.resetButtonExists);
	});

	test('Should reset article analytics', async function(assert) {
		stubCurrentUser({ scoped_privileges: { 0: ['delete_solution'], 1: [], 2: [], 3: [] } });

		// do findRecord after stubbing current user, otherwise replaces stubbed user with actual current user
		set(this, 'model', await this.store.findRecord('article', 1));

		const successFlash = spyFlashMessage('success');

		await render(hbs`<ModuleSolutions::ArticleShow::ArticleAnalytics @model={{model}} />`);

		await Article.showPage.openAccordion();
		assert.ok(Article.analytics.resetButtonExists);
		await Article.analytics.clickReset();
		assert.ok(Article.analytics.resetModalExists);
		await Article.analytics.confirmReset();
		assert.ok(successFlash.calledOnce);
	});

	test('Should show reset article analytics button with access control enabled', async function(assert) {
		stubCurrentAccount();
		stubCurrentUser({
			scoped_privileges: { 0: ['delete_solution'], 1: [], 2: [], 3: [] }
		});

		const article = await this.store.findRecord('article', 1);
		set(this, 'model', article);

		await render(hbs`<ModuleSolutions::ArticleShow::ArticleAnalytics @model={{model}} />`);

		assert.ok(Article.analytics.resetButtonExists);
	});
});
