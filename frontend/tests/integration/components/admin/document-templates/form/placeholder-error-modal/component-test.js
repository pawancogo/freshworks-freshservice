import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupWindowMock } from 'ember-window-mock';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import PLACEHOLDER_ERROR_MODAL from 'freshservice/tests/pages/components/admin/document-templates/placeholder-error-model';

module('Integration | Component | admin/document-templates/form/placeholder-error-modal/component', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupWindowMock(hooks);

	hooks.beforeEach(async function() {
		this.intl = this.owner.lookup('service:intl');
		this.showPlaceholderErrorModal = true;
	})

	async function renderComponent() {
		await render(hbs`
			<Admin::DocumentTemplates::Form::PlaceholderErrorModal
				@showPlaceholderErrorModal = {{this.showPlaceholderErrorModal}}
				@placeholderError          = {{this.placeholderError}}
				@onPlaceholderErrorConfirm = {{this.onPlaceholderErrorConfirm}}
			/>
		`);
	}

	test('it renders the placeholder error modal showing invalid characters in placeholders', async function(assert) {
		assert.expect(4);
		this.set('placeholderError', [
			{
				code: 'invalid_characters',
				details: [
					'{{Bank N>ame}}',
					'{{Bank address <line 2}}',
					'{{Bank address$"s line 4}}',
					'{{My New&"s}}',
					'{{Employee()s Name}}',
					'{{Job# Title}}'
				]
			}
		]);

		// Render the component
		await renderComponent();

		assert.ok(PLACEHOLDER_ERROR_MODAL.placeholderErrorModelVisible, 'The placeholder error modal is visible');

		assert.equal(
			PLACEHOLDER_ERROR_MODAL.placeholderErrorBannerText,
			this.intl.t('fs.module_admin.document_templates.placeholder_invalid_char_error'),
			'Displays correct banner text for invalid characters'
		);

		assert.equal(
			PLACEHOLDER_ERROR_MODAL.placeholderErrorDesc,
			this.intl.t('fs.module_admin.document_templates.placeholder_consolidated_error_desc'),
			'Displays correct description for invalid character errors'
		);

		assert.equal(
			PLACEHOLDER_ERROR_MODAL.errorPlaceholderListCount,
			6,
			'Lists all placeholders with invalid characters'
		);
	});

	test('it renders the placeholder error modal showing character limit exceeded in 1 placeholder', async function(assert) {
		assert.expect(4);
		this.set('placeholderError', [
			{
				code: 'placeholder_character_limit_exceeded',
				details: [
					`{{${'a'.repeat(257)}}}`
				]
			}
		]);

		// Render the component
		await renderComponent();

		assert.ok(PLACEHOLDER_ERROR_MODAL.placeholderErrorModelVisible, 'The placeholder error modal is visible');

		assert.equal(
			PLACEHOLDER_ERROR_MODAL.placeholderErrorBannerText,
			this.intl.t('fs.module_admin.document_templates.placeholder_char_limit_single_error', {placeholder_count: 1}),
			'Displays correct banner text for limit exceeded characters'
		);

		assert.equal(
			PLACEHOLDER_ERROR_MODAL.placeholderErrorDesc,
			this.intl.t('fs.module_admin.document_templates.placeholder_char_limit_error_desc'),
			'Displays correct description for limit exceeded character error'
		);

		assert.equal(
			PLACEHOLDER_ERROR_MODAL.errorPlaceholderListCount,
			1,
			'Lists all placeholders with characters limit exceeded placeholders'
		);
	});

	test('it renders the placeholder error modal showing character limit exceeded in 2 placeholder', async function(assert) {
		assert.expect(4);
		this.set('placeholderError', [
			{
				code: 'placeholder_character_limit_exceeded',
				details: [
					`{{${'a'.repeat(257)}}}`,
					`{{${'b'.repeat(257)}}}`
				]
			}
		]);

		// Render the component
		await renderComponent();

		assert.ok(PLACEHOLDER_ERROR_MODAL.placeholderErrorModelVisible, 'The placeholder error modal is visible');

		assert.equal(
			PLACEHOLDER_ERROR_MODAL.placeholderErrorBannerText,
			this.intl.t('fs.module_admin.document_templates.placeholder_char_limit_error', {placeholder_count: 2}),
			'Displays correct banner text for limit exceeded characters'
		);

		assert.equal(
			PLACEHOLDER_ERROR_MODAL.placeholderErrorDesc,
			this.intl.t('fs.module_admin.document_templates.placeholder_char_limit_error_desc'),
			'Displays correct description for limit exceeded character error'
		);

		assert.equal(
			PLACEHOLDER_ERROR_MODAL.errorPlaceholderListCount,
			2,
			'Lists all placeholders with characters limit exceeded placeholders'
		);
	});

	test('it renders the placeholder error modal showing character limit exceeded and invalid characters in placeholders', async function(assert) {
		assert.expect(4);
		this.set('placeholderError', [
			{
				code: 'invalid_characters',
				details: [
					'{{Bank N>ame}}',
					'{{Bank address <line 2}}',
					'{{Bank address$"s line 4}}',
					'{{My New&"s}}',
					'{{Employee()s Name}}',
					'{{Job# Title}}'
				]
			},
			{
				code: 'placeholder_character_limit_exceeded',
				details: [
					`{{${'a'.repeat(257)}}}`
				]
			}
		]);

		// Render the component
		await renderComponent();

		assert.ok(PLACEHOLDER_ERROR_MODAL.placeholderErrorModelVisible, 'The placeholder error modal is visible');

		assert.equal(
			PLACEHOLDER_ERROR_MODAL.placeholderErrorBannerText,
			this.intl.t('fs.module_admin.document_templates.placeholder_consolidated_error'),
			'Displays correct banner text for consolidated error'
		);

		assert.equal(
			PLACEHOLDER_ERROR_MODAL.placeholderErrorDesc,
			this.intl.t('fs.module_admin.document_templates.placeholder_consolidated_error_desc'),
			'Displays correct description for consolidated error'
		);

		assert.equal(
			PLACEHOLDER_ERROR_MODAL.errorPlaceholderListCount,
			7,
			'Lists all placeholders with characters limit exceeded and invalid characters in placeholders'
		);
	});
});
