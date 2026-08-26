import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';

const TEST_USER = {
	privileges: ['manage_solutions']
};

const TEST_ACCOUNT = {
	features: []
};

const SELECTORS = {
	locationCell: '.location-cell',
	locationText: '.location-cell .ellipsis'
};

module('Integration | Component | module-solutions/trash/trash-table/table-cells/location-cell/component', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
	});

	hooks.after(function () {
		this.owner.destroy('service:current-account');
	});

	module('Articles type', function () {
		test('[test-id: 61803561] Articles show folder_name', async function (assert) {
			set(this, 'row', { id: 1, folder_name: 'My Folder', category_name: 'My Category' });
			set(this, 'options', { config: { type: 'articles' } });

			await render(hbs`
				<ModuleSolutions::Trash::TrashTable::TableCells::LocationCell
					@row={{this.row}}
					@options={{this.options}}
				/>
			`);

			assert.dom(SELECTORS.locationCell).exists('Location cell is rendered');
			assert.dom(SELECTORS.locationText).hasText('My Folder', 'Shows folder_name for articles');
		});

		test('[test-id: 61803561] Missing folder_name shows dash', async function (assert) {
			set(this, 'row', { id: 1 });
			set(this, 'options', { config: { type: 'articles' } });

			await render(hbs`
				<ModuleSolutions::Trash::TrashTable::TableCells::LocationCell
					@row={{this.row}}
					@options={{this.options}}
				/>
			`);

			assert.dom(SELECTORS.locationText).hasText('-', 'Shows dash when folder_name is missing');
		});
	});

	module('Folders type', function () {
		test('[test-id: 61803561] Folders show category_name', async function (assert) {
			set(this, 'row', { id: 10, folder_name: 'My Folder', category_name: 'My Category' });
			set(this, 'options', { config: { type: 'folders' } });

			await render(hbs`
				<ModuleSolutions::Trash::TrashTable::TableCells::LocationCell
					@row={{this.row}}
					@options={{this.options}}
				/>
			`);

			assert.dom(SELECTORS.locationCell).exists('Location cell is rendered');
			assert.dom(SELECTORS.locationText).hasText('My Category', 'Shows category_name for folders');
		});

		test('[test-id: 61803561] Missing category_name shows dash', async function (assert) {
			set(this, 'row', { id: 10 });
			set(this, 'options', { config: { type: 'folders' } });

			await render(hbs`
				<ModuleSolutions::Trash::TrashTable::TableCells::LocationCell
					@row={{this.row}}
					@options={{this.options}}
				/>
			`);

			assert.dom(SELECTORS.locationText).hasText('-', 'Shows dash when category_name is missing');
		});
	});

	module('Categories type', function () {
		test('[test-id: 61803561] Categories type returns dash even with folder_name and category_name present', async function (assert) {
			set(this, 'row', { id: 20, folder_name: 'My Folder', category_name: 'My Category' });
			set(this, 'options', { config: { type: 'categories' } });

			await render(hbs`
				<ModuleSolutions::Trash::TrashTable::TableCells::LocationCell
					@row={{this.row}}
					@options={{this.options}}
				/>
			`);

			assert.dom(SELECTORS.locationCell).exists('Location cell is rendered');
			assert.dom(SELECTORS.locationText).hasText('-', 'Shows dash for categories type since locationText returns empty string');
		});
	});

});
