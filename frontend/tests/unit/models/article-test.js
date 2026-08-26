import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

module('Unit | Model | article', function(hooks) {
	setupTest(hooks);
	setupMirage(hooks);

	hooks.beforeEach(function() {
		this.server.loadFixtures('articles');
		this.store = this.owner.lookup('service:store');
		this.currentAccount = this.owner.lookup('service:current-account');
	});

	hooks.afterEach(function() {
		this.owner.destroy('service:current-account');
	});

	module('copyableOptions', function() {
		test('should return ignoreAttributes with attributes not in the copy list', async function(assert) {
			const article = await this.store.findRecord('article', 1);

			const copyableOptions = article.copyableOptions;

			assert.ok(copyableOptions, 'should return copyable options');
			assert.ok(copyableOptions.ignoreAttributes, 'should have ignoreAttributes property');
			assert.ok(Array.isArray(copyableOptions.ignoreAttributes), 'should be an array');
		});

		test('should include specific attributes in the copy list', async function(assert) {
			const article = await this.store.findRecord('article', 1);
			const copyableOptions = article.copyableOptions;

			const attributesToCopy = ['description', 'articleType', 'tags', 'keywords', 'categoryId', 'folderId', 'cloudFiles'];
			assert.expect(attributesToCopy.length);

			for (const attr of attributesToCopy) {
				assert.notOk(
					copyableOptions.ignoreAttributes.includes(attr),
					`should not ignore ${attr} attribute`
				);
			}
		});

		test('should ignore specific attributes from the copy list', async function(assert) {
			const article = await this.store.findRecord('article', 1);
			const copyableOptions = article.copyableOptions;

			const attributesToIgnore = ['title', 'status', 'attachments'];
			assert.expect(attributesToIgnore.length);

			for (const attr of attributesToIgnore) {
				assert.ok(
					copyableOptions.ignoreAttributes.includes(attr),
					`should ignore ${attr} attribute`
				);
			}
		});
	});
});

