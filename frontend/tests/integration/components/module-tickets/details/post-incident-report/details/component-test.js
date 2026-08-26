import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitUntil, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { htmlSafe } from '@ember/template';
import { setProperties } from '@ember/object';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { t } from 'ember-intl/test-support';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import postIncidentReport from 'freshservice/tests/pages/components/module-tickets/post-incident-report/details';
import Approvals from 'freshservice/tests/pages/components/ui-components/approvals/approvals';
import { MOCK_APPROVALS_MANDATE_TRUE } from 'freshservice/mirage/constants/post-incident-reports';
import { APPROVAL_ID_BY_KEY } from 'freshservice/constants/common/approvals';
import { PIR_STATE } from 'freshservice/constants/post-incident-report';
import { set } from '@ember/object';
import Response from 'ember-cli-mirage/response';
import approvalChains from 'freshservice/mirage/fixtures/post_incident_report_approval_chains';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import NOTIFICATIONS from 'freshservice/tests/data/mock-rts-notifications-for-entity-details';
import {
	mountReactComponentForSelector,
	StubReactComponent,
} from 'freshservice/tests/lib/react-mfe-test-utils';
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';

const TEST_ACCOUNT_PRIVILEGES = {
	scoped_privileges: {
		0: [
			'manage_tickets',
			'edit_ticket_properties',
			'freddy_post_incident_report',
		],
	},
	privileges: ['create_post_incident_report', 'admin_tasks'],
};

// Helper function for setting up post incident report model
async function setupPostIncidentReportModel(
	approvalStatus = APPROVAL_ID_BY_KEY['not_requested'],
	state = PIR_STATE.draft
) {
	const adapterOptions = {
		ticketId: this.ticketModel.id,
	};
	let postIncidentReportResponse = this.server.create('post-incident-report', {
		ticketId: this.ticketModel.id,
		id: 1,
		approval_status: approvalStatus,
		state: state,
	});
	set(this.ticketModel, 'postIncidentReportId', postIncidentReportResponse.id);
	await this.store.findRecord('post-incident-report', '1', {
		adapterOptions,
	});
}

// Helper function for creating approval groups
async function createApprovalGroup(
	testContext,
	groupName = 'A new approval group',
	chainIndex = 0,
	chainId = null
) {
	await Approvals.approverSelectDropdown();
	await Approvals.approverSelectUserSearch('aaron');
	await Approvals.approverSelectFirstOption();
	await Approvals.approverSelectUserSubmit();
	await Approvals.fillGroupName(groupName);

	testContext.server.post(
		'/api/_/tickets/:id/post-incident-reports/:pir-id/approval-groups',
		() => {
			if (chainId) {
				// Create a new chain with custom ID to trigger else branch
				const newChain = {
					...approvalChains[chainIndex],
					id: chainId,
					approval_groups: [
						{
							...approvalChains[chainIndex].approval_groups[0],
							id: chainId,
							name: groupName,
						},
					],
				};
				return { approval_chain: newChain };
			}
			return { approval_chain: approvalChains[chainIndex] };
		}
	);

	await Approvals.approvalSubmitBtn();
}

// Helper function for setting up empty approval chains endpoint
function setupEmptyApprovalChains(server) {
	server.get(
		'/api/_/tickets/:id/post-incident-reports/:pir-id/approval-chains',
		() => {
			return { approval_chains: [] };
		}
	);
}

