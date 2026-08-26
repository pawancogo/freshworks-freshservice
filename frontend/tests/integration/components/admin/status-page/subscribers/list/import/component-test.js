import { module, skip } from 'qunit';
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import { hbs } from "ember-cli-htmlbars";
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setProperties } from '@ember/object';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import IMPORT_SUBSCRIBERS from 'freshservice/tests/pages/components/admin/status-page/subscribers/import';
import sinon from "sinon";

const TEST_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	features: ["status_page"]
};

const MOCK_DATA =  {
	fileName: 'demo.csv',
	fileType: 'text/csv',
	invalidFileName: 'demo.pdf',
	invalidFileType: 'application/pdf'
}

async function renderComponent() {
	await render(hbs`
    <Admin::StatusPage::Subscribers::Import
        @toggleModal = {{this.showImportModal}}
        @statusPage = {{this.statusPageModel}}
        @toggleSubscriberImportModal = {{this.toggleSubscriberImportModal}}/>`);
}

module("Integration | Component | admin | status-page | subscribers | import", function (hooks) {

	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		let toggleSubscriberImportModalSpy = sinon.spy();
		stubCurrentAccount(TEST_ACCOUNT);
		this.store = this.owner.lookup('service:store');
		this.server.createList("status-page", 1);
		const model = await this.store.findAll('status-page');
		this.statusPageModel = model.firstObject;
		setProperties(this, {
			showImportModal: true,
            toggleSubscriberImportModal: toggleSubscriberImportModalSpy
		});

	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.owner.destroy('service:store');
	});

	skip("It should render subscriber import modal", async function (assert) {

		await renderComponent();

		assert.dom(IMPORT_SUBSCRIBERS.subscriberImportNotes);
		assert.dom(IMPORT_SUBSCRIBERS.emailNoteToImportFIle).containsText(this.intl.t('fs.status_page.subscribers.subscriber_import.field_name'), 'Import subscriber file instructions are visible');
		assert.dom('[data-test-id="subscriber-import-notes"] li:nth-child(3) a').hasAttribute('href', 'https://assets.status.freshservice.com/api/public/status/downloads/subscribers-sample')

	});


	skip("Adding and removing attachments works as expected", async function (assert) {
		await renderComponent();

		const fileName = MOCK_DATA.fileName;
		const fileType = MOCK_DATA.fileType;

		await IMPORT_SUBSCRIBERS.addAttachment({ files: [new File([fileName], fileName, { type: fileType })] })
		assert.ok(IMPORT_SUBSCRIBERS.attachmentsCount, 1, 'Attachment added');
		await IMPORT_SUBSCRIBERS.deleteAttachedFile();
		await IMPORT_SUBSCRIBERS.importSubscriberList();
		assert.dom(IMPORT_SUBSCRIBERS.isInvalidFile).containsText("This field can't be blank", 'Error shown for invalid file type');
	});

	skip("Adding Invalid attachment works as expected", async function (assert) {

		await renderComponent();

		const fileName = MOCK_DATA.invalidFileName;
		const fileType = MOCK_DATA.invalidFileType;

		await IMPORT_SUBSCRIBERS.addAttachment({ files: [new File([fileName], fileName, { type: fileType })] })
		assert.dom(IMPORT_SUBSCRIBERS.isInvalidFile).containsText(this.intl.t('fs.status_page.subscribers.subscriber_import.upload_csv'),'Error shown for invalid file type');
		assert.ok(IMPORT_SUBSCRIBERS.attachmentsCount, 0, 'No attachment Added');


	});

	skip("it should attach and upload a csv file", async function (assert) {
		let successToastrSpy = spyFlashMessage('success');

		await renderComponent();

		const fileName = MOCK_DATA.fileName;
		const fileType = MOCK_DATA.fileType;

		await IMPORT_SUBSCRIBERS.addAttachment({ files: [new File([fileName], fileName, { type: fileType })] })
		assert.ok(IMPORT_SUBSCRIBERS.attachmentsCount, 1, 'Attachment Added');

		await IMPORT_SUBSCRIBERS.importSubscriberList();

		assert.ok(
			await successToastrSpy.calledWithExactly(
				this.intl.t('fs.status_page.subscribers.subscriber_import.import_in_progress')
			)
		);

	});

	skip("it should show errors for invalid file type, subscribers import in prgress and subscribers limit reached", async function (assert) {
		let infoToastrSpy = spyFlashMessage('info');
		let dangerToastrSpy = spyFlashMessage('danger');
		this.server.internalServerError = true;

		await renderComponent();

		const fileName = MOCK_DATA.fileName;
		const fileType = MOCK_DATA.fileType;

		await IMPORT_SUBSCRIBERS.addAttachment({ files: [new File([fileName], fileName, { type: fileType })] })
		assert.ok(IMPORT_SUBSCRIBERS.attachmentsCount, 1, 'Attachment Added');

		await IMPORT_SUBSCRIBERS.importSubscriberList();

		assert.ok(
			await infoToastrSpy.calledWithExactly(
				this.intl.t('fs.status_page.subscribers.subscriber_import.import_in_progress')
			)
		);

		assert.true(this.toggleSubscriberImportModal.calledOnce);

		this.server.internalServerError = false;
		this.server.invalidFileType = true;

		await renderComponent();

		await IMPORT_SUBSCRIBERS.addAttachment({ files: [new File([fileName], fileName, { type: fileType })] })
		assert.ok(IMPORT_SUBSCRIBERS.attachmentsCount, 1, 'Attachment Added');

		await IMPORT_SUBSCRIBERS.importSubscriberList();

		assert.ok(
			await dangerToastrSpy.calledWithExactly(
				this.intl.t('fs.status_page.subscribers.subscriber_import.upload_csv')
			)
		);

		this.server.invalidFileType = false;
		this.server.limitReached = true;

		await renderComponent();

		await IMPORT_SUBSCRIBERS.addAttachment({ files: [new File([fileName], fileName, { type: fileType })] })
		assert.ok(IMPORT_SUBSCRIBERS.attachmentsCount, 1, 'Attachment Added');

		await IMPORT_SUBSCRIBERS.importSubscriberList();

		assert.ok(
			await dangerToastrSpy.calledWithExactly(
				this.intl.t('fs.status_page.subscribers.subscriber_import.reached_limit_msg')
			)
		);

		await IMPORT_SUBSCRIBERS.cancelSubscriberImport();
	});

	skip("It should cancel the subscriber import modal", async function (assert) {
		await renderComponent();
		assert.dom('[data-test-field-name="subscribersAttachement"]').exists();
		await IMPORT_SUBSCRIBERS.cancelSubscriberImport();
		assert.dom('[data-test-field-name="subscribersAttachement"]').doesNotExist();
	});

})
