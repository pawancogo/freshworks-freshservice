import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import AttachFiles from 'freshservice/tests/pages/components/ui-components/attach-files/attach-files';
import { A } from '@ember/array';
import sinon from 'sinon';
import svgJar from 'freshservice/helpers/svg-jar';

const MOCK_DATA = {
	attachment: 'new attachment.png',
	unsupportedAttachment: 'unsupported.dmg',
	folder: 'folder'
};

const STUB_ACCOUNT = {
	installedApps:{
		one_drive: false
	},
	accountName: 'localhost',
	full_domain: 'localhost.freshservice-dev.com:7357',
};

const STUB_ACCOUNT_WITH_ALLOWED_ATTACHMENT_EXTENSIONS = {
	...STUB_ACCOUNT,
	allowedAttachmentExts: ['.png']
}

module('Integration | Component | ui-components/attach-files', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		this.set('attachments', A([]));
		this.set('cloudFiles', A([]));
		this.set('updateAttachments', () => { });
		this.set('onFileSelected', (selectedFiles) => {
			this.attachments.pushObjects(selectedFiles);
		});
		this.set('deleteAttachment', (targetFile) => {
			this.attachments.removeObject(targetFile);
		});
		window.mode = 'classic-ui';
	});

	test('should show attach files component with extra info', async function (assert) {
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		assert.ok(AttachFiles.hasAttachFilesContainer);
		assert.ok(AttachFiles.hasAttachFilesBtn);
		assert.ok(AttachFiles.hasExtraInfo);
	});

	test('should not show extra info if extra-info is not passed', async function (assert) {
		await render(hbs`<UiComponents::AttachFiles></UiComponents::AttachFiles>`);
		assert.notOk(AttachFiles.hasExtraInfo);
	});

	test('Should be able to attach files', async function (assert) {
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		await AttachFiles.addAttachment(MOCK_DATA.attachment);
		assert.equal(AttachFiles.attachmentsCount, 1);
	});

	test('Should be able to delete attached files', async function (assert) {
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		await AttachFiles.addAttachment(MOCK_DATA.attachment);
		assert.equal(AttachFiles.attachmentsCount, 1);
		await AttachFiles.removeAttachment.objectAt(0).deleteFile();
		assert.equal(AttachFiles.attachmentsCount, 0);
	});

	test('Show delete attachment icon if allowDelete is true', async function (assert) {
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}
			@canDelete={{true}}></UiComponents::AttachFiles>`);

		await AttachFiles.addAttachment(MOCK_DATA.attachment);
		assert.ok(AttachFiles.hasAttachmentDeleteIcon);
	});

	test('Hide delete attachment icon if allowDelete is false', async function (assert) {
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}
			@canDelete={{false}}></UiComponents::AttachFiles>`);

		await AttachFiles.addAttachment(MOCK_DATA.attachment);
		assert.notOk(AttachFiles.hasAttachmentDeleteIcon);
	});

	test('Should call onFileSelected action when file is attached', async function (assert) {
		const onFileSelectedCallbackSpy = sinon.spy();
		this.set('onFileSelected', onFileSelectedCallbackSpy);
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		await AttachFiles.addAttachment(MOCK_DATA.attachment);
		assert.true(onFileSelectedCallbackSpy.calledOnce);
	});

	test('Should call deleteAttachment action when file is deleted', async function (assert) {
		const onDeleteAttachmentCallbackSpy = sinon.spy();
		this.set('deleteAttachment', onDeleteAttachmentCallbackSpy);
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		await AttachFiles.addAttachment(MOCK_DATA.attachment);
		assert.equal(AttachFiles.attachmentsCount, 1);
		await AttachFiles.removeAttachment.objectAt(0).deleteFile();
		assert.true(onDeleteAttachmentCallbackSpy.calledOnce);
	});

	test('Should show loader icon when file is uploading', async function (assert) {
		const onFileSelectedCallbackSpy = sinon.fake(selectedFiles => {
			this.attachments.pushObjects(selectedFiles);
		});
		this.set('onFileSelected', onFileSelectedCallbackSpy);
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		await AttachFiles.addAttachment(MOCK_DATA.attachment);
		assert.ok(AttachFiles.hasLoader);
	});

	test('By default drag and drop feature should be disabled', async function (assert) {
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		assert.notOk(AttachFiles.hasDragAndDrop);
	});

	test('when allowDragAndDropis passed as true drag and drop feature should be enabled', async function (assert) {
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@allowDragAndDrop={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		assert.ok(AttachFiles.hasDragAndDrop);
	});

	test('Should be able to attach files of all types through drag and drop.', async function (assert) {
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@allowDragAndDrop={{true}}
			@enableFileTypeCheck={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		await AttachFiles.dropAttachments(MOCK_DATA.attachment);
		assert.equal(AttachFiles.attachmentsCount, 1);
	});

	test('Should be able to attach files with specific types of extensions through drag and drop', async function (assert) {
		stubCurrentAccount(STUB_ACCOUNT_WITH_ALLOWED_ATTACHMENT_EXTENSIONS);
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@enableFileTypeCheck={{true}}
			@allowDragAndDrop={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		await AttachFiles.dropAttachments(MOCK_DATA.attachment);
		assert.equal(AttachFiles.attachmentsCount, 1);
	});

	test('Should not be able to attach unsupported file types through drag and drop', async function (assert) {
		stubCurrentAccount(STUB_ACCOUNT_WITH_ALLOWED_ATTACHMENT_EXTENSIONS);
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@allowDragAndDrop={{true}}
			@enableFileTypeCheck={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		await AttachFiles.dropAttachments(MOCK_DATA.unsupportedAttachment);
		assert.equal(AttachFiles.attachmentsCount, 0);
		assert.ok(AttachFiles.hasUnsupportedDataWarningModal);
		assert.equal(AttachFiles.unsupportedDataWarningModalText, this.intl.t("fs.form.attachfile.drop_un_supported_files_warning"));
	});

	test('Should not be able to attach folders through drag and drop', async function (assert) {
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@allowDragAndDrop={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		await AttachFiles.dropAttachments(MOCK_DATA.folder, '');
		assert.equal(AttachFiles.attachmentsCount, 0);
		assert.equal(AttachFiles.unsupportedDataWarningModalText, this.intl.t("fs.form.attachfile.drop_folder_warning"));
	});

	test('Should be able to close modal when click on OK', async function (assert) {
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@allowDragAndDrop={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		await AttachFiles.dropAttachments(MOCK_DATA.folder, '');
		assert.ok(AttachFiles.hasUnsupportedDataWarningModal);
		await AttachFiles.closeUnsupportedDataWarningModal();
		assert.notOk(AttachFiles.hasUnsupportedDataWarningModal);
	});

	test('When ever files are present, drop zone should be hidden', async function (assert) {
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@allowDragAndDrop={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		assert.notOk(AttachFiles.isDragAndDropZoneHidden);
		await AttachFiles.dropAttachments(MOCK_DATA.attachment);
		assert.equal(AttachFiles.attachmentsCount, 1);
		assert.ok(AttachFiles.isDragAndDropZoneHidden);
	});

	test('When drag over drop zone we should show drop zone even though its hidden if allowDragAndDrop is true', async function (assert) {
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@allowDragAndDrop={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		// When file list is empty we will show the drop zone
		assert.notOk(AttachFiles.isDragAndDropZoneHidden);

		await AttachFiles.dropAttachments(MOCK_DATA.attachment);
		assert.equal(AttachFiles.attachmentsCount, 1);
		// When file list is not empty we will hide the drop zone
		assert.ok(AttachFiles.isDragAndDropZoneHidden);

		await AttachFiles.dragOver(MOCK_DATA.attachment);
		// When drag over we will show the drop zone irrespective of file list length
		assert.notOk(AttachFiles.isDragAndDropZoneHidden);
	});

	test('When user enters drop zone we should show drop zone even though its hidden if allowDragAndDrop is true', async function (assert) {
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@allowDragAndDrop={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		// When file list is empty we will show the drop zone
		assert.notOk(AttachFiles.isDragAndDropZoneHidden);

		await AttachFiles.dropAttachments(MOCK_DATA.attachment);
		assert.equal(AttachFiles.attachmentsCount, 1);
		// When file list is not empty we will hide the drop zone
		assert.ok(AttachFiles.isDragAndDropZoneHidden);

		await AttachFiles.dragEnter(MOCK_DATA.attachment);
		// When drag over we will show the drop zone irrespective of file list length
		assert.notOk(AttachFiles.isDragAndDropZoneHidden);
	});

	test('When user leaves the drop zone during drag over we will hide the drop zone if file list is not empty and allowDragAndDrop is true', async function (assert) {
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@allowDragAndDrop={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		// When file list is empty we will show the drop zone
		assert.notOk(AttachFiles.isDragAndDropZoneHidden);

		await AttachFiles.dropAttachments(MOCK_DATA.attachment);
		assert.equal(AttachFiles.attachmentsCount, 1);
		// When file list is not empty we will hide the drop zone
		assert.ok(AttachFiles.isDragAndDropZoneHidden);

		await AttachFiles.dragOver(MOCK_DATA.attachment);
		// When drag over we will show the drop zone irrespective of file list length
		assert.notOk(AttachFiles.isDragAndDropZoneHidden);

		await AttachFiles.dragLeave();
		assert.ok(AttachFiles.isDragAndDropZoneHidden);
	});

	test('Should call onFileSelected action when file is attached through drag and drop', async function (assert) {
		const onFileSelectedCallbackSpy = sinon.spy();
		this.set('onFileSelected', onFileSelectedCallbackSpy);
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@allowDragAndDrop={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);

		await AttachFiles.dropAttachments(MOCK_DATA.attachment);
		assert.true(onFileSelectedCallbackSpy.calledOnce);
	});

	test('Should be able to get response from OneDrive picker', async function (assert) {
		this.currentAccount = this.owner.lookup('service:current-account');
		this.flashMessages = this.owner.lookup('service:flashMessages');
		this.flashMessages.danger = sinon.spy();
		window.OneDrive = window.OneDrive || {};
    window.OneDrive.open = (options) => {
			const mockFiles = { 'value': [
				{ id: '123', name: 'mock-file.txt', webUrl: 'https://onedrive.com/mock-file.txt' },
			]};
      options.success(mockFiles);
    };
		stubCurrentAccount(STUB_ACCOUNT);
		this.currentAccount.installedApps.one_drive = {
			'client_id': 'b933b2cd-89b8-475c-8adb-94e136caa8a8'
		};
		const component = this.owner.factoryFor('component:ui-components/attach-files').create();
		component.launchOneDrivePicker();
		window.OneDrive.open = (options) => {
      options.error();
    };
		component.launchOneDrivePicker();
		assert.ok(this.flashMessages.danger.calledOnce, 'Error message is shown file attachment fails');
	});

	test('Should be able open OneDrive picker', async function (assert) {
		this.currentAccount = this.owner.lookup('service:current-account');
		window.OneDrive = {
		  open: () => {
				console.log("Picker launched")
			}
		};
		stubCurrentAccount(STUB_ACCOUNT);
		this.currentAccount.installedApps.one_drive = {
			'client_id': 'b933b2cd-89b8-475c-8adb-94e136caa8a8'
		};
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}></UiComponents::AttachFiles>`);
		assert.ok(AttachFiles.hasAttachFilesContainer);
		await AttachFiles.openAttachOptionsList();
		await AttachFiles.openOneDrivePicker();
	});

	test('Should correctly determine modern UI mode', async function (assert) {
		this.set('attachments', []);
	
		// Classic UI mode
		window.mode = 'classic-ui';
	
		await render(hbs`
			<UiComponents::AttachFiles
				@attachments={{this.attachments}}
			/>
		`);
	
		let component = this.owner.lookup('component:ui-components/attach-files');
		assert.false(
			component.isModernUI,
			'Should detect classic UI mode as non-modern'
		);
	
		// Modern UI mode
		window.mode = 'modern-ui';
		component.notifyPropertyChange('isModernUI');
	
		assert.true(
			component.isModernUI,
			'Should detect modern UI mode'
		);
	
		// Reset
		window.mode = 'classic-ui';
	});

	test('Should not allow to attach non allowed files and show custom file type error', async function (assert) {
		this.set('allowedAttachmentExts', ['.docx', '.pdf']);
		await render(hbs`<UiComponents::AttachFiles
			data-test-id="attach-files"
			@extraInfo={{true}}
			@allowedAttachmentExts={{this.allowedAttachmentExts}}
			@showCustomFileTypeError={{true}}
			@attachments={{this.attachments}}
			@cloudFiles={{this.cloudFiles}}
			@onUpdate={{this.updateAttachments}}
			@onFileSelected={{this.onFileSelected}}
			@deleteAttachment={{this.deleteAttachment}}/>`);

		await AttachFiles.addAttachment(MOCK_DATA.attachment);
		assert.ok(AttachFiles.isCustomInvalidAttachmentErrorVisible);
	});
	

});
