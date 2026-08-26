import { set } from '@ember/object';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';

import Solutions from 'freshservice/tests/pages/components/module-solutions/common';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

module('Integration | Component | module-solutions/category-list/category-header', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('categories', 'folders');
	});

	async function renderComponent(){
		return render(
			hbs`<ModuleSolutions::CategoryList::CategoryHeader 
			@category={{category}}
			/>`)
	}

	test('Should render category header with folders', async function(assert) {
		stubCurrentUser({ privileges: ['manage_solutions'] });
		stubCurrentAccount({ isSingleWsMode: true, isMultiWorkspaceMode: false });
		set(this, 'category', await this.store.findRecord('category', 1));

		await renderComponent();

		await Solutions.sidebar.openCategory();
		assert.equal(Solutions.sidebar.categoryCount, 1);
		assert.equal(Solutions.sidebar.folderCount, 3);
	});

	test('Should display category short description while hover the category', async function(assert) {
		stubCurrentUser({ privileges: ['manage_solutions'] });
		stubCurrentAccount({ isSingleWsMode: false, isMultiWorkspaceMode: true });
		set(this, 'category', await this.store.findRecord('category', 2));

		await renderComponent();

		await Solutions.sidebar.hoverCategoryName();
		assert.ok(Solutions.sidebar.categoryInfoVisible, 'Should display the workspace details on hover');
		assert.equal(Solutions.sidebar.categoryName,'Test Category', 'Should render the category name on hover');
	});
});
