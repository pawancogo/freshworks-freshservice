import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { A } from '@ember/array';
import { set, notifyPropertyChange } from '@ember/object';
import UploadedFilePreview from 'freshservice/tests/pages/components/ui-components/uploaded-file-preview/uploaded-file-preview';

module('Integration | Component | ui-components/uploaded-file-preview', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function () {
    this.set('options', {
      onFileUpload: (file) => {
        set(file, 'failed', false);
        if(!this.attachments.includes(file)) {
          this.attachments.pushObject(file);
        }
        notifyPropertyChange(this.attachments, '[]');
      },
      onRemove: (file) => {
        this.attachments.removeObject(file);
      }
    });
  });

  test('Should show attached files with attachment info', async function (assert) {
    this.set('attachments', A([
      new File(['file content'], 'file1.png', { type: 'image/png' }),
      new File(['file content2'], 'file2.png', { type: 'image/png' })
    ]));

    await render(hbs`<UiComponents::UploadedFilePreview @files={{this.attachments}} @options={{this.options}} />`);

    assert.ok(UploadedFilePreview.isAttachmentInfoVisible, 'Attachment info is visible as expected');

    assert.ok(UploadedFilePreview.uploadedFilesText.includes(this.intl.t('fs.form.attachfile.uploaded_files')) , 'Attachment info is visible as expected');

    assert.equal(UploadedFilePreview.attachmentsCount, '2', 'Attachment count is correct');

    assert.ok(UploadedFilePreview.isRemoveAllBtnVisible, 'Remove all button is visible as expected');

    assert.equal(UploadedFilePreview.attachmentList.length, 2, 'All attachments are present in list as expected');

    assert.equal(UploadedFilePreview.attachmentList.objectAt(0).fileName, 'file1.png', 'File name is as per expectation');

    assert.ok(UploadedFilePreview.attachmentList.objectAt(0).isFileDelBtnVisible, 'File delete button is visible as expected');

  });

  test('Should show no attached files after clicking on remove all button', async function (assert) {
    this.set('attachments', A([
      new File(['file content'], 'file1.png', { type: 'image/png' }),
      new File(['file content2'], 'file2.png', { type: 'image/png' })
    ]));

    await render(hbs`<UiComponents::UploadedFilePreview @files={{this.attachments}} @options={{this.options}} />`);

    assert.equal(UploadedFilePreview.attachmentsCount, '2', 'Attachment count is 2 as expected');

    assert.equal(UploadedFilePreview.attachmentList.length, 2, 'All attachments are present in list as expected');

    await UploadedFilePreview.clickRemoveAll();

    assert.equal(UploadedFilePreview.attachmentsCount, '0', 'Attachment count is 0 after clicking on Remove all as expected');

    assert.equal(UploadedFilePreview.attachmentList.length, 0, 'No attachments are present in list as expected');

  });

  test('Should show only 1 file after deleting a file', async function (assert) {
    this.set('attachments', A([
      new File(['file content'], 'file1.png', { type: 'image/png' }),
      new File(['file content2'], 'file2.png', { type: 'image/png' })
    ]));

    await render(hbs`<UiComponents::UploadedFilePreview @files={{this.attachments}} @options={{this.options}} />`);

    assert.equal(UploadedFilePreview.attachmentsCount, '2', 'Attachment count is 2 as expected');

    assert.equal(UploadedFilePreview.attachmentList.length, 2, 'All attachments are present in list as expected');

    await UploadedFilePreview.attachmentList.objectAt(0).clickFileDeleteBtn();

    assert.equal(UploadedFilePreview.attachmentsCount, '1', 'Attachment count is 1 after deleting one file as expected');

    assert.equal(UploadedFilePreview.attachmentList.length, 1, '1 attachment is present in list as expected');

  });

  test('Should show retry option on failed file', async function (assert) {
    this.set('attachments', A([
      new File(['file content'], 'file1.png', { type: 'image/png' })
    ]));
    this.attachments.objectAt(0).failed = true;

    await render(hbs`<UiComponents::UploadedFilePreview @files={{this.attachments}} @options={{this.options}} />`);

    assert.ok(UploadedFilePreview.attachmentList.objectAt(0).isRetryBtnVisible, 'Retry button is visible on file as expected');

    assert.equal(UploadedFilePreview.attachmentsCount, '0', 'Attachment count is 0 as expected');

    await UploadedFilePreview.attachmentList.objectAt(0).clickRetryBtn();

    assert.notOk(UploadedFilePreview.attachmentList.objectAt(0).isRetryBtnVisible, 'Retry button is not visible on file as expected');

    assert.equal(UploadedFilePreview.attachmentsCount, '1', 'Attachment count is 1 as expected');

  });
});
