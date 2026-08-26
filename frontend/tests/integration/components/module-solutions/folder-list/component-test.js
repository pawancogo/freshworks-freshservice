import { set } from '@ember/object';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import sinon from 'sinon';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import Folder from 'freshservice/tests/pages/components/module-solutions/folder';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

module('Integration | Component | module-solutions/folder-list', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		stubCurrentUser(PLAY_GOD_USER);
		this.server.loadFixtures('categories');
		this.server.loadFixtures('folders');

		set(this, 'store', this.owner.lookup('service:store'));
	});

	test('Should render component and perform reorder', async function(assert) {
		const category = await this.store.findRecord('category', 2);
		const folders = await this.store.query('folder', { category_id: 2 });

		const orginalList = folders.map(folder => folder.name);

		set(this, 'category', category);

		await render(hbs`<ModuleSolutions::FolderList @class="folder-list" @category={{category}} />`);

		const indexFolderText = Folder.reordering.list.objectAt(0).text;

		await Folder.reordering.lib.sort(0, 3, false);

		assert.equal(Folder.reordering.lib.items().count, folders.length);
		assert.notEqual(Folder.reordering.list.objectAt(0).text, indexFolderText);
		assert.equal(Folder.reordering.list.objectAt(3).text, indexFolderText);
		assert.notOk(Folder.reordering.compareList(orginalList, Folder.reordering.list.mapBy('text')));
	});

	test('Should trigger the updateDeleteFolderProperties action and update folder on clicking other folder', async function(assert) {
		stubCurrentAccount({
			isSolutionFolderHierarchyAllowed: true
		});
		const category = await this.store.findRecord('category', 2);
		await this.store.findAll('folder');

		set(this, 'category', category);

		await render(hbs`<ModuleSolutions::FolderList @class="folder-list" @category={{category}} />`);
		await Folder.folderList[0].clickFolder();
		assert.equal(Folder.folderList[0].folderName,'Test Folder', 'Should show the folder name as expected');
		await Folder.folderList[2].clickFolder();
		assert.equal(Folder.folderList[2].folderName,'Folder with visibility Agent Groups', 'Should show the folder name after clicking as expected');
	});

	test('Should not change the reorder list after clicking the folder', async function(assert) {
		stubCurrentAccount({
			isSolutionFolderHierarchyAllowed: true
		});
		const category = await this.store.findRecord('category', 2);
		await this.store.query('folder', { category_id: 2 });

		set(this, 'category', category);

		await render(hbs`<ModuleSolutions::FolderList @class="folder-list" @category={{category}} />`);

		const indexFolderText = Folder.reordering.list.objectAt(0).text;

		await Folder.reordering.lib.sort(0, 3, false);

		assert.equal(Folder.reordering.list.objectAt(3).text, indexFolderText, 'Shold show first folder at third position after sort');

		await Folder.folderList[0].clickFolder();
		assert.equal(Folder.reordering.list.objectAt(3).text, indexFolderText, 'Shold show first folder at third position after folder selection');
	});

	test('Should not change the reorder list if reorder API returns 500', async function(assert) {
		stubCurrentAccount({
			isSolutionFolderHierarchyAllowed: true
		});

		this.server.put('/api/_/solutions/folders/reorder', {}, 500);

		const category = await this.store.findRecord('category', 2);
		await this.store.query('folder', { category_id: 2 });

		set(this, 'category', category);
		const consoleErrorStub = sinon.stub(console, 'error');

		await render(hbs`<ModuleSolutions::FolderList @class="folder-list" @category={{category}} />`);


		await Folder.reordering.lib.sort(0, 3, false);

		assert.ok(consoleErrorStub.calledOnce);
		consoleErrorStub.restore();
	});

	test('MSP_ENV: Should not allow to reorder the folders list', async function(assert) {
		stubCurrentAccount({
			isSolutionFolderHierarchyAllowed: true,
			msp: true
		});

		const category = await this.store.findRecord('category', 2);
		await this.store.query('folder', { category_id: 2 });

		set(this, 'category', category);

		await render(hbs`<ModuleSolutions::FolderList @class="folder-list" @category={{category}} />`);

		assert.notOk(Folder.reordering.list[0].dragHandle.isVisible, 'Should not allow reorder folders for msp');
	});
});
