import { module, test } from 'qunit';
import { set } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import Category from 'freshservice/tests/pages/components/module-solutions/category';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

const MOCK_DATA = {
	invalid: { name: 'wrong name' },
	update: { description: 'test update' }
};

const PRIVILEGES = {
	scoped_privileges: { 0: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'], 1: [], 2: [], 3: [] },
	privileges: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution']
}

module('Integration | Component | module-solutions/article-table/table-header/category-actions', function(hooks) {

	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		stubCurrentUser(PRIVILEGES);
		this.owner.lookup('router:main').setupRouter();

		this.server.loadFixtures('categories');
		this.server.loadFixtures('folders');

		set(this, 'store', this.owner.lookup('service:store'));
		set(this, 'model', await this.store.findRecord('category', 2));
	});

	test('Should render category actions component with actions items', async function(assert) {
		await render(hbs`<ModuleSolutions::ArticleTable::TableHeader::CategoryActions @model={{model}} />`);

		assert.ok(Category.actions.exists);
		assert.equal(Category.actions.itemsCount, 2);
	});

	test('Should throw validation error on submitting with wrong category name, close delete modal on cancel, rollback model on discarding category edit', async function(assert) {

		await render(hbs`<ModuleSolutions::ArticleTable::TableHeader::CategoryActions @model={{model}} />`);

		await Category.actions.clickDelete()
		await Category.actions.deleteModal.confirmName(MOCK_DATA.invalid.name).submit();

		assert.equal(Category.actions.deleteModal.invalidName, 1);

		await Category.actions.deleteModal.cancel();
		assert.notOk(Category.actions.deleteModal.exists);

		await Category.actions.clickEdit();
		await Category.editForm.fillDescription(MOCK_DATA.update.description).cancel();
		assert.notOk(Category.editForm.exists);
	});

	test('Should delete category', async function(assert) {
		stubCurrentAccount({
			accountData: {
				freddy_configs: {
					kbase_insights_toggle_eligible: true,
					kbase_insights_config: true
				}
			}
		});
		const successFlash = spyFlashMessage('success');

		await render(hbs`<ModuleSolutions::ArticleTable::TableHeader::CategoryActions @model={{model}} />`);
		await Category.actions.clickDelete();
		await Category.actions.deleteModal.confirmName(this.model.name).submit();

		assert.ok(successFlash.calledOnce);
	});

	test('Should throw 500, when deletion fails', async function(assert) {
		const errorFlash = spyFlashMessage('danger');

		set(this, 'model', await this.store.findRecord('category', 3));

		await render(hbs`<ModuleSolutions::ArticleTable::TableHeader::CategoryActions @model={{model}} />`);
		await Category.actions.clickDelete();
		await Category.actions.deleteModal.confirmName(this.model.name).submit();

		assert.ok(errorFlash.calledOnce);
	});

	test('Should update category', async function(assert) {
		stubCurrentUser({
			...PRIVILEGES,
			userData: {
				privileged_workspaces: {
					publish_solution: [8]
				}
			}
		});

		await this.store.findAll('workspace');
		
		const successFlash = spyFlashMessage('success');

		await render(hbs`<ModuleSolutions::ArticleTable::TableHeader::CategoryActions @model={{model}} />`);

		await Category.actions.clickEdit();
		await Category.editForm.fillDescription(MOCK_DATA.update.description).save();

		assert.ok(successFlash.calledOnce);
	});
});
