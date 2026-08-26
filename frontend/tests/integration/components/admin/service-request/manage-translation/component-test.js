import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import manageTranslation from 'freshservice/tests/pages/components/admin/service-request/manage-translation';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

const LANGUAGE_LIST = {
  "translated_languages": [
      {
          "code": "hr",
          "language": "croatian",
          "name": "croatian",
          "status": 3,
          "last_uploaded_on": "2024-10-03T14:57:39+05:30",
          "last_uploaded_by": { name: "test user", id: 6 }
      },
      {
          "code": "fr",
          "language": "french",
          "status": 4,
          "last_uploaded_on": "2024-10-01T17:06:21+05:30",
          "last_uploaded_by": { name: "test user", id: 6 }
      },
      {
          "code": "de",
          "language": "german"
      },
			{
				"code": "ar",
				"language": "arabic"
			}
  ],
  "base_language": {
      "code": "en"
  }
}

const  TEST_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1
}

module('Integration | Component | Service Request | Manage Translation', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function() {
		stubCurrentAccount(TEST_ACCOUNT);
		this.server.get('/api/_/service_catalog/manage-translations/languages', LANGUAGE_LIST, 200);
	})

  test('Should show the list of supported language', async function(assert) {
    await render(hbs`
						<Admin::ServiceRequest::ManageTranslation />
    			`);
		assert.equal(manageTranslation.supportedLanguageList.length,LANGUAGE_LIST.translated_languages.length, "Showing the number of supported languages")
  });

	test('Should show successful message when user download primary language file', async function(assert) {
		const infoFlash = spyFlashMessage('info');
		this.server.post('/api/_/service_catalog/manage-translations/download-master', { success: true } , 202);

		await render(hbs`
					<Admin::ServiceRequest::ManageTranslation />
				`);
		await manageTranslation.clickPrimaryLangDownloadBtn();
		assert.true(
			infoFlash.calledWith(this.intl.t('fs.service_request.manage_translation.translation_file_download_msg')), "Primary language download success response"
			)
	});

	test('Should show/hide the upload/download file modal on click of edit btn in supported lanaguage', async function(assert) {
		this.setProperties({
			selectedLanguage: LANGUAGE_LIST.translated_languages[0]
		})
		let initialLoad = true;
		this.server.get('/api/_/service_catalog/manage-translations/languages', function() {
			if(initialLoad) {
				const clonedObj = JSON.parse(JSON.stringify(LANGUAGE_LIST));
				clonedObj.translated_languages[0].status = 1;
				initialLoad = false;
				return clonedObj;
			}
			return LANGUAGE_LIST;
		}, 200);
		await render(hbs`<Admin::ServiceRequest::ManageTranslation @showUploadModal={{true}} @selectedLanguage={{this.selectedLanguage}}  />`);
		await manageTranslation.clickFirstRowEditBtn();
		assert.true(manageTranslation.isUploadFileModalVisible, "Upload/Download file modal visible");
		await manageTranslation.closeUploadModal();
		assert.false(manageTranslation.isUploadFileModalVisible, "Upload/Download file modal not visible");
	})

	test("Should show the success response on delete of file", async function(assert) {
		const successFlash = spyFlashMessage('success');
		this.server.delete('/api/_/service_catalog/manage-translations/:language', { success: true } , 202);
		await render(hbs`<Admin::ServiceRequest::ManageTranslation />`);
		await manageTranslation.clickFirstRowEditBtn();
		await manageTranslation.clickDltBtn();
		assert.true(manageTranslation.isDeleteConfirmationModalVisible, "Delete confirmation modal is visble");
		await manageTranslation.clickDltModalCancelBtn();
		assert.false(manageTranslation.isDeleteConfirmationModalVisible, "Delete confirmation modal is not visble");
		await manageTranslation.clickDltBtn();
		await manageTranslation.clickDltModalSubmitBtn();
		assert.true(successFlash.calledOnce);
	})

	test('Should show the error msg when list api fails', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		this.server.get('/api/_/service_catalog/manage-translations/languages', {}, 500);
    await render(hbs`<Admin::ServiceRequest::ManageTranslation />`);
		assert.true(dangerFlash.calledWith(this.intl.t("fs.errors.something_went_wrong")))
  });

	test('Should show the error msg when primary download language api fails', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		this.server.post('/api/_/service_catalog/manage-translations/download-master', {}, 500);
    await render(hbs`<Admin::ServiceRequest::ManageTranslation />`);
		await manageTranslation.clickPrimaryLangDownloadBtn();
		assert.true(dangerFlash.calledWith(this.intl.t("fs.errors.something_went_wrong")))
  });
});
