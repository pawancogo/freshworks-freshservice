import { set } from '@ember/object';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';

import Article from 'freshservice/tests/pages/components/module-solutions/article';

const MOCK_DATA = {
	comments: 'Rejected content'
};

module('Integration | Component | module-solutions/article-show/article-approvers', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function(){
		this.server.loadFixtures('articles');
		this.server.loadFixtures('approvals');
		this.server.loadFixtures('users');

		set(this, 'store', this.owner.lookup('service:store'));
	});

	test('Should render the article approver component and check the list of approvers', async function(assert) {
		const article = await this.store.findRecord('article', 4);

		set(this, 'model', article);

		await render(hbs`<ModuleSolutions::ArticleShow::ArticleApprovers @model={{model}}/>`);

		assert.ok(Article.approvals.collapsibleExists);
		await Article.approvals.openCollapsible();
		assert.equal(Article.approvals.count, article.approvals.length);
	});


	test('Should render rejected button and check the modal ', async function(assert) {
		const article = await this.store.findRecord('article', 3);

		set(this, 'model', article);

		await render(hbs`<ModuleSolutions::ArticleShow::ArticleApprovers @model={{model}}/>`);

		await Article.approvals.openCollapsible();
		assert.ok(Article.approvals.rejectedVisible);
		await Article.approvals.viewComments();
		assert.ok(Article.approvals.commentsModalExists);
		assert.equal(Article.approvals.comments, MOCK_DATA.comments);
	});
});
