import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { clickTrigger as basicDropdownClickTrigger } from 'ember-basic-dropdown/test-support/helpers';

const TEST_USER = {
	privileges: ['manage_solutions']
};

const TEST_ACCOUNT = {
	features: []
};

const SELECTORS = {
	restoreBtn: '[data-test-id="article-restore-button"]',
	dropdownTrigger: '[data-test-id="trashed-article-actions"]',
	deleteBtn: '[data-test-id="article-delete-button"]',
	deleteConfirmModal: '.trash-delete-confirm-modal'
};

module('Integration | Component | module-solutions/article-show/trashed-article-header', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		this.sinon = getSinonContext();

		set(this, 'article', { id: 1, name: 'Test Article' });
		set(this, 'canPermanentDelete', true);
		set(this, 'onAfterRestore', this.sinon.stub());
		set(this, 'onAfterPermanentDelete', this.sinon.stub());
	});

	hooks.after(function () {
		this.owner.destroy('service:current-account');
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleSolutions::ArticleShow::TrashedArticleHeader
				@article={{this.article}}
				@canPermanentDelete={{this.canPermanentDelete}}
				@onAfterRestore={{this.onAfterRestore}}
				@onAfterPermanentDelete={{this.onAfterPermanentDelete}}
			/>
		`);
	}

	test('Renders restore button and dropdown when canPermanentDelete is true', async function (assert) {
		await renderComponent.call(this);

		assert.dom(SELECTORS.restoreBtn).exists('Restore button is rendered');
		assert.dom(SELECTORS.dropdownTrigger).exists('Actions dropdown is rendered');
	});

	test('Hides restore button and dropdown when canPermanentDelete is false', async function (assert) {
		set(this, 'canPermanentDelete', false);

		await renderComponent.call(this);

		assert.dom(SELECTORS.restoreBtn).doesNotExist('Restore button is hidden');
		assert.dom(SELECTORS.dropdownTrigger).doesNotExist('Actions dropdown is hidden');
	});

	test('Clicking delete option in dropdown opens permanent-delete modal', async function (assert) {
		await renderComponent.call(this);

		await basicDropdownClickTrigger(SELECTORS.dropdownTrigger);
		assert.dom(SELECTORS.deleteBtn).exists('Delete option is visible in the open dropdown');
		await click(SELECTORS.deleteBtn);

		assert.dom(SELECTORS.deleteConfirmModal).exists('Permanent delete confirmation modal is shown');
		assert.dom(SELECTORS.deleteBtn).doesNotExist('Dropdown is closed after delete click');
	});

	test('Defaults canPermanentDelete to false when argument is not provided', async function (assert) {
		await render(hbs`
			<ModuleSolutions::ArticleShow::TrashedArticleHeader
				@article={{this.article}}
				@onAfterRestore={{this.onAfterRestore}}
				@onAfterPermanentDelete={{this.onAfterPermanentDelete}}
			/>
		`);

		assert.dom(SELECTORS.restoreBtn).doesNotExist('Restore button is hidden by default');
		assert.dom(SELECTORS.dropdownTrigger).doesNotExist('Actions dropdown is hidden by default');
	});
});
