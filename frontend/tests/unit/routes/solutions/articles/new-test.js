import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

const PRIVILEGES = {
	privileges: ['publish_solution', 'manage_solutions']
};

module('Unit | Route | solutions/articles/new', function(hooks) {
	setupTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		this.server.loadFixtures('articles');
		this.server.loadFixtures('categories');
		this.server.loadFixtures('folders');

		stubCurrentUser(PRIVILEGES);
		stubCurrentAccount();

		this.store = this.owner.lookup('service:store');
		this.route = this.owner.lookup('route:solutions/articles/new');
		this.solutions = this.owner.lookup('service:solutions');
		this.sinon = getSinonContext();

		// Stub initRTS to avoid connection issues in tests
		this.sinon.stub(this.route, 'initRTS');
	});

	module('cloneArticle', function() {
		test('should return cloned article when original article exists in store', async function(assert) {
			const originalArticle = await this.store.findRecord('article', 1);
			const mockClonedArticle = { id: 'new', title: 'Cloned Article' };

			this.sinon.stub(this.solutions, 'cloneArticle').resolves(mockClonedArticle);

			const result = await this.route.cloneArticle(originalArticle.id);

			assert.ok(this.solutions.cloneArticle.calledOnce, 'should call solutions.cloneArticle');
			assert.equal(result, mockClonedArticle, 'should return the cloned article');
		});

	test('should transition to new article route when original article does not exist', async function(assert) {
		this.sinon.stub(this.route, 'replaceWith').returns(null);

		const result = await this.route.cloneArticle('non-existent-id');

		assert.equal(result, null, 'should return null when article not found');
		assert.ok(
			this.route.replaceWith.calledOnce,
			'should transition to new article route without cloneFrom'
		);
	});

	test('should transition to new article route when article is partially loaded without description', async function(assert) {
		const partialArticle = await this.store.findRecord('article', 1);
		partialArticle.set('description', undefined);

		this.sinon.stub(this.route, 'replaceWith').returns(null);

		const result = await this.route.cloneArticle(partialArticle.id);

		assert.equal(result, null, 'should return null for partially loaded article');
		assert.ok(
			this.route.replaceWith.calledOnce,
			'should transition to new article route without cloneFrom'
		);
	});

		test('should show error flash message when article retrieval fails', async function(assert) {
			const dangerFlashSpy = spyFlashMessage('danger');

			// Make peekRecord throw an error
			this.sinon.stub(this.store, 'peekRecord').throws(new Error('Store error'));
			this.sinon.stub(this.route, 'replaceWith');

			await this.route.cloneArticle('1');

			assert.ok(dangerFlashSpy.called, 'should show error flash message');
			assert.ok(
				this.route.replaceWith.calledOnce,
				'should transition to new article route without cloneFrom'
			);
		});
	});

	module('model hook with prefill', function() {
		test('should merge prefill data into article parameters when a prefill exists | TC-61814862 | TC-61814858 | TC-61814859', async function(assert) {
			const prefill = { title: 'Template Title', description: '<p>content</p>', templateId: 5 };
			this.solutions.setNewArticlePrefill(prefill);

			const createRecordSpy = this.sinon.spy(this.store, 'createRecord');

			await this.route.model({}, { to: { queryParams: {} } });

			assert.ok(createRecordSpy.calledOnce, 'should call store.createRecord once');
			const articleParams = createRecordSpy.firstCall.args[1];
			assert.equal(articleParams.title, 'Template Title', 'should include prefilled title in article params');
			assert.equal(articleParams.description, '<p>content</p>', 'should include prefilled description in article params');
			assert.equal(articleParams.templateId, 5, 'should include prefilled templateId in article params');
		});
	});

	module('model hook with cloneFrom param', function() {
		test('should return cloned article model when cloneFrom param is provided', async function(assert) {
			const currentAccount = this.owner.lookup('service:current-account');
			currentAccount.set('temp_features', ['mee_article_clone']);

			const articleId = '1';
			const mockClonedArticle = { id: 'new', title: 'Cloned Article' };
			this.sinon.stub(this.route, 'cloneArticle').resolves(mockClonedArticle);

			const params = { cloneFrom: articleId };
			const transition = {
				to: {
					queryParams: {}
				}
			};

			const result = await this.route.model(params, transition);

			assert.ok(this.route.cloneArticle.calledWith(articleId), 'should call cloneArticle with article id');
			assert.equal(result.article, mockClonedArticle, 'should return cloned article');
			assert.ok(result.isClone, 'should set isClone flag to true');
		});

		test('should create new article when cloneFrom returns null', async function(assert) {
			this.sinon.stub(this.route, 'cloneArticle').resolves(null);

			const params = { cloneFrom: 'non-existent' };
			const transition = {
				to: {
					queryParams: {}
				}
			};

			const result = await this.route.model(params, transition);

			assert.ok(result.article, 'should return an article');
			assert.notOk(result.isClone, 'should not have isClone flag');
		});
	});
});

