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
import { setComponentTemplate } from '@ember/component';
import templateOnly from '@ember/component/template-only';

const TEST_USER = {
	privileges: ['manage_solutions']
};

const TEST_ACCOUNT = {
	features: []
};

const SELECTORS = {
	nameCell: '.name-cell',
	nameLink: '[data-test-id="name-detail-button"]',
	detailsModalStub: '[data-test-id="details-modal-stub"]'
};

module('Integration | Component | module-solutions/trash/trash-table/table-cells/name-cell/component', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		this.sinon = getSinonContext();

		// Stub TrashItemDetailsModal to avoid its complex async lifecycle (API calls in constructor)
		const DetailsModalStub = setComponentTemplate(
			hbs`<div class="details-modal-stub" data-test-id="details-modal-stub" data-type={{@type}}>
				<button data-test-id="stub-close" type="button" {{on "click" @closeModal}}>Close</button>
				<button data-test-id="stub-restore" type="button" {{on "click" @onRestore}}>Restore</button>
			</div>`,
			templateOnly()
		);
		this.owner.register('component:module-solutions/trash/trash-item-details-modal', DetailsModalStub);

		set(this, 'row', { id: 1, name: 'Test Article Title' });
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

	test('[test-id: 61803562] Should render row name as a clickable link', async function (assert) {
		await render(hbs`
			<ModuleSolutions::Trash::TrashTable::TableCells::NameCell
				@row={{this.row}}
				@options={{this.options}}
			/>
		`);

		assert.dom(SELECTORS.nameCell).exists('Name cell is rendered');
		assert.dom(SELECTORS.nameLink).hasText('Test Article Title', 'Row name is displayed');
	});

	test('[test-id: 61803562] Should open details modal when name is clicked', async function (assert) {
		await render(hbs`
			<ModuleSolutions::Trash::TrashTable::TableCells::NameCell
				@row={{this.row}}
				@options={{this.options}}
			/>
		`);

		assert.dom(SELECTORS.detailsModalStub).doesNotExist('Modal is not shown initially');

		await click(SELECTORS.nameLink);

		assert.dom(SELECTORS.detailsModalStub).exists('Details modal is opened after clicking name');
	});

	test('[test-id: 61803562] Should call refreshTrashView when onRestore is triggered', async function (assert) {
		await render(hbs`
			<ModuleSolutions::Trash::TrashTable::TableCells::NameCell
				@row={{this.row}}
				@options={{this.options}}
			/>
		`);

		// Open the modal
		await click(SELECTORS.nameLink);

		// Trigger restore from the stub modal
		await click('[data-test-id="stub-restore"]');

		assert.ok(this.options.config.refreshTrashView.calledOnce, 'refreshTrashView was called after restore');
		// Modal should be closed after onRestore (closeModal is called internally)
		assert.dom(SELECTORS.detailsModalStub).doesNotExist('Modal is closed after restore');
	});

	test('[test-id: 61803562] Should open details modal when options.config.type is not provided', async function (assert) {
		set(this, 'options', {
			config: {
				refreshTrashView: this.sinon.stub()
			}
		});

		await render(hbs`
			<ModuleSolutions::Trash::TrashTable::TableCells::NameCell
				@row={{this.row}}
				@options={{this.options}}
			/>
		`);

		await click(SELECTORS.nameLink);

		assert.dom(SELECTORS.detailsModalStub).exists('Modal opens when type is not provided');
	});
});
