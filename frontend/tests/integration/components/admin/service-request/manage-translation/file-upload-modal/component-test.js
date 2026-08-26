import { module, skip, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import manageTranslation from 'freshservice/tests/pages/components/admin/service-request/manage-translation';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import sinon from "sinon";
import faker from "faker";
import moment from 'moment';

const SELECTED_LANGUAGE = {
	code: 'hr',
	language: 'croatian',
	name: 'croatian',
	status: 4,
	last_uploaded_on: '2024-10-03T14:57:39+05:30',
	last_uploaded_by: { name: 'test user', id: 6 },
};

module('Integration | Component | Service Request | Manage Translation | File Upload Modal', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function() {
		this.setProperties({
			selectedLanguage: SELECTED_LANGUAGE,
			closeUploadModal: sinon.spy(),
			fetchLanguageList: { perform: sinon.spy() }
		});
		this.server.post('/api/_/service_catalog/manage-translations/:language/download', { success: true } , 202);
		this.server.post('/api/_/attachments', (schema, request) => {
			let attachmentData = JSON.parse(request.requestBody);
			attachmentData.id = faker.random.number();
			return attachmentData;
		});
		this.server.delete('/api/_/attachments/:id', {}, 204);
	})

	test('Should show warning and options to download for the outdated supported language file in the modal', async function(assert) {
		this.setProperties({
			selectedLanguage: { ...SELECTED_LANGUAGE, status: 3 }
		});
		const infoFlash = spyFlashMessage('info');
		await render(hbs`<Admin::ServiceRequest::ManageTranslation::FileUploadModal
											@showUploadModal={{true}}
											@selectedLanguage={{this.selectedLanguage}}
											@closeUploadModal={{this.closeUploadModal}}
											@fetchLanguageList={{this.fetchLanguageList}}
										 />`);
		// Showing warning message for outdated file in Upload/Download Modal
		assert.true(manageTranslation.isFileOutDatedWarningVisible,"File updated warning visible");
		await manageTranslation.clickDownloadBtn();
		// handle cancel scenario
		assert.true(manageTranslation.isDownloadOptionModalVisible, "File download modal visible");
		await manageTranslation.clickDownloadOptionModalCancelBtn();
		assert.false(manageTranslation.isDownloadOptionModalVisible, "File download modal is not visible");
		await manageTranslation.clickDownloadBtn();
		await manageTranslation.clickModalDownloadBtn();
		assert.true(
			infoFlash.calledWith(this.intl.t('fs.service_request.manage_translation.translation_file_download_msg')), "Supported language download success response"
			)
	});

	test("Should download the file for already uploaded file", async function(assert) {
		const infoFlash = spyFlashMessage('info');
		await render(hbs`<Admin::ServiceRequest::ManageTranslation::FileUploadModal
											@showUploadModal={{true}}
											@selectedLanguage={{this.selectedLanguage}}
											@closeUploadModal={{this.closeUploadModal}}
											@fetchLanguageList={{this.fetchLanguageList}}
										/>`);
		await manageTranslation.clickDownloadBtn();
		assert.true(
			infoFlash.calledWith(this.intl.t('fs.service_request.manage_translation.translation_file_download_msg')), "Supported language download success response"
		)
	});

	test("Should show the success response for upload file", async function(assert) {
		this.server.post('/api/_/service_catalog/manage-translations/:language/upload', {} , 201);
		const infoFlash = spyFlashMessage('info');
		await render(hbs`<Admin::ServiceRequest::ManageTranslation::FileUploadModal
											@showUploadModal={{true}}
											@selectedLanguage={{this.selectedLanguage}}
											@closeUploadModal={{this.closeUploadModal}}
											@fetchLanguageList={{this.fetchLanguageList}}
											/>`);
		await manageTranslation.addAttachment('new_attachment_1.yml');
		assert.true(manageTranslation.isAttachmentFileListVisible, "Attachment list is visible");
		assert.equal(manageTranslation.attachmentFileList.length, 1);
		await manageTranslation.deleteAttachment();
		assert.equal(manageTranslation.attachmentFileList.length, 0);
		await manageTranslation.addAttachment('new_attachment_1.yml');

		await manageTranslation.cancelUploadFile();
		assert.false(manageTranslation.isAttachmentFileListVisible, "Attachment list is not visible");

		await manageTranslation.addAttachment('new_attachment_1.yml');
		await manageTranslation.uploadFile();
		assert.true(infoFlash.calledOnce);
	})

	test('Should not show the upload btn when upload status is in progress', async function(assert) {
		this.setProperties({
			selectedLanguage: {
				code: 'hr',
				language: 'croatian',
				name: 'croatian',
				status: 1,
				last_uploaded_on: '2024-10-03T14:57:39+05:30',
				last_uploaded_by: { name: 'test user', id: 6 },
			},
			lastRefreshed: moment()
		})
		await render(hbs`<Admin::ServiceRequest::ManageTranslation::FileUploadModal
											@showUploadModal={{true}}
											@selectedLanguage={{this.selectedLanguage}}
											@closeUploadModal={{this.closeUploadModal}}
											@fetchLanguageList={{this.fetchLanguageList}}
											@lastRefreshed={{this.lastRefreshed}}
										/>`);
		assert.false(manageTranslation.isUploadFileSectionVisible, "Upload section is not visible");
	})


	test("Should show error when download API fails", async function(assert) {
		this.server.post('/api/_/service_catalog/manage-translations/:language/download', {} , 500);
		const dangerFlash = spyFlashMessage('danger');
		await render(hbs`<Admin::ServiceRequest::ManageTranslation::FileUploadModal
											@showUploadModal={{true}}
											@selectedLanguage={{this.selectedLanguage}}
											@closeUploadModal={{this.closeUploadModal}}
											@fetchLanguageList={{this.fetchLanguageList}}
											/>`);
		await manageTranslation.clickDownloadBtn();
		assert.true(dangerFlash.calledWith(this.intl.t("fs.errors.something_went_wrong")))
	});

	test("Should show error when delete API fails", async function(assert) {
		this.server.delete('/api/_/service_catalog/manage-translations/:language', {} , 500);
		const dangerFlash = spyFlashMessage('danger');
		await render(hbs`<Admin::ServiceRequest::ManageTranslation::FileUploadModal
											@showUploadModal={{true}}
											@selectedLanguage={{this.selectedLanguage}}
											@closeUploadModal={{this.closeUploadModal}}
											@fetchLanguageList={{this.fetchLanguageList}}
											/>`);
		await manageTranslation.clickDltBtn();
		await manageTranslation.clickDltModalSubmitBtn();
		assert.true(dangerFlash.calledWith(this.intl.t("fs.errors.something_went_wrong")))
	})

	skip("Should show error when upload API fails", async function(assert) {
		this.server.post('/api/_/service_catalog/manage-translations/:language/upload', {} , 500);
		const dangerFlash = spyFlashMessage('danger');
		await render(hbs`<Admin::ServiceRequest::ManageTranslation::FileUploadModal
											@showUploadModal={{true}}
											@selectedLanguage={{this.selectedLanguage}}
											@closeUploadModal={{this.closeUploadModal}}
											@fetchLanguageList={{this.fetchLanguageList}}
											/>`);
		await manageTranslation.addAttachment('new_attachment_1.yml');
		await manageTranslation.uploadFile();
		assert.true(dangerFlash.calledWith(this.intl.t("fs.errors.something_went_wrong")))
	})
})
