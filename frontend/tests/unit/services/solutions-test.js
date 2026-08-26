import EmberObject from '@ember/object';
import Service from '@ember/service';
import { resolve } from 'rsvp';
import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';

class MockFetchService extends Service {
	response = null;
	request() {
		return this.response;
	}
}

module('Unit | Service | solutions', function(hooks) {
	setupTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		this.server.loadFixtures('articles');
		this.store = this.owner.lookup('service:store');
		this.solutions = this.owner.lookup('service:solutions');
		this.sinon = getSinonContext();
	});

	hooks.afterEach(function() {
		this.owner.destroy('service:current-account');
	});

	module('cloneArticle', function() {
		test('should create a clone of the article with modified title', async function(assert) {
			const originalArticle = await this.store.findRecord('article', 1);

			// Mock the copy method on the article
			const mockClonedArticle = EmberObject.create({
				title: `${this.intl.t('fs.common.copy_of')} ${originalArticle.title}`,
				status: 1
			});

			this.sinon.stub(originalArticle, 'copy').resolves(mockClonedArticle);

			const clonedArticle = await this.solutions.cloneArticle(originalArticle);

			assert.ok(originalArticle.copy.calledOnce, 'should call copy method on the article');
			assert.ok(
				originalArticle.copy.calledWith(true, {
					overwrite: {
						title: `${this.intl.t('fs.common.copy_of')} ${originalArticle.title}`,
						status: 1
					}
				}),
				'should call copy with correct parameters'
			);
			assert.equal(clonedArticle.status, 1, 'should set status to draft (1)');
		});

		test('should prefix title with "Copy of"', async function(assert) {
			const originalArticle = await this.store.findRecord('article', 1);
			const originalTitle = originalArticle.title;

			const mockClonedArticle = EmberObject.create({
				title: `${this.intl.t('fs.common.copy_of')} ${originalTitle}`,
				status: 1
			});

			this.sinon.stub(originalArticle, 'copy').resolves(mockClonedArticle);

			const clonedArticle = await this.solutions.cloneArticle(originalArticle);

			assert.ok(
				clonedArticle.title.includes(this.intl.t('fs.common.copy_of')),
				'should prefix title with "Copy of"'
			);
			assert.ok(
				clonedArticle.title.includes(originalTitle),
				'should include original title'
			);
		});

		test('should copy attachments when cloning an article', async function(assert) {
			const originalArticle = await this.store.findRecord('article', 1);
			const mockAttachments = [{ id: 1, name: 'file1.pdf' }, { id: 2, name: 'file2.pdf' }];

			// Set mock attachments on original article
			this.sinon.stub(originalArticle, 'get').callsFake((key) => {
				if (key === 'attachments') {
					return mockAttachments;
				}
				return originalArticle[key];
			});

			const mockClonedArticle = EmberObject.create({
				title: `${this.intl.t('fs.common.copy_of')} ${originalArticle.title}`,
				status: 1,
				attachments: null
			});

			// Spy on set to verify attachments are copied
			const setSpy = this.sinon.spy(mockClonedArticle, 'set');

			this.sinon.stub(originalArticle, 'copy').resolves(mockClonedArticle);

			await this.solutions.cloneArticle(originalArticle);

			assert.ok(
				setSpy.calledWith('attachments', mockAttachments),
				'should set attachments on cloned article'
			);
		});
	});

	module('setNewArticlePrefill', function() {
		test('should store the title, description, and templateId as the new article prefill', function(assert) {
			const prefill = { title: 'Template Title', description: '<p>content</p>', templateId: 5 };

			this.solutions.setNewArticlePrefill(prefill);

			assert.deepEqual(
				this.solutions.newArticlePrefill,
				{ title: 'Template Title', description: '<p>content</p>', templateId: 5 },
				'should store the full prefill object'
			);
		});
	});

	module('loadArticleTemplatesCheck', function(hooks) {
		hooks.beforeEach(function() {
			this.owner.register('service:fetch', MockFetchService);
			this.solutions = this.owner.lookup('service:solutions');
			this.solutions.hasArticleTemplates = null;
		});

		test('should set hasArticleTemplates to true when the API returns templates', async function(assert) {
			this.owner.lookup('service:fetch').response = resolve({ article_templates: [{ id: 1, title: 'Template A' }] });

			this.solutions.loadArticleTemplatesCheck();
			await new Promise(resolve => setTimeout(resolve, 0));

			assert.true(
				this.solutions.hasArticleTemplates,
				'should set hasArticleTemplates to true when templates are returned'
			);
		});

		test('should set hasArticleTemplates to false when the API returns no templates', async function(assert) {
			this.owner.lookup('service:fetch').response = resolve({ article_templates: [] });

			this.solutions.loadArticleTemplatesCheck();
			await new Promise(resolve => setTimeout(resolve, 0));

			assert.false(
				this.solutions.hasArticleTemplates,
				'should set hasArticleTemplates to false when no templates are returned'
			);
		});

		test('should be a no-op when hasArticleTemplates is already set', async function(assert) {
			const requestSpy = this.sinon.spy(this.owner.lookup('service:fetch'), 'request');
			this.solutions.hasArticleTemplates = true;

			this.solutions.loadArticleTemplatesCheck();

			assert.notOk(requestSpy.called, 'should not call fetch when hasArticleTemplates is already set');
		});
	});
});

