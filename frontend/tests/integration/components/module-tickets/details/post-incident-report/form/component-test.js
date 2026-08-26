import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import faker from 'faker';
import { settled } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import Service from '@ember/service';
import sinon from 'sinon';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import postIncidentReportForm from 'freshservice/tests/pages/components/module-tickets/post-incident-report/form';
import CustomTemplateBanner from 'freshservice/tests/pages/components/module-tickets/post-incident-report/form/custom-template-banner';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { FREDDY_STATES } from 'freshservice/constants/post-incident-report';

class MockSocketPIRFormRTS extends Service {
	callback = null;
	isConnected = true;
	getTracerIndex() {
		return '1';
	}
	getChannelName() {
		return 'fs_ticket_update';
	}
	initializeRTSConnection(ticketDisplayId, options = {}) {
		if (options?.callback) {
			this.callback = options?.callback;
		}
	}
	closeRTSConnection() {}
	subscribeChannels() {}
	removePIRCallback() {}
	autoRefreshMessageHandler() {
		this.callback?.();
	}
}

const STUB_FREDDY_USER = {
	scoped_privileges: { 0: ['freddy_post_incident_report'] },
	privileges: ['manage_pir_templates']
};

const STUB_FREDDY_ACCOUNT = {
	hasFreddyConfig: () => true
};

const STUB_CUSTOM_TEMPLATE_ACCOUNT = {
	features: ['major_incident']
};

const STUB_CUSTOM_TEMPLATE_USER = {
	privileges: ['manage_pir_templates']
};

const contentHtml = `<div>New Post Incident Report<p>Subject</p><p>PIR Template</p></div>`;

async function setupModel(data = {}) {
	// Create a Mirage record for the ticket
	const options = {
		hierarchy: 1,
		workspace_id: data.workspaceId
	};
	let ticketMirageModel = this.server.create('ticket', options);
	const ticketModel = await this.store.findRecord(
		'ticket',
		ticketMirageModel.id
	);

	let postIncidentReportModel;

	if (data.savedRecord) {
		// Create and find a Mirage record for post-incident-report
		let postIncidentReportRecord = this.server.create('post-incident-report', {
			ticketId: ticketModel.displayId,
			...(data.updatedBy && { updatedBy: data.updatedBy }),
		});
		postIncidentReportModel = await this.store.findRecord(
			'post-incident-report',
			postIncidentReportRecord.id,
			{ adapterOptions: { ticketId: ticketModel.displayId } }
		);
	} else {
		// Create a store record for post-incident-report
		postIncidentReportModel = this.store.createRecord('post-incident-report', {
			subject: ticketModel.subject,
			ticketId: ticketModel.displayId,
			contentHtml: contentHtml,
		});
	}

	this.setProperties({ ticketModel, postIncidentReportModel });
}

