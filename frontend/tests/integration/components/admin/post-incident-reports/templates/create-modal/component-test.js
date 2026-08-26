import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { set } from '@ember/object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { createFile } from 'freshservice/tests/lib/utils';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { t, setupIntl } from 'ember-intl/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import createModal from 'freshservice/tests/pages/components/admin/post-incident-report/templates/create-modal';

const TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8,
};

module(
	'Integration | Component | Admin | post-incident-report/templates/create-modal',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupIntl(hooks);

		async function renderComponent() {
			return render(hbs`<Admin::PostIncidentReports::Templates::CreateModal @showModal={{true}}/>`);
		}

		hooks.beforeEach(async function () {
			stubCurrentAccount(TEST_ACCOUNT);

			this.store = this.owner.lookup('service:store');
			this.router = this.owner.lookup('service:router');
      this.pirTemplateService = this.owner.lookup('service:post-incident-report-templates');
			set(this, 'sinon', getSinonContext());
		});

		test('it renders and closing the modal', async function (assert) {
			await renderComponent();
			assert.ok(createModal.isVisible, 'Component is visible');

      await settled();

      await createModal.header.closeBtn.click();
      assert.notOk(createModal.isVisible, 'Component is not visible after clicking on close button');
		});

    test('should be able to go to new pir template page after selecting create from scratch option', async function (assert) {
      const templateName = 'Template1';
      this.sinon.stub(this.router, 'transitionTo');
			await renderComponent();

      await createModal.body.form.templateTitle.input.fillIn(templateName);

      await createModal.body.form.createFromScratchOption.click();

      await createModal.footer.continue.click();

      assert.equal(this.pirTemplateService.templateTitle, templateName, `Template name "${templateName}" has been stored in session storage for accessing in new page`);

      assert.ok(this.router.transitionTo.calledWithExactly('admin.post-incident-reports.templates.new'), 'Navigated to PIR Template New page after clicking continue');
		});

    test('should be able to go to new pir template page after selecting upload a template by attaching a docx file', async function (assert) {
      const fileName = 'sample1';
      let file = createFile(fileName, 2*1024, 'docx');

      this.sinon.stub(this.router, 'transitionTo');
			await renderComponent();

      await createModal.body.form.templateTitle.input.fillIn('Template1');

      await createModal.body.form.uploadTemplateOption.click();

      await createModal.body.form.attachFileContainer.trigger({files: [file]});

      assert.equal(createModal.body.form.attachFileContainer.list.items.length, 1, 'One file got attached');
      assert.equal(createModal.body.form.attachFileContainer.list.items.objectAt(0).name.text, 'sample1', 'File name with sample1.docx got attached');

      await createModal.footer.continue.click();
      
      assert.ok(this.router.transitionTo.calledWithExactly('admin.post-incident-reports.templates.new'), 'Navigated to PIR Template New page after clicking continue after attaching the file');
		});

    test('should show validation error for file section if its empty and if we delete uploaded file when upload custom option is selected', async function (assert) {
      const fileName = 'sample1';
      let file = createFile(fileName, 2*1024, 'docx');
      this.sinon.stub(this.router, 'transitionTo');
			await renderComponent();

      // Clicking on continue without filling title and attachment (upload template option)
      await createModal.footer.continue.click();
      
      assert.equal(createModal.body.form.templateTitle.error.text, "This field can't be blank" ,'Title field validation error message shown');
      assert.equal(createModal.body.form.attachFileContainer.error.text, t('fs.validation.attachment_required'), 'Attachment is required as the option upload template is selected');
      assert.notOk(this.router.transitionTo.calledWithExactly('admin.post-incident-reports.templates.new'), 'Does not goes to the new page as the form has validation errors');

      await createModal.body.form.templateTitle.input.fillIn('Template1');

      await createModal.body.form.uploadTemplateOption.click();

      await createModal.body.form.attachFileContainer.trigger({files: [file]});

      assert.equal(createModal.body.form.attachFileContainer.list.items.length, 1, 'One file got attached');

      await createModal.body.form.attachFileContainer.list.items.objectAt(0).deleteFile.click();

      // Clicking on continue after deleting the attached file (upload template option)
      await createModal.footer.continue.click();
      
      assert.equal(createModal.body.form.attachFileContainer.error.text, t('fs.validation.attachment_required'), 'Attachment is required as the option upload template is selected');
      assert.notOk(this.router.transitionTo.calledWithExactly('admin.post-incident-reports.templates.new'), 'Does not goes to the new page as the form has validation errors');

      await createModal.body.form.createFromScratchOption.click();

      // Clicking on continue without attaching file (create from scratch option)
      await createModal.footer.continue.click();

      assert.ok(this.router.transitionTo.calledWithExactly('admin.post-incident-reports.templates.new'), 'Navigated to PIR Template New page after selecting create from sratch option');

		});
	}
);
