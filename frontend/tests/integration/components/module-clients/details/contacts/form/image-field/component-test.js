import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render, settled, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import ContactImageField from 'freshservice/tests/pages/components/module-clients/contact-image-field';
import { createImageBlob } from 'freshservice/tests/pages/components/utils/other-utils';
import { triggerEvent } from '@ember/test-helpers';

module(
	'Integration | Component | module-clients | details | contacts | form | image-field',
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
			this.contact = this.store.createRecord('requester');

			this.setWorkspaceLogoData = (model, property, imageData) => {
				set(model, property, imageData);
			};

			set(this, 'validImageTypes', ['image/jpeg', 'image/png']);
		});

		test('it renders and allows basic actions', async function (assert) {
			await render(hbs`<ModuleClients::Details::Contacts::ImageField
										@model={{this.contact}}
										@propertyName="avatarData"
										@update={{this.setWorkspaceLogoData}}
										@validImageTypes={{this.validImageTypes}}
									/>`);

			assert.true(
				ContactImageField.isUploadBtnPresent,
				'Image upload prompt is visible'
			);

			// adding image triggers the modal
			const image = await createImageBlob(100, 100);
			await ContactImageField.touchContactImage(image, 'image/png');
			await settled();
			await waitFor('.contact-image-upload-modal', { timeout: 10000 });

			assert.true(
				ContactImageField.isImageCropContainerVisible,
				'Image crop modal is visible'
			);
			assert.equal(
				ContactImageField.imageCropModalHeaderText,
				this.intl.t('fs.common.image_crop.modal.upload_picture'),
				'Image crop modal has correct title'
			);

			// cancel action will close the modal
			await ContactImageField.cancelAction();

			assert.false(
				ContactImageField.isImageCropContainerVisible,
				'Image crop modal is not visible'
			);

			// reopen the modal
			await ContactImageField.touchContactImage(image, 'image/png');
			await waitFor('.contact-image-upload-modal', { timeout: 5000 });
			assert.true(
				ContactImageField.isImageCropContainerVisible,
				'Image crop modal is visible'
			);
			await settled();
			await wait();
			await ContactImageField.submitAction();
			await wait(5000);
			await settled();
			
			assert.true(ContactImageField.isImageVisible, 'Image is visible');

			// delete action
			assert.true(
				ContactImageField.isDeleteBtnPresent,
				'Image upload prompt is visible'
			);
			
			assert.equal(
				ContactImageField.uploadBtnText,
				this.intl.t('fs.common.change')
			);
			
			await ContactImageField.clickRemoveBtn();
			assert.equal(
				ContactImageField.uploadBtnText,
				this.intl.t('fs.common.upload')
			);
			assert.true(
				ContactImageField.isUploadBtnPresent,
				'Image upload prompt is visible'
			);
		});

		test('show error on invalid file', async function (assert) {
			await render(hbs`<ModuleClients::Details::Contacts::ImageField
								@model={{this.contact}}
								@propertyName="avatarData"
								@update={{this.setWorkspaceLogoData}}
								@validImageTypes={{this.validImageTypes}}
						/>`);

			assert.true(
				ContactImageField.isUploadBtnPresent,
				'Image upload prompt is visible'
			);

			await triggerEvent('input#logo-uploader', 'change', {
				files: [new Blob([''], { type: 'text/plain' })],
			});
			await waitFor('.contact-image-upload-modal', { timeout: 5000 });

			assert.true(
				ContactImageField.isImageCropContainerVisible,
				'Image crop modal is visible'
			);
			assert.equal(
				ContactImageField.errorMsg,
				this.intl.t('fs.clients.image_field.modal.error_message'),
				'Shows error message for invalid file'
			);
		});
	}
);
