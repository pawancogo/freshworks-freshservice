import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { setProperties } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import postIncidentReport from 'freshservice/tests/pages/components/module-tickets/post-incident-report';
import Approvals from 'freshservice/tests/pages/components/ui-components/approvals/approvals';
import { APPROVAL_ID_BY_KEY } from 'freshservice/constants/common/approvals';
import NOTIFICATIONS from 'freshservice/tests/data/mock-rts-notifications-for-entity-details';

async function setupModel(approvalStatus = APPROVAL_ID_BY_KEY['not_requested']) {
	const adapterOptions = {
		ticketId: this.model.id,
	};
	let postIncidentReportResponse = this.server.createList(
		'post-incident-report',
		1,
		{ ticketId: this.model.id, approval_status: approvalStatus }
	);
	set(this.model, 'postIncidentReportId', postIncidentReportResponse[0].id);
	await this.store.findRecord('post-incident-report', '1', {
		adapterOptions,
	});
	}

module(
	'Integration | Component | Module-tickets/Details/post-incident-report',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			stubCurrentAccount();
			stubCurrentUser({
				scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties'] },
			});
			this.store = this.owner.lookup('service:store');
			this.server.loadFixtures('tickets');
			const mockTicket = await this.store.findRecord('ticket', 37);

			// Mock parent ticket
			let workspace = this.server.create('workspace');
			let parentTicket = this.server.create('ticket', {
				workspace_id: workspace.id,
			});
			this.server.get('/api/_/tickets/:id/parent_ticket', () => ({
				parent_ticket: parentTicket,
			}));
			setProperties(this, {
				model: mockTicket,
				sinon: getSinonContext(),
			});
		});

		test('it should render Post incident report widget', async function (assert) {
			set(this.model, 'postIncidentReportId', null);
			await render(
				hbs`<ModuleTickets::Details::PostIncidentReport @ticketModel = {{this.model}} />`
			);
			assert.ok(
				postIncidentReport.postIncidentReportContainer.isVisible,
				'post incident report container exist'
			);
			assert.ok(
				postIncidentReport.postIncidentReportIcon.isVisible,
				'post incident report icon exist'
			);
			assert.ok(
				postIncidentReport.postIncidentReportTitle.isVisible,
				'post incident report title exist'
			);
			assert.ok(
				postIncidentReport.createReportButton.isPresent,
				'create report button is present'
			);
		});

		test('it should change the url to create post incidnt report', async function (assert) {
			await setupModel.call(this);
			await render(
				hbs`<ModuleTickets::Details::PostIncidentReport @ticketModel = {{this.model}} />`
			);
			assert.equal(
				postIncidentReport.postIncidentReportTitle.text,
				this.intl.t('fs.tickets.post_incident_report.title')
			);
			assert.ok(
				postIncidentReport.reportId.isPresent,
				'post incident report id is present'
			);
			assert.ok(
				postIncidentReport.reportState.isPresent,
				'post incident report state is present'
			);
			assert.notOk(
				postIncidentReport.createReportButton.isPresent,
				'create report button is not present'
			);
		});

		test('it pushes payload when freddy is enabled', async function(assert) {
			await setupModel.call(this);
			let pushPayloadStub = this.sinon.stub(this.store, 'pushPayload');
			await render(
				hbs`<ModuleTickets::Details::PostIncidentReport @ticketModel = {{this.model}} />`
			);
			assert.ok(pushPayloadStub.calledOnce, 'pushPayload should be called once');
			pushPayloadStub.restore();
		});

		test('render approval actions when approval status is requested', async function (assert) {
			await setupModel.call(this, APPROVAL_ID_BY_KEY['requested']);
			await render(
				hbs`<ModuleTickets::Details::PostIncidentReport @ticketModel = {{this.model}} />`
			);
			assert.ok(
				postIncidentReport.approvalActions.isVisible,
				'approval actions are visible'
			);
			assert.ok(
				postIncidentReport.approvalActions.approveBtn.isVisible,
				'approve button is visible'
			);
			assert.ok(
				postIncidentReport.approvalActions.rejectBtn.isVisible,
				'reject button is visible'
			);
			await postIncidentReport.approvalActions.approveBtn.click();

			await Approvals.fillRemark('approved');
			await Approvals.remarkSubmitBtn();
			assert.notOk(
				postIncidentReport.approvalActions.isVisible,
				'approval actions are not visible'
			);
		});

		test('render approval status when approval status is not requested', async function (assert) {
			await setupModel.call(this);
			await render(
				hbs`<ModuleTickets::Details::PostIncidentReport @ticketModel = {{this.model}} />`
			);
			assert.notOk(
				postIncidentReport.approvalActions.isVisible,
				'approval actions are not visible'
			);
			assert.ok(
				postIncidentReport.approvalStatus.isVisible,
				'approval status is visible'
			);
			assert.equal(
				postIncidentReport.approvalStatus.text,
				this.intl.t('fs.tickets.post_incident_report.state.draft'),
				'approval status is draft'
			);
		});

		test('Updates available functionality works', async function (assert) {
			await setupModel.call(this);
			const postIncidentReportRts = this.owner.lookup(
				'service:sockets.post-incident-report-rts'
			);
			await render(
				hbs`<ModuleTickets::Details::PostIncidentReport @ticketModel = {{this.model}} />`
			);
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
			await setupModel.call(this);
			const postIncidentReportRts = this.owner.lookup(
				'service:sockets.post-incident-report-rts'
			);
			await render(
				hbs`<ModuleTickets::Details::PostIncidentReport @ticketModel = {{this.model}} />`
			);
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
			await setupModel.call(this);
			const postIncidentReportRts = this.owner.lookup(
				'service:sockets.post-incident-report-rts'
			);

			await render(
				hbs`<ModuleTickets::Details::PostIncidentReport @ticketModel = {{this.model}} />`
			);
			set(this.model, 'postIncidentReportId', null);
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
			assert.notOk(
				postIncidentReport.notification.refreshButton.isVisible,
				'Notification refresh button is not visible'
			);
		});
	}
);
