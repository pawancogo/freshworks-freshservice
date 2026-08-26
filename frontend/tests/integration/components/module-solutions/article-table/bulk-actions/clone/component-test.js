import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import StorageObject from 'ember-local-storage/local/object';
import bulkActionsClone from 'freshservice/tests/pages/components/module-solutions/bulk-actions-clone';
import cloneConfirmationModal from 'freshservice/tests/pages/components/module-solutions/clone/confirmation-modal';
import cloneLocationModal from 'freshservice/tests/pages/components/module-solutions/clone/location-modal';

module('Integration | Component | module-solutions/article-table/bulk-actions/clone', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		stubCurrentAccount({
			temp_features: ['mee_article_clone', 'mee_bulk_article_clone']
		});

		stubCurrentUser({
			userId: 1
		});

		// Default: primary articles without translations
		this.set('selectedArticles', [
			this.server.create('article', { parentId: null, childArticlesCount: 0 }),
			this.server.create('article', { parentId: null, childArticlesCount: 0 })
		]);
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleSolutions::ArticleTable::BulkActions::Clone
				@selectedArticles={{this.selectedArticles}}
			/>
		`);
	}

	module('Rendering', function() {
		test('it should render clone button when feature flags are enabled', async function(assert) {
			await renderComponent.call(this);

			assert.ok(bulkActionsClone.cloneButton.isVisible, 'should display the clone button');
		});

		test('it should not render clone button when mee_article_clone feature is disabled', async function(assert) {
			stubCurrentAccount({
				temp_features: ['mee_bulk_article_clone']
			});

			await renderComponent.call(this);

			assert.notOk(bulkActionsClone.cloneButton.isVisible, 'should not display the clone button');
		});

		test('it should not render clone button when mee_bulk_article_clone feature is disabled', async function(assert) {
			stubCurrentAccount({
				temp_features: ['mee_article_clone']
			});

			await renderComponent.call(this);

			assert.notOk(bulkActionsClone.cloneButton.isVisible, 'should not display the clone button');
		});
	});

	module('Primary Articles Without Translations', function() {
		test('it should show location modal directly when clicking clone', async function(assert) {
			this.set('selectedArticles', [
				this.server.create('article', { parentId: null, childArticlesCount: 0 })
			]);

			await renderComponent.call(this);
			await bulkActionsClone.cloneButton.click();
			await settled();

			assert.notOk(bulkActionsClone.cloneConfirmationModal.isVisible, 'should not display the confirmation modal');
			assert.ok(bulkActionsClone.cloneLocationModal.isVisible, 'should display the location modal directly');
		});

		test('it should close location modal when cancel is clicked', async function(assert) {
			this.set('selectedArticles', [
				this.server.create('article', { parentId: null, childArticlesCount: 0 })
			]);

			await renderComponent.call(this);
			await bulkActionsClone.cloneButton.click();
			await settled();

			assert.ok(bulkActionsClone.cloneLocationModal.isVisible, 'should display the location modal');

			// Cancel the location modal - covers toggleCloneLocationModal action
			await cloneLocationModal.cancelButton.click();
			await settled();

			assert.notOk(bulkActionsClone.cloneLocationModal.isVisible, 'should hide the location modal');
		});
	});

	module('Primary Articles With Translations', function() {
		test('it should show confirmation modal when clicking clone', async function(assert) {
			this.set('selectedArticles', [
				this.server.create('article', { parentId: null, childArticlesCount: 3 })
			]);

			await renderComponent.call(this);
			await bulkActionsClone.cloneButton.click();
			await settled();

			assert.ok(bulkActionsClone.cloneConfirmationModal.isVisible, 'should display the confirmation modal');
			assert.notOk(bulkActionsClone.cloneLocationModal.isVisible, 'should not display the location modal yet');
		});

		test('it should show location modal after confirming in confirmation modal', async function(assert) {
			this.set('selectedArticles', [
				this.server.create('article', { parentId: null, childArticlesCount: 3 })
			]);

			await renderComponent.call(this);
			await bulkActionsClone.cloneButton.click();
			await settled();

			// Confirm in the confirmation modal - covers onCloneConfirm action
			await cloneConfirmationModal.confirmButton.click();
			await settled();

			assert.notOk(bulkActionsClone.cloneConfirmationModal.isVisible, 'should hide the confirmation modal');
			assert.ok(bulkActionsClone.cloneLocationModal.isVisible, 'should display the location modal');
		});
	});

	module('Translated Articles', function(hooks) {
		hooks.beforeEach(function() {
			this.set('selectedArticles', [
				this.server.create('article', { parentId: 1, childArticlesCount: 0 })
			]);
		});

		hooks.afterEach(function() {
			window.localStorage?.removeItem('storage:solutions/preferences');
			resetStorages();
		});

		test('it should show confirmation modal when clicking clone', async function(assert) {
			await renderComponent.call(this);
			await bulkActionsClone.cloneButton.click();
			await settled();

			assert.ok(bulkActionsClone.cloneConfirmationModal.isVisible, 'should display the confirmation modal for translated articles');
		});

		test('it should skip confirmation modal when skipCloneConfirmation preference is set', async function(assert) {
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

			await renderComponent.call(this);
			await bulkActionsClone.cloneButton.click();
			await settled();

			assert.notOk(bulkActionsClone.cloneConfirmationModal.isVisible, 'should not display the confirmation modal');
			assert.ok(bulkActionsClone.cloneLocationModal.isVisible, 'should display the location modal directly');
		});
	});

	module('Multiple Articles Selection', function() {
		test('it should show location modal for multiple articles without translations', async function(assert) {
			this.set('selectedArticles', [
				this.server.create('article', { parentId: null, childArticlesCount: 0 }),
				this.server.create('article', { parentId: null, childArticlesCount: 0 }),
				this.server.create('article', { parentId: null, childArticlesCount: 0 })
			]);

			await renderComponent.call(this);
			await bulkActionsClone.cloneButton.click();
			await settled();

			assert.ok(bulkActionsClone.cloneLocationModal.isVisible, 'should display location modal directly');
		});

		test('it should show confirmation modal when any article has translations', async function(assert) {
			this.set('selectedArticles', [
				this.server.create('article', { parentId: null, childArticlesCount: 0 }),
				this.server.create('article', { parentId: null, childArticlesCount: 5 })
			]);

			await renderComponent.call(this);
			await bulkActionsClone.cloneButton.click();
			await settled();

			assert.ok(bulkActionsClone.cloneConfirmationModal.isVisible, 'should display confirmation modal');
		});
	});

});
