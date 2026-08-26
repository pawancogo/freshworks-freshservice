import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import workspace from 'freshservice/utils/workspace';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { t, setupIntl } from 'ember-intl/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import pirTemplate from 'freshservice/tests/pages/components/admin/post-incident-report/templates/form';

const TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8,
};

async function setUpData(isNew = true) {
	if (isNew) {
		this.pirTemplate = this.store.createRecord(
			'post-incident-report-template',
			{
				title: this.pirTemplateService.templateTitle,
			}
		);
	} else {
		let mirageRecord = this.server.create('post-incident-report-template', {
			title: 'Test Template Title',
		});
		this.pirTemplate = await this.store.findRecord(
			'post-incident-report-template',
			mirageRecord.id
		);
	}
}

module(
	'Integration | Component | Admin | post-incident-report/templates/form',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupIntl(hooks);

		hooks.beforeEach(async function () {
			stubCurrentAccount(TEST_ACCOUNT);

			this.store = this.owner.lookup('service:store');
			this.router = this.owner.lookup('service:router');
			this.sinon = getSinonContext();
			this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8');
			this.pirTemplateService = this.owner.lookup(
				'service:post-incident-report-templates'
			);
			this.moduleFieldsService = this.owner.lookup('service:module-fields');
			this.pirTemplateRtsService = this.owner.lookup(
				'service:sockets.pir-template-rts'
			);
			await this.store.findAll('workspace');
			this.pirTemplateService.templateTitle = 'Test Template Title';
			this.pirTemplateService.templateType = { create: false, upload: false };
			await setUpData.call(this);
			await this.moduleFieldsService.fetchModuleFields.perform(
				'ticket',
				null,
				TEST_ACCOUNT.currentWorkspaceId
			);

			this.subscribeChannel = function (message) {
				this.pirTemplateRtsService.subscribeChannel = (callback) => {
					callback(message);
				};
			};
		});

		async function renderComponent() {
			return render(hbs`<Admin::PostIncidentReports::Templates::Form
	@model={{this.pirTemplate}}
	@isUploadedTemplate={{false}}
/>
`);
		}

		test('it should render PIR template', async function (assert) {
			await renderComponent();
			// Assert
			assert.ok(
				pirTemplate.templateContainer.isVisible,
				'Post Incident Report Template container is visible'
			);
			assert.ok(
				pirTemplate.templateContainer.pageSubheader.isVisible,
				'Page header is visible'
			);
			assert.equal(
				pirTemplate.templateContainer.pageSubheader.title.text,
				this.pirTemplate.title,
				'Page header title is correct'
			);
			assert.ok(
				pirTemplate.templateContainer.pageSubheader.editorToolbar.isVisible,
				'Editor toolbar is visible'
			);
			assert.ok(
				pirTemplate.templateContainer.pageSubheader.editorToolbar
					.insertPlaceholder.isVisible,
				'Insert placeholder is visible'
			);
			assert.ok(
				pirTemplate.templateContainer.editorContainer.isVisible,
				'Editor container is visible'
			);
			assert.ok(
				pirTemplate.templateContainer.editorContainer.form.isVisible,
				'Form is visible'
			);
			assert.ok(
				pirTemplate.templateContainer.footer.isVisible,
				'Footer is visible'
			);
			assert.ok(
				pirTemplate.templateContainer.footer.save.isVisible,
				'Save button is visible'
			);
			assert.ok(
				pirTemplate.templateContainer.footer.cancel.isVisible,
				'Cancel button is visible'
			);
		});

		test('it should validate validations on click of save', async function (assert) {
			await renderComponent();
			await pirTemplate.templateContainer.footer.save.click();
			// Assert
			assert.equal(
				pirTemplate.templateContainer.editorContainer.form.templateContentError
					.text,
				"This field can't be blank",
				"Content of the editor can't be blank"
			);
		});

		test('it should save PIR template', async function (assert) {
			const successToaster = spyFlashMessage('success');
			const EXPECTED_TOASTER_MSG = t(
				'fs.post_incident_report.templates.form.save_success',
				{
					templateTitle: this.pirTemplate.title,
				}
			);
			this.sinon.stub(this.router, 'transitionTo');
			await renderComponent();
			await pirTemplate.fillInEditor('<div>Test Content</div>');

			// Assert
			await pirTemplate.templateContainer.footer.save.click();
			// Assert
			assert.ok(
				successToaster.calledOnceWithExactly(EXPECTED_TOASTER_MSG),
				'PIR template created successfully'
			);
		});

		test('should throw internal server error', async function (assert) {
			let dangerFlashSpy = spyFlashMessage('danger');
			this.server.internalError = true;
			await renderComponent();
			await pirTemplate.fillInEditor('<div>Test Content</div>');

			await pirTemplate.templateContainer.footer.save.click();
			// Assert
			assert.ok(
				await dangerFlashSpy.calledWithExactly(
					t('fs.errors.something_went_wrong')
				),
				'Throw internal server error'
			);
		});

		test('should throw duplicate value error', async function (assert) {
			let dangerFlashSpy = spyFlashMessage('danger');
			this.server.duplicateError = true;
			await renderComponent();

			await pirTemplate.fillInEditor('<div>Test Content</div>');

			await pirTemplate.templateContainer.footer.save.click();
			// Assert
			assert.ok(
				await dangerFlashSpy.calledWithExactly(
					t('fs.post_incident_report.templates.errors.duplicate_value')
				),
				'Throw duplicate value error'
			);
		});

		test('should upload the template content and save', async function (assert) {
			this.subscribeChannel.bind(this)({
				success: true,
				message: '/output-to-s3-path'
			});
			const successToaster = spyFlashMessage('success');
			const EXPECTED_TOASTER_MSG = t(
				'fs.post_incident_report.templates.form.save_success',
				{
					templateTitle: this.pirTemplate.title,
				}
			);
			this.sinon.stub(this.router, 'transitionTo');
			await render(hbs`<Admin::PostIncidentReports::Templates::Form
				@model={{this.pirTemplate}}
				@isUploadedTemplate={{true}}
			/>`);

			assert.equal(
				pirTemplate.templateContainer.editorContainer.form.templateContent.text,
				'Sample',
				'Content of the editor is replaced'
			);
			await pirTemplate.templateContainer.footer.save.click();
			// Assert
			assert.ok(
				successToaster.calledOnceWithExactly(EXPECTED_TOASTER_MSG),
				'PIR template created successfully'
			);
		});
		test('should handle error while uploading the template', async function (assert) {
			this.subscribeChannel.bind(this)({
				status: 'bad_request',
				message: 'Template upload failed',
			});
			const dangerFlashSpy = spyFlashMessage('danger');
			const EXPECTED_TOASTER_MSG = t(
				'fs.post_incident_report.templates.create_modal.template_upload_failed'
			);
			this.sinon.stub(this.router, 'transitionTo');
			await render(hbs`<Admin::PostIncidentReports::Templates::Form
				@model={{this.pirTemplate}}
				@isUploadedTemplate={{true}}
			/>`);

			// Assert
			assert.ok(
				dangerFlashSpy.calledWithExactly(EXPECTED_TOASTER_MSG),
				'Template upload failed'
			);
		});
		test('should handle error while calling fetch-transformed-content', async function (assert) {
			this.server.get('/api/_/ws/:id/post-incident-reports/templates/fetch-transformed-content', {}, 500);
			this.subscribeChannel.bind(this)({
				success: true,
				message: '/output-to-s3-path'
			});
			const dangerFlashSpy = spyFlashMessage('danger');
			const EXPECTED_TOASTER_MSG = t(
				'fs.errors.something_went_wrong'
			);
			this.sinon.stub(this.router, 'transitionTo');
			await render(hbs`<Admin::PostIncidentReports::Templates::Form
				@model={{this.pirTemplate}}
				@isUploadedTemplate={{true}}
			/>`);

			// Assert
			assert.ok(
				dangerFlashSpy.calledWithExactly(EXPECTED_TOASTER_MSG),
				'Template upload failed as fetch-transformed-content failed'
			);
		});
		module('Edit PIR Template Title', function (hooks) {
			hooks.beforeEach(async function () {
				await setUpData.call(this, false); // Setup data for edit case
				this.set('pirTemplate', this.pirTemplate);
			});

			test('should edit and update the title of pir template', async function (assert) {
				const successFlashSpy = spyFlashMessage('success');
				const EXPECTED_TOASTER_MSG = t(
					'fs.post_incident_report.templates.edit_template_success'
				);
				await renderComponent();
				await pirTemplate.fillInEditor('<div>HTML Content</div>');
				assert.ok(
					pirTemplate.templateContainer.pageSubheader.title.editBtn.isVisible,
					'Edit button is visible'
				);
				await pirTemplate.templateContainer.pageSubheader.title.editBtn.click();

				// Assert
				assert.ok(
					pirTemplate.editTitleModal.isVisible,
					'Edit title modal is visible'
				);
				assert.equal(
					pirTemplate.editTitleModal.title.text,
					t('fs.post_incident_report.templates.edit_template_title'),
					'Edit title modal title is correct'
				);
				await pirTemplate.editTitleModal.form.editField.input.fillIn(
					'Test Template'
				);
				await pirTemplate.editTitleModal.footer.saveBtn.click();
				assert.ok(
					successFlashSpy.calledOnceWithExactly(EXPECTED_TOASTER_MSG),
					'PIR template title updated successfully'
				);
			});

			test('should close the edit title modal on cancel', async function (assert) {
				await renderComponent();
				await pirTemplate.templateContainer.pageSubheader.title.editBtn.click();

				// Assert
				await pirTemplate.editTitleModal.form.editField.input.fillIn(
					'Test Template'
				);
				await pirTemplate.editTitleModal.footer.cancelBtn.click();
				assert.notOk(
					pirTemplate.editTitleModal.isVisible,
					'Edit title modal is not visible'
				);
			});

			test('should throw an error when a PIR with the same name exists', async function (assert) {
				const dangerFlashSpy = spyFlashMessage('danger');
				const EXPECTED_TOASTER_MSG = t(
					'fs.post_incident_report.templates.errors.duplicate_value'
				);
				this.server.duplicateError = true;
				await renderComponent();
				await pirTemplate.fillInEditor('<div>HTML Content</div>');
				await pirTemplate.templateContainer.pageSubheader.title.editBtn.click();

				// Assert
				await pirTemplate.editTitleModal.form.editField.input.fillIn(
					'Test Template duplicate'
				);
				await pirTemplate.editTitleModal.footer.saveBtn.click();
				assert.ok(
					dangerFlashSpy.calledOnceWithExactly(EXPECTED_TOASTER_MSG),
					'Throw duplicate value error'
				);
			});

			test('Confirmation modal "Cancel" button functions correctly when editing a PIR template', async function (assert) {
				await renderComponent();
				await pirTemplate.fillInEditor('<div>Test Content</div>');
				await pirTemplate.templateContainer.footer.cancel.click();
				await pirTemplate.cancelPirTemplateModal.cancelModal.click();
				// Assert
				assert.notOk(
					pirTemplate.cancelPirTemplateModal?.isVisible,
					'Confirmation modal is shown'
				);
			});
		});
		module('Dirty Confirm Cases', function () {
			test('Confirmation Modal "Cancel" button works on click of Footer Cancel button', async function (assert) {
				await renderComponent();
				await pirTemplate.fillInEditor('<div>Test Content</div>');
				await pirTemplate.templateContainer.footer.cancel.click();
				await pirTemplate.cancelPirTemplateModal.cancelModal.click();
				// Assert
				assert.notOk(
					pirTemplate.cancelPirTemplateModal?.isVisible,
					'Confirmation modal is shown'
				);
			});

			test('it should redirect to post incident report templates list page on click of YES in discard changes confirmation modal', async function (assert) {
				await renderComponent();
				await pirTemplate.fillInEditor('<div>Template Test Content</div>');
				await pirTemplate.templateContainer.footer.cancel.click();
				this.sinon.stub(this.router, 'transitionTo');

				await pirTemplate.cancelPirTemplateModal.submitModal.click();
				// Assert
				assert.ok(
					this.router.transitionTo.calledWithMatch(
						'admin.post-incident-reports.manage.templates'
					),
					'Redirected to post incident report templates list page'
				);
			});

			test('it should handle route transitions', async function (assert) {
				await renderComponent();
				await pirTemplate.fillInEditor('<div>Test Content</div>');

				// Simulate the route transition
				this.router.trigger('routeWillChange', {
					from: { name: 'admin.post-incident-reports.templates.new' },
					to: {
						name: 'admin.post-incident-reports.templates',
						params: { id: this.pirTemplate.id },
					},
					abort: this.sinon.stub(),
				});
				await settled();
				// Assert
				assert.ok(
					pirTemplate.cancelPirTemplateModal?.isVisible,
					'PIR template form should not visible'
				);
				await pirTemplate.cancelPirTemplateModal.cancelModal.click();
				// Assert
				assert.notOk(
					pirTemplate.cancelPirTemplateModal?.isVisible,
					'Discard the changes modal should not visible'
				);
			});
		});
	}
);
