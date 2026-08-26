import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { Response } from 'miragejs';

const TEST_USER = {
	privileges: ['manage_solutions']
};

const TEST_ACCOUNT = {
	features: []
};

const SELECTORS = {
	trashActions: '[data-test-id="trash-actions"]',
	restoreBtn: '[data-test-id="restore-item"]',
	deleteBtn: '[data-test-id="delete-item-forever"]',
	deleteModal: '.trash-delete-confirm-modal',
	restoreModal: '.solution-restore-confirm-modal'
};

module('Integration | Component | module-solutions/trash/trash-table/table-cells/trash-actions/component', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		this.sinon = getSinonContext();
		this.intl = this.owner.lookup('service:intl');

		set(this, 'row', { id: 1, name: 'Test Article' });
		set(this, 'options', {
			config: {
				type: 'articles',
				refreshTrashView: this.sinon.stub()
			}
		});
	});

	hooks.after(function () {
		this.owner.destroy('service:current-account');
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleSolutions::Trash::TrashTable::TableCells::TrashActions
				@row={{this.row}}
				@options={{this.options}}
			/>
		`);
	}

	test('[test-id: 61803561] Renders restore and delete buttons', async function (assert) {
		await renderComponent.call(this);

		assert.dom(SELECTORS.trashActions).exists('Trash actions container is rendered');
		assert.dom(SELECTORS.restoreBtn).exists('Restore button is present');
		assert.dom(SELECTORS.deleteBtn).exists('Delete button is present');
	});

	module('Articles type', function () {
		test('[test-id: 61803529] Restore button opens restore modal (no meta fetch for articles)', async function (assert) {
			await renderComponent.call(this);

			await click(SELECTORS.restoreBtn);

			assert.dom(SELECTORS.restoreModal).exists('Restore modal is opened');
		});

		test('[test-id: 61803578] Delete button opens delete modal (no meta fetch for articles)', async function (assert) {
			await renderComponent.call(this);

			await click(SELECTORS.deleteBtn);

			assert.dom(SELECTORS.deleteModal).exists('Delete modal is opened');
		});

		test('[test-id: 61803578] Meta URL is null for articles type', async function (assert) {
			let metaCalled = false;
			this.server.get('/api/_/solutions/articles/meta', () => {
				metaCalled = true;
				return { count: {} };
			});

			await renderComponent.call(this);

			await click(SELECTORS.restoreBtn);

			assert.notOk(metaCalled, 'Meta API was NOT called for articles type');
		});
	});

	module('Folders type', function () {
		test('[test-id: 61803577] Meta URL correct for folders', async function (assert) {
			set(this, 'row', { id: 10, name: 'Test Folder' });
			set(this, 'options', {
				config: {
					type: 'folders',
					refreshTrashView: this.sinon.stub()
				}
			});

			let metaUrl = null;
			this.server.get('/api/_/solutions/articles/meta', (schema, request) => {
				metaUrl = request.url;
				return { count: { articles: 5 } };
			});

			await renderComponent.call(this);

			await click(SELECTORS.restoreBtn);

			assert.ok(metaUrl, 'Meta API was called for folders type');
			assert.ok(metaUrl.includes('folder_id=10'), 'Meta URL contains folder_id');
			assert.ok(metaUrl.includes('filter=trash'), 'Meta URL contains trash filter');
			assert.dom(SELECTORS.restoreModal).exists('Restore modal is opened after meta load');
		});

		test('[test-id: 61803576] Delete button loads meta and opens delete modal for folders', async function (assert) {
			set(this, 'row', { id: 10, name: 'Test Folder' });
			set(this, 'options', {
				config: {
					type: 'folders',
					refreshTrashView: this.sinon.stub()
				}
			});

			let metaUrl = null;
			this.server.get('/api/_/solutions/articles/meta', (schema, request) => {
				metaUrl = request.url;
				return { count: { articles: 3 } };
			});

			await renderComponent.call(this);

			await click(SELECTORS.deleteBtn);

			assert.ok(metaUrl, 'Meta API was called');
			assert.dom(SELECTORS.deleteModal).exists('Delete modal is opened after meta load');
		});
	});

	module('Categories type', function () {
		test('[test-id: 61803575] Meta URL correct for categories', async function (assert) {
			set(this, 'row', { id: 20, name: 'Test Category' });
			set(this, 'options', {
				config: {
					type: 'categories',
					refreshTrashView: this.sinon.stub()
				}
			});

			let metaUrl = null;
			this.server.get('/api/_/solutions/folders/meta', (schema, request) => {
				metaUrl = request.url;
				return { count: { folders: 3 } };
			});

			await renderComponent.call(this);

			await click(SELECTORS.restoreBtn);

			assert.ok(metaUrl, 'Meta API was called for categories type');
			assert.ok(metaUrl.includes('category_id=20'), 'Meta URL contains category_id');
			assert.ok(metaUrl.includes('filter=trash'), 'Meta URL contains trash filter');
			assert.dom(SELECTORS.restoreModal).exists('Restore modal is opened after meta load');
		});

		test('[test-id: 61803574] Should open delete modal for categories with meta fetch', async function (assert) {
			set(this, 'row', { id: 20, name: 'Test Category' });
			set(this, 'options', {
				config: {
					type: 'categories',
					refreshTrashView: this.sinon.stub()
				}
			});

			let metaUrl = null;
			this.server.get('/api/_/solutions/folders/meta', (schema, request) => {
				metaUrl = request.url;
				return { count: { folders: 2 }, category_deleted: true };
			});

			await renderComponent.call(this);

			await click(SELECTORS.deleteBtn);

			assert.ok(metaUrl, 'Meta API was called for categories delete');
			assert.ok(metaUrl.includes('category_id=20'), 'Meta URL contains category_id');
			assert.dom(SELECTORS.deleteModal).exists('Delete modal is opened after meta load');
		});
	});

	module('Meta fetch failure', function () {
		test('Should still open modal when meta fetch fails', async function (assert) {
			set(this, 'row', { id: 10, name: 'Test Folder' });
			set(this, 'options', {
				config: {
					type: 'folders',
					refreshTrashView: this.sinon.stub()
				}
			});

			this.server.get('/api/_/solutions/articles/meta', () => {
				return new Response(500, {}, { error: 'Server error' });
			});

			await renderComponent.call(this);

			await click(SELECTORS.restoreBtn);

			assert.dom(SELECTORS.restoreModal).exists('Restore modal still opens even when meta fetch fails');
		});
	});
});