module(
	'Integration | Component | module-tickets/details/post-incident-report/details',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			stubCurrentUser(TEST_ACCOUNT_PRIVILEGES);
			stubCurrentAccount();
			this.currentUser = this.owner.lookup('service:current-user');
			this.store = this.owner.lookup('service:store');
			let ticketMR = this.server.create('ticket', 'withPIR', {
				hierarchy: 1,
				workspace_id: 1,
			});
			const ticketModel = await this.store.findRecord('ticket', ticketMR.id);
			const adapterOptions = {
				ticketId: ticketModel.id,
			};
			const postIncidentReportModel = await this.store.findRecord(
				'post-incident-report',
				ticketMR.postIncidentReport.id,
				{ adapterOptions }
			);

			// Mock parent ticket
			let workspace = this.server.create('workspace');
			let parentTicket = this.server.create('ticket', {
				workspace_id: workspace.id,
			});
			this.server.get('/api/_/tickets/:id/parent_ticket', () => ({
				parent_ticket: parentTicket,
			}));
			setProperties(this, {
				ticketModel: ticketModel,
				postIncidentReportModel: postIncidentReportModel,
			});
		});

		async function renderComponent() {
			await render(hbs`<ModuleTickets::Details::PostIncidentReport::Details
				@postIncidentReportModel = {{this.postIncidentReportModel}}
				@ticketModel = {{this.ticketModel}} />`);
		}

		test('It should render post-incident-report show page', async function (assert) {
			await render(hbs`<ModuleTickets::Details::PostIncidentReport::Details
  @postIncidentReportModel = {{this.postIncidentReportModel}}
  @ticketModel = {{this.ticketModel}} />`);
			assert.ok(
				postIncidentReport.pirDetailsContainer.isVisible,
				'should show details section of show pir page'
			);
			assert.ok(
				postIncidentReport.pirDisplayId.text,
				this.postIncidentReportModel.humanDisplayId
			);
			assert.ok(
				postIncidentReport.pirReportSubject.text,
				this.postIncidentReportModel.subject
			);
			assert.ok(
				postIncidentReport.pirUpdatedAt.text,
				this.postIncidentReportModel.createdAt
			);
			assert.ok(
				postIncidentReport.reportTable.isVisible,
				'Post incident report table is present'
			);
			await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.moreButtonContainer.moreButtonClick();
			await postIncidentReport.exportDdButton.click();
			assert.equal(
				postIncidentReport.exportDdPdfOption.text,
				this.intl.t('fs.tickets.post_incident_report.export.pdf')
			);
			assert.equal(
				postIncidentReport.exportDdDocxOption.text,
				this.intl.t('fs.tickets.post_incident_report.export.docx')
			);
		});

		test('export as docx works as expected', async function (assert) {
			let successToastrSpy = spyFlashMessage('success');

			await render(hbs`<ModuleTickets::Details::PostIncidentReport::Details
  @postIncidentReportModel = {{this.postIncidentReportModel}}
  @ticketModel = {{this.ticketModel}} />`);
            await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.moreButtonContainer.moreButtonClick();
			await postIncidentReport.exportDdButton.click();
			await postIncidentReport.exportDdDocxOption.click();
			assert.ok(
				successToastrSpy.calledWithExactly(
					htmlSafe(
						this.intl.t(
							'fs.tickets.post_incident_report.export_success_message',
							{ email: this.currentUser.userEmail }
						)
					)
				),
				'Should show the success toaster message'
			);
		});

		test('export as pdf works as expected', async function (assert) {
			let successToastrSpy = spyFlashMessage('success');

			await render(hbs`<ModuleTickets::Details::PostIncidentReport::Details
  @postIncidentReportModel = {{this.postIncidentReportModel}}
  @ticketModel = {{this.ticketModel}} />`);
            await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.moreButtonContainer.moreButtonClick();
			await postIncidentReport.exportDdButton.click();
			await postIncidentReport.exportDdPdfOption.click();
			assert.ok(
				successToastrSpy.calledWithExactly(
					htmlSafe(
						this.intl.t(
							'fs.tickets.post_incident_report.export_success_message',
							{ email: this.currentUser.userEmail }
						)
					)
				),
				'Should show the success toaster message'
			);
		});

		test('export as docx works as expected when API fails', async function (assert) {
			let failureToastrSpy = spyFlashMessage('danger');
			this.server.post(
				'/api/_/tickets/:ticket_id/post-incident-reports/:id/export',
				{ error: ['Error'] },
				500
			);

			await render(hbs`<ModuleTickets::Details::PostIncidentReport::Details
  @postIncidentReportModel = {{this.postIncidentReportModel}}
  @ticketModel = {{this.ticketModel}} />`);
            await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.moreButtonContainer.moreButtonClick();
			await postIncidentReport.exportDdButton.click();
			await postIncidentReport.exportDdDocxOption.click();
			assert.ok(
				failureToastrSpy.calledWithExactly(
					this.intl.t('fs.errors.something_went_wrong')
				),
				'Should show the error toaster message'
			);
		});

		test('export as pdf works as expected when API fails', async function (assert) {
			let failureToastrSpy = spyFlashMessage('danger');
			this.server.post(
				'/api/_/tickets/:ticket_id/post-incident-reports/:id/export',
				{ error: ['Error'] },
				500
			);

			await render(hbs`<ModuleTickets::Details::PostIncidentReport::Details
  @postIncidentReportModel = {{this.postIncidentReportModel}}
  @ticketModel = {{this.ticketModel}} />`);
            await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.moreButtonContainer.moreButtonClick();
			await postIncidentReport.exportDdButton.click();
			await postIncidentReport.exportDdPdfOption.click();
			assert.ok(
				failureToastrSpy.calledWithExactly(
					this.intl.t('fs.errors.something_went_wrong')
				),
				'Should show the error toaster message'
			);
		});

		test('it pushes system user when it is not present', async function (assert) {
			stubCurrentAccount({
				systemUser: {
					id: 40,
					name: 'System',
				},
			});
			let sinon = getSinonContext();
			let pushPayloadStub = sinon.stub(this.store, 'pushPayload');
			await render(hbs`<ModuleTickets::Details::PostIncidentReport::Details
      @postIncidentReportModel = {{this.postIncidentReportModel}}
      @ticketModel = {{this.ticketModel}} />`);
			assert.ok(
				pushPayloadStub.calledWith({
					agent: { id: 40, name: 'System' },
				}),
				'pushPayload should be called once'
			);
			pushPayloadStub.restore();
		});

		// ========================================
		// 1. BASIC RENDERING TESTS
		// ========================================
		module('Basic Rendering', function () {
			test('should render buttons for non mandate approvals', async function (assert) {
				await renderComponent();

				assert.ok(
					postIncidentReport.pirDetailsContainer.headerContainer.rightSection
						.approvalHistoryBtn.isVisible,
					'approval history btn is visible'
				);
				assert.ok(
					postIncidentReport.footerContainer.closeBtn.isVisible,
					'close btn is visible'
				);
				assert.notOk(
					postIncidentReport.footerContainer.withdrawRequestBtn.isVisible,
					'withdraw request btn is not visible'
				);
				assert.ok(
					postIncidentReport.footerContainer.sendForApprovalBtn.isVisible,
					'send for approval btn is visible'
				);
				assert.ok(
					postIncidentReport.footerContainer.publishBtn.isVisible,
					'publish btn is visible'
				);
			});

			test('should not render publish button for mandate approvals', async function (assert) {
				this.server.get('/api/_/post-incident-reports/config', () => {
					return MOCK_APPROVALS_MANDATE_TRUE;
				});
				await renderComponent();

				assert.ok(
					postIncidentReport.pirDetailsContainer.headerContainer.rightSection
						.approvalHistoryBtn.isVisible,
					'approval history btn is visible'
				);
				assert.ok(
					postIncidentReport.footerContainer.closeBtn.isVisible,
					'close btn is visible'
				);
				assert.notOk(
					postIncidentReport.footerContainer.withdrawRequestBtn.isVisible,
					'withdraw request btn is not visible'
				);
				assert.ok(
					postIncidentReport.footerContainer.sendForApprovalBtn.isVisible,
					'send for approval btn is visible'
				);
				assert.notOk(
					postIncidentReport.footerContainer.publishBtn.isVisible,
					'publish btn is not visible'
				);
			});

			test('should render PIR details with draft status', async function (assert) {
				setupEmptyApprovalChains(this.server);
				await renderComponent();

				assert.ok(
					postIncidentReport.pirDetailsContainer.headerContainer.leftSection
						.subject.pirApprovalStatus.isVisible,
					'pir approval status is visible'
				);
				assert.equal(
					postIncidentReport.pirDetailsContainer.headerContainer.leftSection
						.subject.pirApprovalStatus.text,
					this.intl.t('fs.tickets.post_incident_report.state.draft'),
					'pir approval status is draft'
				);
			});
		});

		// ========================================
		// 2. PUBLISHING WORKFLOW TESTS
		// ========================================
		module('Publishing Workflow', function () {
			test('should publish post incident report with non-mandate approvals', async function (assert) {
				setupEmptyApprovalChains(this.server);
				await renderComponent();

				assert.ok(
					postIncidentReport.footerContainer.publishBtn.isVisible,
					'publish btn is visible'
				);
				await postIncidentReport.footerContainer.publishBtn.click();

				assert.ok(
					postIncidentReport.pirDetailsContainer.headerContainer.leftSection
						.subject.pirApprovalStatus.isVisible,
					'pir approval status is visible'
				);
				assert.equal(
					postIncidentReport.pirDetailsContainer.headerContainer.leftSection
						.subject.pirApprovalStatus.text,
					this.intl.t('fs.tickets.post_incident_report.state.published'),
					'pir approval status is published'
				);
			});

			test('should show confirmation modal for already requested PIR', async function (assert) {
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['requested']
				);
				await renderComponent();

				await postIncidentReport.footerContainer.publishBtn.click();

				assert.ok(
					postIncidentReport.actionConfirmationModal.isVisible,
					'action confirmation modal is visible'
				);
				assert.equal(
					postIncidentReport.actionConfirmationModal.header.text,
					this.intl.t(
						'fs.tickets.post_incident_report.publish.publish_post_incident_report'
					),
					'confirmation modal title is correct'
				);
				assert.equal(
					postIncidentReport.actionConfirmationModal.body.text,
					this.intl.t(
						'fs.tickets.post_incident_report.publish.publish_description'
					),
					'confirmation modal description is correct'
				);
			});

			test('should publish after confirmation', async function (assert) {
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['requested']
				);
				await renderComponent();

				await postIncidentReport.footerContainer.publishBtn.click();
				await postIncidentReport.actionConfirmationModal.footer.continueBtn.click();

				assert.notOk(
					postIncidentReport.actionConfirmationModal.isVisible,
					'action confirmation modal is not visible'
				);
			});

			test('should cancel publish confirmation', async function (assert) {
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['requested']
				);
				await renderComponent();

				await postIncidentReport.footerContainer.publishBtn.click();
				await postIncidentReport.actionConfirmationModal.footer.cancelBtn.click();

				assert.notOk(
					postIncidentReport.actionConfirmationModal.isVisible,
					'action confirmation modal is not visible'
				);
			});
		});

		// ========================================
		// 3. EDIT & DELETE OPERATIONS
		// ========================================
		module('Edit & Delete Operations', function () {
			test('should show edit confirmation modal', async function (assert) {
				let routerService = this.owner.lookup('service:router');
				let sinon = getSinonContext();
				let transitionToStub = sinon.stub(routerService, 'transitionTo');
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['requested']
				);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.moreButtonContainer.moreButtonClick();
				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.moreButtonContainer.editButtonClick();

				assert.ok(
					postIncidentReport.actionConfirmationModal.isVisible,
					'action confirmation modal is visible'
				);
				assert.equal(
					postIncidentReport.actionConfirmationModal.header.text,
					this.intl.t(
						'fs.tickets.post_incident_report.edit.edit_post_incident_report'
					),
					'confirmation modal title is correct'
				);

				await postIncidentReport.actionConfirmationModal.footer.continueBtn.click();

				assert.ok(
					transitionToStub.calledOnce,
					'edit post incident report route was called'
				);
				transitionToStub.restore();
			});

			test('should delete PIR with confirmation', async function (assert) {
				const successFlashSpy = spyFlashMessage('success');
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['requested']
				);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.moreButtonContainer.moreButtonClick();
				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.moreButtonContainer.deleteButtonClick();

				assert.ok(
					postIncidentReport.deleteConfirmationModal.isVisible,
					'delete confirmation modal is visible'
				);

				await postIncidentReport.deleteConfirmationModal.footer.deleteBtn.click();

				assert.ok(
					successFlashSpy.calledOnceWithExactly(
						this.intl.t(
							'fs.tickets.post_incident_report.delete.delete_success_message'
						)
					),
					'PIR deleted successfully'
				);
			});
		});

		// ========================================
		// 4. WITHDRAW REQUEST FUNCTIONALITY
		// ========================================
		module('Withdraw Request', function () {
			test('should show withdraw request button when approval is requested', async function (assert) {
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['requested']
				);
				const successFlashSpy = spyFlashMessage('success');
				await renderComponent();

				assert.ok(
					postIncidentReport.footerContainer.withdrawRequestBtn.isVisible,
					'withdraw request button is visible'
				);
				assert.equal(
					postIncidentReport.footerContainer.withdrawRequestBtn.text,
					this.intl.t('fs.common.approval.process.withdraw_request'),
					'withdraw request button has correct text'
				);

				await postIncidentReport.footerContainer.withdrawRequestBtn.click();

				assert.ok(
					successFlashSpy.calledOnceWithExactly(
						this.intl.t('fs.common.approval.approval_chain_rule_canceled')
					),
					'Approval chain rule canceled successfully'
				);
			});

			test('should not show withdraw request button when approval is not requested', async function (assert) {
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['not_requested']
				);
				await renderComponent();

				assert.notOk(
					postIncidentReport.footerContainer.withdrawRequestBtn.isVisible,
					'withdraw request button is not visible'
				);
			});
		});

		// ========================================
		// 5. APPROVAL CREATION WORKFLOW
		// ========================================
		module('Approval Creation Workflow', function () {
			test('should open approval history modal', async function (assert) {
				setupEmptyApprovalChains(this.server);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.approvalHistoryBtn.click();

				assert.ok(
					postIncidentReport.pirApprovalHistoryModal.isVisible,
					'pir approval history modal is visible'
				);
				assert.ok(
					postIncidentReport.pirApprovalHistoryModal.emptyApprovalSection
						.isVisible,
					'empty approval section is visible'
				);
				assert.equal(
					postIncidentReport.pirApprovalHistoryModal.header.title.text,
					this.intl.t('fs.common.approval.approval_history'),
					'title is correct'
				);
			});

			test('should show request approval group button', async function (assert) {
				setupEmptyApprovalChains(this.server);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.approvalHistoryBtn.click();

				assert.ok(
					postIncidentReport.pirApprovalHistoryModal.requestApprovalGroupBtn
						.isVisible,
					'request approval group btn is visible'
				);
			});

			test('should validate approver selection', async function (assert) {
				setupEmptyApprovalChains(this.server);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.approvalHistoryBtn.click();
				await postIncidentReport.pirApprovalHistoryModal.requestApprovalGroupBtn.click();
				await Approvals.requestGroupApproval();
				await Approvals.approverSelectDropdown();

				assert.ok(
					Approvals.approverSelectUserSubmitDisabled,
					'Submit button is disabled when no user is selected'
				);

				await Approvals.approverSelectUserSearch('aaron');
				await Approvals.approverSelectFirstOption();

				assert.notOk(
					Approvals.approverSelectUserSubmitDisabled,
					'Submit button is enabled after selecting a user'
				);
			});

			test('should create approval group successfully', async function (assert) {
				const successFlashSpy = spyFlashMessage('success');
				setupEmptyApprovalChains(this.server);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.approvalHistoryBtn.click();
				await postIncidentReport.pirApprovalHistoryModal.requestApprovalGroupBtn.click();
				await Approvals.requestGroupApproval();
				await createApprovalGroup(this, 'New approval group');

				assert.ok(
					successFlashSpy.calledOnceWithExactly(
						this.intl.t('fs.common.approval.group_created')
					),
					'Approval group is created successfully'
				);
				assert.notOk(
					postIncidentReport.createApprovalGroupModal.isVisible,
					'create approval group modal is not visible'
				);
			});

			test('should render approval chain after creation', async function (assert) {
				setupEmptyApprovalChains(this.server);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.approvalHistoryBtn.click();
				await postIncidentReport.pirApprovalHistoryModal.requestApprovalGroupBtn.click();
				await Approvals.requestGroupApproval();
				await createApprovalGroup(this, 'New approval group');

				assert.equal(
					Approvals.approvalChainContainer,
					1,
					'Rendered approval chain'
				);
			});

			test('should close approval history modal', async function (assert) {
				setupEmptyApprovalChains(this.server);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.approvalHistoryBtn.click();
				await postIncidentReport.pirApprovalHistoryModal.header.closeBtn.click();

				assert.notOk(
					postIncidentReport.pirApprovalHistoryModal.isVisible,
					'pir approval history modal is not visible'
				);
			});
		});

		// ========================================
		// 6. UPDATE REQUEST FOR PUBLISHED PIR
		// ========================================
		module('Update Request for Published PIR', function () {
			test('should show update request confirmation modal', async function (assert) {
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['approved'],
					PIR_STATE.published
				);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.approvalHistoryBtn.click();
				await postIncidentReport.pirApprovalHistoryModal.updateRequestBtnClick();

				assert.ok(
					postIncidentReport.actionConfirmationModal.isVisible,
					'action confirmation modal is visible'
				);
				assert.equal(
					postIncidentReport.actionConfirmationModal.header.text,
					this.intl.t(
						'fs.tickets.post_incident_report.update_approval.request_for_approval'
					),
					'confirmation modal title is correct'
				);
				assert.equal(
					postIncidentReport.actionConfirmationModal.body.text,
					this.intl.t(
						'fs.tickets.post_incident_report.update_approval.request_for_approval_description'
					),
					'confirmation modal description is correct'
				);
			});

			test('should open approval group modal after confirmation', async function (assert) {
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['approved'],
					PIR_STATE.published
				);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.approvalHistoryBtn.click();
				await postIncidentReport.pirApprovalHistoryModal.updateRequestBtnClick();
				await postIncidentReport.actionConfirmationModal.footer.continueBtn.click();

				assert.ok(
					postIncidentReport.createApprovalGroupModal.isVisible,
					'create approval group modal is visible'
				);
			});

			test('should create first approval group successfully', async function (assert) {
				const successFlashSpy = spyFlashMessage('success');
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['approved'],
					PIR_STATE.published
				);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.approvalHistoryBtn.click();
				await postIncidentReport.pirApprovalHistoryModal.updateRequestBtnClick();
				await postIncidentReport.actionConfirmationModal.footer.continueBtn.click();

				await createApprovalGroup(this, 'First approval group');

				assert.ok(
					successFlashSpy.calledOnceWithExactly(
						this.intl.t('fs.common.approval.group_created')
					),
					'First approval group is created successfully'
				);
				assert.notOk(
					postIncidentReport.createApprovalGroupModal.isVisible,
					'create approval group modal is not visible'
				);
			});

			test('should update existing approval chain (if branch)', async function (assert) {
				const successFlashSpy = spyFlashMessage('success');
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['approved'],
					PIR_STATE.published
				);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.approvalHistoryBtn.click();
				await postIncidentReport.pirApprovalHistoryModal.updateRequestBtnClick();
				await postIncidentReport.actionConfirmationModal.footer.continueBtn.click();

				// Use existing chain ID from fixtures to trigger the IF branch (update existing)
				await createApprovalGroup(this, 'Updated existing chain', 0); // Uses approvalChains[0] with ID 73

				assert.ok(
					successFlashSpy.calledOnceWithExactly(
						this.intl.t('fs.common.approval.group_created')
					),
					'Existing approval chain is updated successfully (if branch)'
				);
			});

			test('should create new approval chain (else branch)', async function (assert) {
				const successFlashSpy = spyFlashMessage('success');
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['approved'],
					PIR_STATE.published
				);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.approvalHistoryBtn.click();
				await postIncidentReport.pirApprovalHistoryModal.updateRequestBtnClick();
				await postIncidentReport.actionConfirmationModal.footer.continueBtn.click();

				// Use a completely new chain ID to trigger the ELSE branch (create new)
				await createApprovalGroup(this, 'Brand new chain', 1, 999); // Uses new ID 999

				assert.ok(
					successFlashSpy.calledOnceWithExactly(
						this.intl.t('fs.common.approval.group_created')
					),
					'New approval chain is created successfully (else branch)'
				);
			});
		});

		// ========================================
		// 7. APPROVAL GROUP MANAGEMENT
		// ========================================
		module('Approval Group Management', function () {
			test('should open edit approval group modal', async function (assert) {
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['requested']
				);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.approvalHistoryBtn.click();
				await FormFields.selectBasicDropdown(
					'approval-group-more-options',
					this.intl.t('fs.common.approval.edit_group')
				);

				assert.ok(
					postIncidentReport.createApprovalGroupModal.isVisible,
					'Approval group edit modal is opened'
				);
			});

			test('should cancel individual approval successfully', async function (assert) {
				const successFlashSpy = spyFlashMessage('success');
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['requested']
				);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.approvalHistoryBtn.click();
				await FormFields.selectBasicDropdown(
					'approval-group-more-options',
					this.intl.t('fs.common.approval.edit_group')
				);

				await Approvals.approvalCancel();
				await Approvals.approvalCancelConfirm();

				assert.ok(
					successFlashSpy.calledWithExactly(
						this.intl.t('fs.common.approval.cancel_approval_success')
					),
					'Approval is cancelled successfully'
				);
			});

			test('should update approval group name successfully', async function (assert) {
				const successFlashSpy = spyFlashMessage('success');
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['requested']
				);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.approvalHistoryBtn.click();
				await FormFields.selectBasicDropdown(
					'approval-group-more-options',
					this.intl.t('fs.common.approval.edit_group')
				);

				// Update group name only
				await Approvals.fillGroupName('Updated approval group name');
				await Approvals.approvalSubmitBtn();

				assert.ok(
					successFlashSpy.calledWithExactly(
						this.intl.t('fs.common.approval.group_updated')
					),
					'Approval group name is updated successfully'
				);
				assert.notOk(
					postIncidentReport.createApprovalGroupModal.isVisible,
					'create approval group modal is not visible'
				);
			});

			test('should update approval group with member changes', async function (assert) {
				const successFlashSpy = spyFlashMessage('success');
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['requested']
				);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.approvalHistoryBtn.click();
				await FormFields.selectBasicDropdown(
					'approval-group-more-options',
					this.intl.t('fs.common.approval.edit_group')
				);

				// Update group name
				await Approvals.fillGroupName('Updated approval group');

				// Cancel existing approval
				await Approvals.approvalCancel();
				await Approvals.approvalCancelConfirm();

				// Add new approvers to make the form valid for submission
				await Approvals.approverSelectDropdown();
				await Approvals.approverSelectUserSearch('john');
				await Approvals.approverSelectFirstOption();
				await Approvals.approverSelectUserSubmit();

				// Now submit the updated group
				await Approvals.approvalSubmitBtn();

				assert.ok(
					successFlashSpy.calledWithExactly(
						this.intl.t('fs.common.approval.group_updated')
					),
					'Approval group is updated successfully with member changes'
				);
				assert.notOk(
					postIncidentReport.createApprovalGroupModal.isVisible,
					'create approval group modal is not visible'
				);
			});
		});

		// ========================================
		// 8. API ERROR HANDLING
		// ========================================
		module('API Error Handling', function () {
			test('should rollback state when publish API fails', async function (assert) {
				await setupPostIncidentReportModel.call(this);
				const originalState = this.postIncidentReportModel.state;

				this.server.put(
					'/api/_/tickets/:ticket_id/post-incident-reports/:id',
					() => {
						return new Response(500);
					}
				);

				await renderComponent();
				await postIncidentReport.footerContainer.publishBtn.click();

				assert.equal(
					this.postIncidentReportModel.state,
					originalState,
					'model state was rolled back after API error'
				);
				assert.notOk(
					this.postIncidentReportModel.hasDirtyAttributes,
					'model has no dirty attributes after rollback'
				);
			});

			test('should show failure message when loading PIR config fails', async function (assert) {
				const dangerFlashSpy = spyFlashMessage('danger');
				this.server.get('/api/_/post-incident-reports/config', () => {
					return new Response(500);
				});

				await renderComponent();
				await waitUntil(() => dangerFlashSpy.calledOnce, { timeout: 3000 });

				assert.ok(dangerFlashSpy.calledOnce, 'Failed to load config');
				assert.ok(
					dangerFlashSpy.calledWith(
						this.intl.t('fs.errors.something_went_wrong')
					),
					'Correct API failure message is shown'
				);
			});

			test('should handle delete API error', async function (assert) {
				this.server.delete(
					'/api/_/tickets/:id/post-incident-reports/:pir-id',
					() => {
						return new Response(500);
					}
				);
				const errorFlashSpy = spyFlashMessage('danger');
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['requested']
				);
				await renderComponent();

				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.moreButtonContainer.moreButtonClick();
				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.moreButtonContainer.deleteButtonClick();
				await postIncidentReport.deleteConfirmationModal.footer.deleteBtn.click();
				await waitUntil(() => errorFlashSpy.calledOnce, { timeout: 5000 });

				assert.ok(
					errorFlashSpy.calledOnceWithExactly(
						this.intl.t('fs.errors.something_went_wrong')
					),
					'Error while deleting PIR'
				);
			});

			test('should handle withdraw request API error', async function (assert) {
				this.server.put(
					'/api/_/tickets/:id/post-incident-reports/:pir-id/approval-chains/:id/cancel',
					() => {
						return new Response(500);
					}
				);
				const errorFlashSpy = spyFlashMessage('danger');
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['requested']
				);
				await renderComponent();

				await postIncidentReport.footerContainer.withdrawRequestBtn.click();
				await waitUntil(() => errorFlashSpy.calledOnce, { timeout: 3000 });

				assert.ok(
					errorFlashSpy.calledOnceWithExactly(
						this.intl.t('fs.errors.something_went_wrong')
					),
					'Error while withdrawing request for approval'
				);
			});
		});

		// ========================================
		// 9. USER INTERACTIONS
		// ========================================
		module('User Interactions', function () {
			test('should call onClose when close button is clicked', async function (assert) {
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['not_requested']
				);
				let routerService = this.owner.lookup('service:router');
				let sinon = getSinonContext();
				let transitionToStub = sinon.stub(routerService, 'transitionTo');

				await renderComponent();
				await postIncidentReport.footerContainer.closeBtnClick();

				assert.ok(
					transitionToStub.calledOnce,
					'router transitionTo was called when close button clicked'
				);
				transitionToStub.restore();
			});
		});

		module('RTS updates', function () {
			test('Updates available functionality works', async function (assert) {
				await setupPostIncidentReportModel.call(this);
				const postIncidentReportRts = this.owner.lookup(
					'service:sockets.post-incident-report-rts'
				);
				await renderComponent();
				postIncidentReportRts.messageHandler(
					NOTIFICATIONS.post_incident_report_updates
				);
				await settled();
				let EXPECTED_NOTIFICATION_MSG = this.intl.t(
					'fs.tickets.post_incident_report.refresh_message',
					{
						count: 1,
					}
				);
				assert.strictEqual(
					postIncidentReport.notification.refreshButtonLabel,
					EXPECTED_NOTIFICATION_MSG,
					'Notification refresh button label visible with count 1'
				);
				assert.ok(
					postIncidentReport.notification.refreshButton.isVisible,
					'Notification refresh button is visible'
				);
				postIncidentReportRts.messageHandler(
					NOTIFICATIONS.post_incident_report_updates
				);
				await settled();
				let EXPECTED_NOTIFICATION_COUNT_INCREASED = this.intl.t(
					'fs.tickets.post_incident_report.refresh_message',
					{
						count: 2,
					}
				);
				assert.strictEqual(
					postIncidentReport.notification.refreshButtonLabel,
					EXPECTED_NOTIFICATION_COUNT_INCREASED,
					'Notification refresh button label visible with count 2'
				);
				await postIncidentReport.notification.refreshButton.click();
				assert.notOk(
					postIncidentReport.notification.refreshButton.isVisible,
					'Notification refresh button is not visible'
				);
			});

			test('Close button in Updates available pill works', async function (assert) {
				await setupPostIncidentReportModel.call(this);
				const postIncidentReportRts = this.owner.lookup(
					'service:sockets.post-incident-report-rts'
				);
				await renderComponent();
				postIncidentReportRts.messageHandler(
					NOTIFICATIONS.post_incident_report_updates
				);
				await settled();
				assert.ok(
					postIncidentReport.notification.closeButton.isVisible,
					'Notification close button is visible'
				);
				await postIncidentReport.notification.closeButton.click();
				assert.notOk(
					postIncidentReport.notification.closeButton.isVisible,
					'Notification close button is not visible'
				);
			});

			test('Refresh button click works even when no PIR exists', async function (assert) {
				await setupPostIncidentReportModel.call(this);
				const postIncidentReportRts = this.owner.lookup(
					'service:sockets.post-incident-report-rts'
				);

				let sinon = getSinonContext();
				const router = this.owner.lookup('service:router');
				let transitionToStub = sinon.stub(router, 'transitionTo');

				await renderComponent();

				set(this.ticketModel, 'postIncidentReportId', null);
				postIncidentReportRts.messageHandler(
					NOTIFICATIONS.post_incident_report_updates
				);
				await settled();

				assert.ok(
					postIncidentReport.notification.refreshButton.isVisible,
					'Notification refresh button is visible'
				);

				await postIncidentReport.notification.refreshButton.click();
				await settled();

				assert.ok(
					transitionToStub.calledOnce,
					'router transitionTo was called when close button clicked'
				);
				assert.notOk(
					postIncidentReport.notification.refreshButton.isVisible,
					'Notification refresh button is not visible'
				);
			});

			test('routeWillChange event triggers beforeUnloadListener and destroyRTS', async function (assert) {
				await setupPostIncidentReportModel.call(this);

				let sinon = getSinonContext();
				const postIncidentReportWrapperRts = this.owner.lookup(
					'service:sockets.post-incident-report-details-rts'
				);
				const router = this.owner.lookup('service:router');

				const closeRTSConnectionStub = sinon.stub(
					postIncidentReportWrapperRts,
					'closeRTSConnection'
				);
				const routerOffStub = sinon.stub(router, 'off');
				const removeEventListenerStub = sinon.stub(
					window,
					'removeEventListener'
				);

				await renderComponent();

				router.trigger('routeWillChange');

				await new Promise((resolve) => setTimeout(resolve, 50));
				assert.ok(
					closeRTSConnectionStub.called,
					'closeRTSConnection should be called when routeWillChange fires'
				);

				assert.ok(
					routerOffStub.called,
					'router.off should be called to remove routeWillChange listener'
				);

				assert.ok(
					removeEventListenerStub.called,
					'window.removeEventListener should be called to remove beforeunload listener'
				);
			});
		});

		module('Edit Post Incident Report subject', function () {
			test('should edit and update the subject of post incident report', async function (assert) {
				const successFlashSpy = spyFlashMessage('success');
				const EXPECTED_TOASTER_MSG = t(
					'fs.tickets.post_incident_report.edit_report_modal_success'
				);
				await renderComponent();
				assert.ok(
					postIncidentReport.pirDetailsContainer.headerContainer.leftSection
						.subject.editBtn.isVisible,
					'Edit button is visible'
				);
				await postIncidentReport.pirDetailsContainer.headerContainer.leftSection.subject.editBtn.click();

				// Assert
				assert.ok(
					postIncidentReport.editSubjectModal.isVisible,
					'Edit subject modal is visible'
				);
				assert.equal(
					postIncidentReport.editSubjectModal.title.text,
					t('fs.tickets.post_incident_report.edit_report_modal_subject'),
					'Edit subject modal title is correct'
				);
				await postIncidentReport.editSubjectModal.form.editField.input.fillIn(
					'Test Report'
				);
				await postIncidentReport.editSubjectModal.footer.saveBtn.click();
				assert.ok(
					successFlashSpy.calledOnceWithExactly(EXPECTED_TOASTER_MSG),
					'PIR subject updated successfully'
				);
			});

			test('should close the edit subject modal on cancel', async function (assert) {
				await renderComponent();
				await postIncidentReport.pirDetailsContainer.headerContainer.leftSection.subject.editBtn.click();

				// Assert
				await postIncidentReport.editSubjectModal.form.editField.input.fillIn(
					'Test Report'
				);
				await postIncidentReport.editSubjectModal.footer.cancelBtn.click();
				assert.notOk(
					postIncidentReport.editSubjectModal.isVisible,
					'Edit subject modal is not visible'
				);
			});

			test('should display an error when a PIR with the same name already exists', async function (assert) {
				this.server.duplicateError = true;
				const dangerFlashSpy = spyFlashMessage('danger');
				const EXPECTED_TOASTER_MSG = t(
					'fs.tickets.post_incident_report.errors.duplicate_value'
				);
				await renderComponent();
				await postIncidentReport.pirDetailsContainer.headerContainer.leftSection.subject.editBtn.click();

				// Assert
				await postIncidentReport.editSubjectModal.form.editField.input.fillIn(
					'Test Report duplicate'
				);
				await postIncidentReport.editSubjectModal.footer.saveBtn.click();
				assert.ok(
					dangerFlashSpy.calledOnceWithExactly(EXPECTED_TOASTER_MSG),
					'Throw duplicate value error'
				);
			});
		});

		module('Shere post incident report', function (hooks) {
			// Setup stubs needed for MFE (module federation) loading
			hooks.beforeEach(function () {
				this.reactComponentStub = new StubReactComponent();
			});
			// // Restore global stubs after each test
			hooks.afterEach(function () {
				this.reactComponentStub.restore();
			});
			test('should open PIR share sider', async function (assert) {
				const successFlashSpy = spyFlashMessage('success');
				const errorFlashSpy = spyFlashMessage('danger');
				await setupPostIncidentReportModel.call(
					this,
					APPROVAL_ID_BY_KEY['approved'],
					PIR_STATE.published
				);
				await renderComponent();
				const selectorId =
					REACT_COMPONENTS_MAP.postIncidentReport.shareSlider.selectorId;
				await mountReactComponentForSelector(selectorId);
				await postIncidentReport.pirDetailsContainer.headerContainer.rightSection.shareButtonClick();

				const props = this.reactComponentStub.capturedProps;
				assert.ok(props, 'Props were passed to the React component');
				assert.ok(props.onOpenChange, 'onOpenChange callback is passed');

				props.onOpenChange({
					type: 'success',
					text: 'test success message',
				});
				assert.ok(
					successFlashSpy.calledWithExactly('test success message'),
					'Test success message is shown'
				);
				props.onOpenChange({
					type: 'danger',
					text: 'test error message',
				});
				assert.ok(
					errorFlashSpy.calledWithExactly('test error message'),
					'Test error message is shown'
				);
			});
		});
	}
);
