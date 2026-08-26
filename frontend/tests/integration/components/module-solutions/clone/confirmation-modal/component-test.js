import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import cloneModal from 'freshservice/tests/pages/components/module-solutions/clone/confirmation-modal';

module('Integration | Component | module-solutions/clone/confirmation-modal', function(hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		this.intl = this.owner.lookup('service:intl');
		let sinon = getSinonContext();

		setProperties(this, {
			toggleModal: true,
			isPrimaryArticle: true,
			primaryLanguage: 'English',
			translatedArticlesCount: 5,
			onCloneConfirm: sinon.spy(),
			onCloneCancel: sinon.spy()
		});
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleSolutions::Clone::ConfirmationModal
				@toggleModal={{this.toggleModal}}
				@isPrimaryArticle={{this.isPrimaryArticle}}
				@primaryLanguage={{this.primaryLanguage}}
				@translatedArticlesCount={{this.translatedArticlesCount}}
				@onCloneConfirm={{this.onCloneConfirm}}
				@onCloneCancel={{this.onCloneCancel}}
				@parentArticleId={{this.parentArticleId}}
			/>
		`);
	}

	test('it renders correctly with default properties', async function(assert) {
		await renderComponent();

		assert.ok(cloneModal.isVisible, 'should display the modal');
		assert.equal(cloneModal.title, this.intl.t('fs.solutions.clone.clone_article'), 'should display the correct title for primary article');
		assert.ok(cloneModal.body.includes(this.translatedArticlesCount.toString()), 'should include translated count in body text');
		assert.equal(cloneModal.checkbox.label, this.intl.t('fs.solutions.clone.clone_all_x_translated_articles', { translatedArticlesCount: this.translatedArticlesCount }), 'should display the checkbox label with translated articles count');
		assert.notOk(cloneModal.checkbox.input.isChecked, 'should have checkbox unchecked by default');
	});

	test('it calls onCloneConfirm with false when confirmed without checking checkbox', async function(assert) {
		await renderComponent();

		await cloneModal.confirmButton.click();
		assert.ok(this.onCloneConfirm.calledWith(false), 'should call onCloneConfirm with false');
	});

	test('it calls onCloneConfirm with true when confirmed after checking checkbox', async function(assert) {
		await renderComponent();

		await cloneModal.checkbox.input.click();
		assert.ok(cloneModal.checkbox.input.isChecked, 'should have checkbox checked');

		await cloneModal.confirmButton.click();
		assert.ok(this.onCloneConfirm.calledWith(true), 'should call onCloneConfirm with true');
	});

	test('cancel button is visible and clickable', async function(assert) {
		await renderComponent();

		assert.ok(cloneModal.cancelButton.isVisible, 'should display the cancel button');
		await cloneModal.cancelButton.click();
		assert.notOk(cloneModal.isVisible, 'should hide the modal after cancel');
	});

	test('it toggles checkbox state correctly', async function(assert) {
		await renderComponent();

		await cloneModal.checkbox.input.click();
		assert.ok(cloneModal.checkbox.input.isChecked, 'should be checked after click');

		await cloneModal.checkbox.input.click();
		assert.notOk(cloneModal.checkbox.input.isChecked, 'should be unchecked after second click');
	});

	module('Translated Article', function(hooks) {
		hooks.beforeEach(function() {
			this.set('isPrimaryArticle', false);
			this.set('parentArticleId', 12345);
		});

		test('it should render the modal correctly for translated article', async function(assert) {
			await renderComponent();

			assert.equal(cloneModal.title, this.intl.t('fs.solutions.clone.clone_translated_article'), 'should display the correct title');
			assert.ok(cloneModal.body.includes(this.intl.t('fs.solutions.clone.clone_both_primary_and_translated_articles', { primaryLanguage: this.primaryLanguage })), 'should display the correct body text');

			assert.ok(cloneModal.originalArticleLink.isVisible, 'should display the original article link');
			assert.ok(cloneModal.originalArticleLink.href.includes(`/solutions/articles/${this.parentArticleId}`), 'should display correct link');

			assert.ok(cloneModal.dontShowAgainCheckbox.label.includes(this.intl.t('fs.solutions.clone.dont_show_again')), 'should display dont show again checkbox');
			assert.notOk(cloneModal.dontShowAgainCheckbox.input.isChecked, 'should be unchecked by default');
		});

		test('it handles checkbox and confirm action', async function(assert) {
			await renderComponent();

			await cloneModal.dontShowAgainCheckbox.input.click();
			assert.ok(cloneModal.dontShowAgainCheckbox.input.isChecked, 'should be checked');

			await cloneModal.confirmButton.click();
			assert.ok(this.onCloneConfirm.calledWith(false), 'should call onCloneConfirm with false');
		});
	});
});
