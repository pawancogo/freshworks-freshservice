import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { hbs } from 'ember-cli-htmlbars';

import { render, waitFor, fillIn, click, triggerEvent, settled } from '@ember/test-helpers';
import { A } from '@ember/array';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

module('Integration | Component | form-fields/rich-text-with-inline-attachments', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupFroalaEditor(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	this.renderComponent = async () => {
		await render(hbs `
			<FormFields::RichTextWithInlineAttachments
				@model 				= {{this.model}}
				@field 				= {{this.field}}
				@placeholder	= {{this.field.placeholder}}
				@onUpdate			= {{this.onUpdateSpy}}
			/>
		`)
	}

	this.openPlanningFieldAndFillValue = async (assert, fieldName, value) => {
		const selector = `[data-test-id="${fieldName}"]`;

		await click(`${selector} .planning-field-empty`);
		await waitFor(`${selector} .froala-editor-container`, { timeout: 500 });
		assert.dom(`${selector} .froala-editor-container .fr-element`).exists();

		if (value) {
			await fillIn(`${selector} .froala-editor-container .fr-element`, value);
			assert.dom(`${selector} .froala-editor-container .fr-element`).hasText(value, `${fieldName} planning field has value set`);
		}
	}

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.sinon = getSinonContext();

		this.model = await this.store.createRecord('change-planning-field', { attachments: A([]) });

		this.moduleFields = this.owner.lookup('service:module-fields');
		await this.moduleFields.fetchModuleFields.perform('change');

		let changeFormFields = await this.store.peekAll('change-form-field');

		const field = await this.store.createRecord('change-form-field', changeFormFields.findBy('name', 'change_reason'));

		this.field = {
			label: field.label,
			name: field.name,
			placeHolder: field.placeHolder,
			defaultField: field.defaultField,
			fieldState: { editable: true, hidden: false, required: false, inValid: false }
		};

		this.onUpdateSpy = this.sinon.spy();
	});

	hooks.afterEach(function() {
		this.store.unloadAll('attachment');
		this.store.unloadAll('change-form-field');
		this.store.unloadAll('change-planning-field');

		this.owner.destroy('service:store');
	});

	test('Should render rich text with inline attachments', async function(assert) {
		await this.renderComponent();

		assert.dom('.rich-text-with-inline-attachments').exists('rich text with inline attachments is rendered and has default state');
	});

	test('Should be able to set value and add attachments', async function(assert) {
		await this.renderComponent();

		await this.openPlanningFieldAndFillValue(assert, this.field.name, 'Text field value');
		assert.ok(this.onUpdateSpy.calledOnce, 'on change of text update callback is called');

		// Add attachment
		await triggerEvent('input#change_reason-editor-attach-files', 'change', { files: [new Blob(['test_file.png'])] });
		await settled();

		assert.dom('.attachment-list .list-file-item').exists({count: 1}, 'Successfully uploaded attachment');
	});
});

