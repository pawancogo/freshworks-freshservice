import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render, settled, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import ClientImageField from 'freshservice/tests/pages/components/module-clients/client-image-field';
import { createImageBlob } from 'freshservice/tests/pages/components/utils/other-utils';
import { triggerEvent } from '@ember/test-helpers';

module(
	'Integration | Component | module-clients/new/image-field',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupFroalaEditor(hooks);
		setupTranslations(hooks);

		async function wait(timeout = 500) {
			return new Promise((resolve) => {
			  setTimeout(resolve, timeout);
			});
		}

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.client = this.store.createRecord('workspace', {
				id: '1',
				name: 'Test Client',
				workspaceLogo: null,
			});

			this.setWorkspaceLogoData = (model, property, imageData) => {
				set(model, property, imageData);
			};

			set(this, 'validImageTypes', ['image/jpeg', 'image/png']);
		});

		test('it renders and allows upload and cancel', async function (assert) {
			await render(hbs`<ModuleClients::New::ImageField
                @model={{this.client}}
				@propertyName="workspaceLogo"
                @update={{this.setWorkspaceLogoData}}
                @validImageTypes={{this.validImageTypes}}
            />`);

			assert.true(
				ClientImageField.isImageUploadPromptVisible,
				'Image upload prompt is visible'
			);

			// adding image triggers the modal
			const image = await createImageBlob(100, 100);
			await ClientImageField.touchClientImage(image, 'image/png');
            await settled();
			await waitFor('.client-image-upload-modal', { timeout: 10000 });

			assert.true(
				ClientImageField.isImageCropVisible,
				'Image crop modal is visible'
			);
			assert.equal(
				ClientImageField.headerText,
				this.intl.t('fs.clients.image_field.modal.title'),
				'Image crop modal has correct title'
			);

			// cancel action will close the modal
			await ClientImageField.cancelAction();

			assert.false(
				ClientImageField.isImageCropVisible,
				'Image crop modal is not visible'
			);

			// reopen the modal and submit
			await ClientImageField.touchClientImage(image, 'image/png');
			await waitFor('.client-image-upload-modal', { timeout: 5000 });
			assert.true(
				ClientImageField.isImageCropVisible,
				'Image crop modal is visible'
			);
			await settled();
			await wait();
			await ClientImageField.submitAction();
			await settled();
		});

		test('it allows delete action', async function (assert) {
			// Set up client with an existing image using the proper structure
			const imageDataUrl = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
			set(this.client, 'workspaceLogo', {
				content: imageDataUrl,
				content_content_type: 'image/png',
				content_file_name: 'test-image.png',
				content_file_size: 100,
				content_updated_at: Date.now() / 1000
			});

			await render(hbs`<ModuleClients::New::ImageField
                @model={{this.client}}
				@propertyName="workspaceLogo"
                @update={{this.setWorkspaceLogoData}}
                @validImageTypes={{this.validImageTypes}}
            />`);
			await waitFor('#client-img', { timeout: 5000 });

			assert.true(ClientImageField.isImageVisible, 'Image is visible');

			// delete action
			await ClientImageField.clickDelete();
			assert.false(ClientImageField.isImageVisible, 'Image is not visible');
			assert.true(
				ClientImageField.isImageUploadPromptVisible,
				'Image upload prompt is visible'
			);
		});

		test('show error on invalid file', async function (assert) {
			await render(hbs`<ModuleClients::New::ImageField
                @model={{this.client}}
				@propertyName="workspaceLogo"
                @update={{this.setWorkspaceLogoData}}
                @validImageTypes={{this.validImageTypes}}
            />`);

			assert.true(
				ClientImageField.isImageUploadPromptVisible,
				'Image upload prompt is visible'
			);

            await triggerEvent('input#logo-uploader', 'change', { files: [new Blob([''], { type: 'text/plain' })] });
            await waitFor('.client-image-upload-modal', { timeout: 5000 });

            assert.true(ClientImageField.isImageCropVisible, 'Image crop modal is visible');
            assert.equal(ClientImageField.errorMsg, this.intl.t('fs.clients.image_field.modal.error_message'), 'Shows error message for invalid file');
		});
	}
);
