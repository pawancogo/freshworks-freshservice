import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { render, click, fillIn } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { Response } from 'miragejs';

const TEST_USER = {
	privileges: ['manage_solutions', 'delete_solution']
};

const TEST_ACCOUNT = {
	features: []
};

const SELECTORS = {
	modal: '.trash-delete-confirm-modal',
	title: '.trash-delete-confirm-modal .title',
	confirmInput: '[data-test-field-name="delete-article-confirm-input"] input',
	submitBtn: '.trash-delete-confirm-modal [data-test-id="modal-submit"]',
	closeBtn: '.trash-delete-confirm-modal .ember-modal-close',
	warningMessage: '.trash-delete-confirm-modal .inline-messages-warning'
};

module('Integration | Component | module-solutions/trash/delete-confirm-modal/component', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		this.sinon = getSinonContext();
		this.intl = this.owner.lookup('service:intl');

		set(this, 'isOpen', true);
		set(this, 'item', { id: 1, name: 'Test Article' });
		set(this, 'type', 'articles');
		set(this, 'totalFolders', 0);
		set(this, 'totalArticles', 0);
		set(this, 'afterDelete', this.sinon.stub().resolves());
		set(this, 'onClose', this.sinon.stub());
	});

	hooks.after(function () {
		this.owner.destroy('service:current-account');
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleSolutions::Trash::DeleteConfirmModal
				@isOpen={{this.isOpen}}
				@type={{this.type}}
				@item={{this.item}}
				@totalFolders={{this.totalFolders}}
				@totalArticles={{this.totalArticles}}
				@afterDelete={{this.afterDelete}}
				@onClose={{this.onClose}}
			/>
		`);
	}

	test('[test-id: 61803575] Renders modal when isOpen is true', async function (assert) {
		await renderComponent.call(this);

		assert.dom(SELECTORS.modal).exists('Delete confirm modal is rendered');
		assert.dom(SELECTORS.confirmInput).exists('Confirm text input is present');
	});

	test('[test-id: 61803581] Does not render modal when isOpen is false', async function (assert) {
		set(this, 'isOpen', false);
		await renderComponent.call(this);

		assert.dom(SELECTORS.modal).doesNotExist('Modal is not rendered when isOpen is false');
	});

	test('[test-id: 61803580] Submit button is disabled until "Delete" is typed', async function (assert) {
		await renderComponent.call(this);

		const submitBtn = this.element.querySelector(SELECTORS.submitBtn);
		assert.ok(
			submitBtn.classList.contains('disabled'),
			'Submit button has disabled class when input is empty'
		);
	});

	test('[test-id: 61803578] Typing "Delete" and submit calls permanent delete API for articles', async function (assert) {
		let deleteUrl = null;
		this.server.delete('/api/_/solutions/articles/1/delete_forever', (schema, request) => {
			deleteUrl = request.url;
			return {};
		});

		const successFlash = spyFlashMessage('success');
		await renderComponent.call(this);

		const keyword = this.intl.t('fs.solutions.trash.delete.keyword');
		await fillIn(SELECTORS.confirmInput, keyword);
		await click(SELECTORS.submitBtn);

		assert.ok(deleteUrl, 'DELETE API was called');
		assert.ok(deleteUrl.includes('/solutions/articles/1/delete_forever'), 'Correct endpoint was called');
		assert.ok(successFlash.calledOnce, 'Success flash message shown');
		assert.ok(this.afterDelete.calledOnce, 'afterDelete callback was called');
	});

	test('[test-id: 61803580] Typing wrong text and submit does not call delete API', async function (assert) {
		let deleteCalled = false;
		this.server.delete('/api/_/solutions/articles/1/delete_forever', () => {
			deleteCalled = true;
			return {};
		});

		await renderComponent.call(this);

		await fillIn(SELECTORS.confirmInput, 'wrong');
		await click(SELECTORS.submitBtn);

		assert.false(deleteCalled, 'Delete API was not called when confirm text does not match');
		assert.false(this.afterDelete.called, 'afterDelete was not called');
	});

	test('Failed delete shows error flash', async function (assert) {
		this.server.delete('/api/_/solutions/articles/1/delete_forever', () => new Response(500, {}, { error: 'Server error' }));

		const dangerFlash = spyFlashMessage('danger');
		await renderComponent.call(this);

		const keyword = this.intl.t('fs.solutions.trash.delete.keyword');
		await fillIn(SELECTORS.confirmInput, keyword);
		await click(SELECTORS.submitBtn);

		assert.ok(dangerFlash.calledOnce, 'Flash danger message shown on API error');
	});

	test('[test-id: 61803635] Shows 403 unauthorised flash on forbidden delete', async function (assert) {
		const fetchService = this.owner.lookup('service:fetch');
		const err = new Error('Forbidden');
		err.status = 403;
		this.sinon.stub(fetchService, 'request').rejects(err);

		const dangerFlash = spyFlashMessage('danger');
		await renderComponent.call(this);

		const keyword = this.intl.t('fs.solutions.trash.delete.keyword');
		await fillIn(SELECTORS.confirmInput, keyword);
		await click(SELECTORS.submitBtn);

		assert.ok(dangerFlash.calledOnce, 'Unauthorised danger flash shown on 403 delete error');
	});

	test('[test-id: 61803581] Close resets state and calls onClose', async function (assert) {
		await renderComponent.call(this);

		await fillIn(SELECTORS.confirmInput, 'some text');
		await click(SELECTORS.submitBtn);

		assert.false(this.afterDelete.called, 'afterDelete was not called when confirm text did not match');

		assert.dom(SELECTORS.closeBtn).exists('Close button is present');
		await click(SELECTORS.closeBtn);
		assert.ok(this.onClose.called, 'onClose callback was called');
	});

	module('Works for different types', function () {
		test('[test-id: 61803576] Works for folders type', async function (assert) {
			set(this, 'type', 'folders');
			set(this, 'item', { id: 10, name: 'Test Folder' });
			set(this, 'totalFolders', 2);
			set(this, 'totalArticles', 5);

			let deleteUrl = null;
			this.server.delete('/api/_/solutions/folders/10/delete_forever', (schema, request) => {
				deleteUrl = request.url;
				return {};
			});

			const successFlash = spyFlashMessage('success');
			await renderComponent.call(this);

			assert.dom(SELECTORS.modal).exists('Modal rendered for folders type');

			const keyword = this.intl.t('fs.solutions.trash.delete.keyword');
			await fillIn(SELECTORS.confirmInput, keyword);
			await click(SELECTORS.submitBtn);

			assert.ok(deleteUrl, 'DELETE API called for folder');
			assert.ok(deleteUrl.includes('/solutions/folders/10/delete_forever'), 'Correct folder endpoint called');
			assert.ok(successFlash.calledOnce, 'Success flash shown');
		});

		test('[test-id: 61803574] Works for categories type', async function (assert) {
			set(this, 'type', 'categories');
			set(this, 'item', { id: 20, name: 'Test Category' });
			set(this, 'totalFolders', 3);
			set(this, 'totalArticles', 10);

			let deleteUrl = null;
			this.server.delete('/api/_/solutions/categories/20/delete_forever', (schema, request) => {
				deleteUrl = request.url;
				return {};
			});

			const successFlash = spyFlashMessage('success');
			await renderComponent.call(this);

			assert.dom(SELECTORS.modal).exists('Modal rendered for categories type');

			const keyword = this.intl.t('fs.solutions.trash.delete.keyword');
			await fillIn(SELECTORS.confirmInput, keyword);
			await click(SELECTORS.submitBtn);

			assert.ok(deleteUrl, 'DELETE API called for category');
			assert.ok(deleteUrl.includes('/solutions/categories/20/delete_forever'), 'Correct category endpoint called');
			assert.ok(successFlash.calledOnce, 'Success flash shown');
		});
	});
});