module(
	'Integration | Component | module-tickets/details/post-incident-report/form',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupFroalaEditor(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			this.owner.register('service:sockets.pir-form-rts', MockSocketPIRFormRTS);

			this.pirFormRTS = this.owner.lookup('service:sockets.pir-form-rts');
			stubCurrentAccount(STUB_FREDDY_ACCOUNT);
			stubCurrentUser({
				scoped_privileges: {
					0: [
						'manage_tickets',
						'edit_ticket_properties',
						'freddy_post_incident_report',
					],
				},
			});
			this.store = this.owner.lookup('service:store');
			(this.router = this.owner.lookup('service:router')),
				(this.sinon = getSinonContext());
			await setupModel.call(this);
			// Mock parent ticket
			let workspace = this.server.create('workspace');
			let parentTicket = this.server.create('ticket', {
				workspace_id: workspace.id,
			});
			this.server.get('/api/_/tickets/:id/parent_ticket', () => ({
				parent_ticket: parentTicket,
			}));
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
			this.owner.destroy('service:router');
			this.owner.unregister('service:sockets.pir-form-rts');
		});

		async function renderComponent() {
			await render(hbs`
<ModuleTickets::Details::PostIncidentReport::Form
@ticketModel={{this.ticketModel}}
@postIncidentReportModel={{this.postIncidentReportModel}}
/>
`);
		}

		async function renderComponentWithPIRStates() {
			await render(hbs`
			<ModuleTickets::Details::PostIncidentReport::Form
			@ticketModel={{this.ticketModel}}
			@postIncidentReportModel={{this.postIncidentReportModel}}
			@pirStatus={{this.pirStatus}}
			/>
			`);
		}


		module('Freddy Integration', function () {
			test('it should show generate freddy button if the "freddy_post_incident_report" flag is enabled and freddy state is not_initiated', async function (assert) {
				this.pirStatus = {
					post_incident_report: {
						report_state: FREDDY_STATES.NOT_INITIATED,
					},
				};
				await setupModel.call(this, { savedRecord: true });
				await renderComponentWithPIRStates();

				assert.ok(
					postIncidentReportForm.header.freddyBanner.generateBtn.isVisible,
					'Generate PIR Button is visible after pir status is not_initiated'
				);

				await postIncidentReportForm.header.freddyBanner.generateBtn.click();

				assert.ok(
					postIncidentReportForm.header.freddyBanner.inprogressContainer,
					'Freddy Inprogress state is shown after we got response from generate-summary api'
				);
			});

			test('it should initiate RTS for pir freddy generation if the state is inprogress', async function (assert) {
				this.pirStatus = {
					post_incident_report: {
						report_state: FREDDY_STATES.IN_PROGRESS,
					},
				};

				await setupModel.call(this, { savedRecord: true });

				sinon.stub(this.pirFormRTS, 'closeRTSConnection');

				await renderComponentWithPIRStates();

				assert.ok(
					postIncidentReportForm.header.customFroalaToolbar.isVisible,
					'Custom Froala toolbar is visible if we have "freddy_post_incident_report" temp feature'
				);
				assert.ok(
					postIncidentReportForm.header.freddyBanner.inprogressContainer,
					'Freddy Inprogress state is shown'
				);

				const event = new Event('beforeunload');
				window.dispatchEvent(event);

				assert.ok(
					this.pirFormRTS.closeRTSConnection.calledOnce,
					'Close RTS gets called after beforeunload is triggered'
				);
			});

			test('it should call the onPIRAdded once "autoRefreshMessageHandler" is called', async function (assert) {
				sinon.stub(this.router, 'transitionTo');

				this.pirStatus = {
					post_incident_report: {
						report_state: FREDDY_STATES.IN_PROGRESS,
					},
				};

				await renderComponentWithPIRStates();

				this.pirFormRTS.autoRefreshMessageHandler();

				await settled();

				assert.ok(
					this.router.transitionTo.calledOnceWithExactly(
						'tickets.show.post-incident-report.edit',
						this.ticketModel.displayId
					),
					'PIR Edit page is redirected once PIR is added'
				);
			});

			test('it should discard freddy generated report and submit the feedback', async function (assert) {
				const successToaster = spyFlashMessage('success');
				const EXPECTED_TOASTER_MSG = this.intl.t(
					'fs.tickets.post_incident_report.freddy.feedback.success_message'
				);
				this.sinon.stub(this.router, 'transitionTo');
				stubCurrentUser(STUB_FREDDY_USER);
				await setupModel.call(this, { savedRecord: true });
				await renderComponent();

				//Assert
				assert.ok(
					postIncidentReportForm.freddyStateContainer.discardBtn.isVisible,
					'Discard button is visible'
				);
				await postIncidentReportForm.freddyStateContainer.discardBtn.click();
				assert.ok(
					postIncidentReportForm.freddyPirDiscardConfirmationModal.isVisible,
					'Discard confirmation modal is visible'
				);
				await postIncidentReportForm.freddyPirDiscardConfirmationModal.proceedBtn.click();
				assert.ok(
					postIncidentReportForm.feedback.modal.isVisible,
					'Feedback modal is visible'
				);
				await postIncidentReportForm.feedback.modal.form.properties.options.list
					.objectAt(2)
					.checkbox.click();
				await postIncidentReportForm.feedback.modal.form.comments.inputField.fillIn(
					'Feedback comments'
				);
				await postIncidentReportForm.feedback.modal.footer.submitBtn.click();
				// Assert
				assert.ok(
					this.router.transitionTo.calledWith(
						'tickets.show.post-incident-report.new',
						this.ticketModel.displayId
					),
					'Redirected to new PIR page'
				);
				assert.ok(
					successToaster.calledOnceWithExactly(EXPECTED_TOASTER_MSG),
					'Feedback submitted successfully'
				);
			});

			test('it should cancel the discard freddy generated report and cancel the feedback', async function (assert) {
				this.sinon.stub(this.router, 'transitionTo');
				stubCurrentUser(STUB_FREDDY_USER);

				await setupModel.call(this, { savedRecord: true });
				await renderComponent();

				//Assert
				assert.ok(
					postIncidentReportForm.freddyStateContainer.discardBtn.isVisible,
					'Discard button is visible'
				);
				await postIncidentReportForm.freddyStateContainer.discardBtn.click();
				assert.ok(
					postIncidentReportForm.freddyPirDiscardConfirmationModal.isVisible,
					'Discard confirmation modal is visible'
				);
				await postIncidentReportForm.freddyPirDiscardConfirmationModal.cancelBtn.click();

				// Re open the discard modal
				await postIncidentReportForm.freddyStateContainer.discardBtn.click();
				await postIncidentReportForm.freddyPirDiscardConfirmationModal.proceedBtn.click();
				assert.ok(
					postIncidentReportForm.feedback.modal.isVisible,
					'Feedback modal is visible'
				);
				await postIncidentReportForm.feedback.modal.footer.cancelBtn.click();
				// Assert
				assert.ok(
					this.router.transitionTo.calledWith(
						'tickets.show.post-incident-report.new',
						this.ticketModel.displayId
					),
					'Redirected to new PIR page without submitting feedback'
				);
			});

			test('should throw internal server error on PIR destroy record', async function (assert) {
				let dangerFlashSpy = spyFlashMessage('danger');
				stubCurrentUser(STUB_FREDDY_USER);
				await setupModel.call(this, { savedRecord: true });
				this.postIncidentReportModel.set(
					'destroyRecord',
					this.sinon.stub().throws(new Error('Internal error'))
				);
				await renderComponent();

				//Assert
				await postIncidentReportForm.freddyStateContainer.discardBtn.click();
				await postIncidentReportForm.freddyPirDiscardConfirmationModal.proceedBtn.click();
				assert.ok(
					await dangerFlashSpy.calledWithExactly(
						this.intl.t('fs.errors.something_went_wrong')
					),
					'Throw internal server error'
				);
			});

			test('it should track PIR suggested response accepted when saving Freddy-generated PIR', async function (assert) {
				const successToaster = spyFlashMessage('success');
				const EXPECTED_TOASTER_MSG = this.intl.t(
					'fs.tickets.post_incident_report.update_post_incident_report'
				);
				this.sinon.stub(this.router, 'transitionTo');
				stubCurrentUser(STUB_FREDDY_USER);

				const systemUserAgent = this.server.create('agent', { id: 2 });
				await setupModel.call(this, { savedRecord: true, updatedBy: systemUserAgent });

				const pirMetrics = this.owner.lookup('service:metrics.pir');
				const trackSpy = this.sinon.stub(pirMetrics, 'trackPirSuggestedResponseAccepted');

				await renderComponent();
				await settled();

				await postIncidentReportForm.postIncidentReportFooter.savePostIncidentReport.click();

				assert.ok(
					successToaster.calledOnceWithExactly(EXPECTED_TOASTER_MSG),
					'Post incident report saved successfully'
				);
				assert.ok(
					trackSpy.calledOnceWithExactly(this.ticketModel.displayId),
					'trackPirSuggestedResponseAccepted was called with ticket display id'
				);
			});
		});

		module('Post Incident Report Custom Template', function (hooks) {
			hooks.beforeEach(async function () {
				stubCurrentAccount(STUB_CUSTOM_TEMPLATE_ACCOUNT);
				stubCurrentUser(STUB_CUSTOM_TEMPLATE_USER);
				this.store = this.owner.lookup('service:store');
				const workspace = this.server.create('workspace', { id: 8, template_type: 'it' });
				this.store.pushPayload({ workspace: [workspace] });
				this.server.create('post-incident-report-template', { title: 'pir1', state: 1, primary: 1, contentHtml: 'Template 1', workspace_id: workspace.id });
				this.server.create('post-incident-report-template', { title: 'pir2', state: 1, contentHtml: 'Template 2', workspace_id: workspace.id });
				this.server.create('post-incident-report-template', { title: 'pir3', state: 1, contentHtml: 'Template 3', workspace_id: workspace.id });

				await this.store.findAll('post-incident-report-template', {
					adapterOptions: {
						workspaceId: 8
					}
				});
				await setupModel.call(this, { workspaceId: '8' });
			});

			async function renderComponentCustomTemplates() {
				await render(hbs`
				<ModuleTickets::Details::PostIncidentReport::Form
					@ticketModel={{this.ticketModel}}
					@postIncidentReportModel={{this.postIncidentReportModel}}
				/>
				`);
			}

		test('it should render Post incident report form', async function (assert) {

			await renderComponentCustomTemplates();
			// Assert
			assert.ok(
				postIncidentReportForm.form.isVisible,
				'Post incident report form exist'
			);
			assert.ok(
				postIncidentReportForm.form.subject.isVisible,
				'Subject field is visible'
			);
			assert.ok(
				postIncidentReportForm.form.contentHtml.isVisible,
				'Content Html field is visible'
			);
			assert.ok(
				postIncidentReportForm.postIncidentReportRelatedIncidents.isVisible,
				'Related incidents exist'
			);
			assert.ok(
				postIncidentReportForm.postIncidentReportFooter.cancelPostIncidentReport
					.isVisible,
				'Cancel PIR button is visible'
			);
			assert.ok(
				postIncidentReportForm.postIncidentReportFooter.savePostIncidentReport
					.isVisible,
				'Save PIR button is visible'
			);
		});

		test('it should validate validations on click of save', async function (assert) {
			await renderComponent();
			await postIncidentReportForm.form.subject.inputField.fillIn('');
			await postIncidentReportForm.postIncidentReportFooter.savePostIncidentReport.click();
			// Assert
			assert.equal(
				postIncidentReportForm.form.subject.error.text,
				"This field can't be blank",
				"Subject field can't be blank"
			);

			await renderComponent();
			const randomText = (length) => {
				return faker.lorem.sentence(length + 1);
			};
			await postIncidentReportForm.form.subject.inputField.fillIn(
				randomText(255)
			);
			await postIncidentReportForm.postIncidentReportFooter.savePostIncidentReport.click();
			assert.equal(
				postIncidentReportForm.form.subject.error.text,
				'This field is too long (maximum is 255 characters)'
			);
		});

		test('it should save post incident report', async function (assert) {
			const successToaster = spyFlashMessage('success');
			const EXPECTED_TOASTER_MSG = this.intl.t(
				'fs.tickets.post_incident_report.update_post_incident_report'
			);
			this.sinon.stub(this.router, 'transitionTo');
			await renderComponent();
			// Assert
			assert.ok(
				postIncidentReportForm.postIncidentReportFooter?.isVisible,
				'Post incident report footer exist'
			);
			await postIncidentReportForm.postIncidentReportFooter.savePostIncidentReport.click();
			// Assert
			assert.ok(
				successToaster.calledOnceWithExactly(EXPECTED_TOASTER_MSG),
				'Post incident report created successfully'
			);
		});

		test('shoule edit the post incident report', async function (assert) {
			const successToaster = spyFlashMessage('success');
			const EXPECTED_TOASTER_MSG = this.intl.t(
				'fs.tickets.post_incident_report.update_post_incident_report'
			);
			this.sinon.stub(this.router, 'transitionTo');
      this.postIncidentReportModel.set(contentHtml, '<div>New Post Incident Report<p>PIR Subject</p><p>PIR Template Test</p></div>');
			await renderComponent();
			await postIncidentReportForm.form.subject.inputField.fillIn(
				'New Post Incident Report Test'
			);
			await postIncidentReportForm.postIncidentReportFooter.savePostIncidentReport.click();
			// Assert
			assert.ok(
				successToaster.calledOnceWithExactly(EXPECTED_TOASTER_MSG),
				'Post incident report created successfully'
			);
		});

		test('should throw internal server error', async function (assert) {
			let dangerFlashSpy = spyFlashMessage('danger');
			this.server.internalError = true;
			await renderComponent();
			await postIncidentReportForm.postIncidentReportFooter.savePostIncidentReport.click();
			// Assert
			assert.ok(
				await dangerFlashSpy.calledWithExactly(
					this.intl.t('fs.errors.something_went_wrong')
				),
				'Throw internal server error'
			);
		});

		test('Confirmation Modal "Cancel" button works on click of Footer Cancel button', async function (assert) {
			await renderComponent();
			await postIncidentReportForm.postIncidentReportFooter.cancelPostIncidentReport.click();
			await postIncidentReportForm.cancelPirModal.cancelModal.click();
			// Assert
			assert.notOk(
				postIncidentReportForm.cancelPirModal?.isVisible,
				'Post incident report new form should visible'
			);
		});

		test('it should redirect to ticket details on click of YES in discard changes confirmation modal', async function (assert) {
			this.sinon.stub(this.router, 'transitionTo');
			await renderComponent();
			await postIncidentReportForm.postIncidentReportFooter.cancelPostIncidentReport.click();
			await postIncidentReportForm.cancelPirModal.submitModal.click();
			// Assert
			assert.ok(
				this.router.transitionTo.calledWithMatch('tickets.show.index'),
				'Redirected to ticket details page'
			);
		});

		test('it should handle route transitions', async function (assert) {
			await renderComponent();
			await postIncidentReportForm.form.subject.inputField.fillIn(
				'Post Incident Report Test'
			);
			// Simulate the route transition
			this.router.trigger('routeWillChange', {
				from: { name: 'tickets.show.post-incident-report' },
				to: { name: 'tickets.show.index' },
				abort: this.sinon.stub(),
			});
			await settled();
			// Assert
			assert.ok(
				postIncidentReportForm.cancelPirModal.isVisible,
				'Discard the changes modal should visible'
			);
			await postIncidentReportForm.cancelPirModal.cancelModal.click();
			// Assert
			assert.notOk(
				postIncidentReportForm.cancelPirModal.isVisible,
				'Discard the changes modal should not visible'
			);
		});

			test('it renders custom template banner', async function (assert) {
				await renderComponentCustomTemplates();

				assert.ok(
					CustomTemplateBanner.templateBanner.isVisible,
					'Custom Template selection banner is rendered'
				);

				assert.equal(postIncidentReportForm.form.contentHtml.textareaField.text, 'Template 1', 'Content HTML "Template 1" is rendered');
			});

			test('Changing the template should load the template html content with confirmation popup', async function (assert) {
				await renderComponentCustomTemplates();

				await CustomTemplateBanner.templateBanner.templatesSelect.trigger.click();

				assert.equal(CustomTemplateBanner.templateBanner.templatesSelect.list.items.length, 3, '3 post incident report templates with state enabled is listed');

				await CustomTemplateBanner.templateBanner.templatesSelect.list.items.objectAt(2).click();

				assert.ok(CustomTemplateBanner.confirmationModal.isVisible, 'Confirmation pop up is shown when we try to change the template');

				await CustomTemplateBanner.confirmationModal.footer.submit.click();

				assert.equal(
					CustomTemplateBanner.templateBanner.templatesSelect.selectedItem.text,
					'pir3',
					'PIR Template Title "pir3" is selected'
				);

				await settled();

				assert.equal(postIncidentReportForm.form.contentHtml.textareaField.text, 'Template 3', 'Content HTML "Template 3" is changed after selecting "pir3" template');
			});

			test('Clicking cancel in confirm popup should not change the contentHtml', async function (assert) {
				await renderComponentCustomTemplates();

				assert.equal(
					CustomTemplateBanner.templateBanner.templatesSelect.selectedItem.text,
					'pir1',
					'PIR Template Title "pir1" is selected initially as its primary'
				);

				await CustomTemplateBanner.templateBanner.templatesSelect.trigger.click();

				await CustomTemplateBanner.templateBanner.templatesSelect.list.items.objectAt(2).click();

				assert.ok(CustomTemplateBanner.confirmationModal.isVisible, 'Confirmation pop up is shown when we try to change the template from "pir1" to "pir3');

				await CustomTemplateBanner.confirmationModal.footer.cancel.click();

				assert.equal(
					CustomTemplateBanner.templateBanner.templatesSelect.selectedItem.text,
					'pir1',
					'PIR Template Title "pir1" is not changed'
				);

				assert.equal(postIncidentReportForm.form.contentHtml.textareaField.text, 'Template 1', 'Content HTML "Template 1" remains unchanged after clicking cancel in confirm popup');
			});
		});
	}
);
