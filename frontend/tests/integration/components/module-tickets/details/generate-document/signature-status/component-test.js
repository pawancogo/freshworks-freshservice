import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render, click, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import sinon from 'sinon';
import workspace from "freshservice/utils/workspace";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import TimeUtil from 'freshservice/utils/time-util';
import SignatureStatus from 'freshservice/tests/pages/components/module-tickets/details/generate-document/signature-status/signature-status';

const ESM_TEST_USER = {
	privileges: ['service_catalog'],
	userData: {
		privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23] }
	}
};
const ESM_TEST_ACCOUNT = {
	temp_features: [],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8,
	dateFormat: 2, // US Date format
	timeFormat: '12h'
};

const SELECTORS = {
	firstSigneeEle: '[data-test-id="ui-modal-body"] [data-test-id="signature-status-item"]:nth-child(1)'
}

module('Integration | Component | module-tickets/details/generate-document/signature-status/component', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function(assert) {
		this.server.loadFixtures('tickets', 'requested-items', 'requesters');

		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubRouter();

		set(this, 'store', this.owner.lookup('service:store'));
		this.intl = this.owner.lookup('service:intl');
		set(this, 'currentAccount', this.owner.lookup('service:current-account'));
		set(this, 'currentUser', this.owner.lookup('service:current-user'));
		this.router = this.owner.lookup('service:router');
		this.dateTimeFormats = this.owner.lookup('service:dateTimeFormats');
		this.moment = this.owner.lookup('service:moment');

		set(this, 'sinon', getSinonContext());
		this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8');

		this.store.pushPayload(workspaceListData);
		await this.store.findAll('workspace');
		let wsRecord = this.store.peekRecord('workspace', 8);
		this.server.create('workspace', { id: 8, name: wsRecord.name });
		this.serviceRequest = await this.store.findRecord('ticket', 13);
		this.requester = await this.store.findRecord('requester', 1);
		this.serviceRequest.set('requester', this.requester);
		this.serviceRequest.set('workspaceId', 8);
		this.reqItem = await this.store.findRecord('requested-item', 11);
		this.reqItem.set('ticket', this.serviceRequest);
		this.refreshDocumentStatusSpy = sinon.spy();
		this.setProperties({
			activeDocument: { id: 1, status: 'signature_awaiting' },
			refreshDocumentStatus: this.refreshDocumentStatusSpy
		});

		this.setEsignProcessStatus = () => {
			assert.ok('The set esing process status method is invoked to handle the view-mode of generate document btn');
		}
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleTickets::Details::GenerateDocument::SignatureStatus
				@serviceRequest        = {{this.serviceRequest}}
				@setEsignProcessStatus = {{this.setEsignProcessStatus}}
				@reqItem               = {{this.reqItem}}
				@activeDocument        = {{this.activeDocument}}
				@isSignRequestSuccess  = {{true}}
				@refreshDocumentStatus = {{this.refreshDocumentStatus}}
			/>
		`);
	}

	test('Signature status: Email reminder failure toaster shown', async function(assert) {
		let failureToastrSpy = spyFlashMessage("danger");
		this.server.isEmailFailureError = true;

		await renderComponent();

		await SignatureStatus.viewStatus();
		await SignatureStatus.rows[0].activityCell.sendReminderBtn.click();
		assert.ok(failureToastrSpy.calledOnce, 'Email Remainder failed to sent');
	});

	test('Signature status: Awaiting Signatures', async function(assert) {
		let successToastrSpy = spyFlashMessage('success');

		await renderComponent();

		await SignatureStatus.viewStatus();
		assert.ok(SignatureStatus.signatureActivityModal, 'Signature activity modal is displayed');
		assert.equal(SignatureStatus.rows.length, 2, '2 signature requests sent');
		// Signee 1
		assert.equal(SignatureStatus.rows[0].statusCell.text, this.intl.t('fs.module_admin.document_templates.sign_status.awaiting_signature'), 'Signee 1 signature status is awaiting');
		assert.ok(SignatureStatus.rows[0].activityCell.signeeOtherStates, 'Signee 1 remainder button tooltip is visible');
		await SignatureStatus.rows[0].activityCell.reminderBtnContainer.hover();
		await settled();
		
		const signee1TooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
		assert.ok(signee1TooltipElement, 'Signee 1 remainder button tooltip is visible');
		
		await SignatureStatus.rows[0].activityCell.sendReminderBtn.click();
		assert.ok(successToastrSpy.calledOnce, 'Email Remainder sent');
		
		// Signee 2
		assert.equal(SignatureStatus.rows[1].statusCell.text, this.intl.t('fs.module_admin.document_templates.sign_status.awaiting_signature'), 'Signee 2 signature status is awaiting');
		assert.ok(SignatureStatus.rows[1].activityCell.sendReminderBtn.isDisabled, 'Second signee reminder button was disabled');
		await SignatureStatus.rows[1].activityCell.reminderBtnContainer.hover();
		await settled();

		const signee2TooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
		assert.ok(signee2TooltipElement, 'Signee 2 remainder button tooltip is visible');

		assert.ok(SignatureStatus.cancelSignaturesBtn.isVisible, 'Cancel signatures button is visible');
	});

	test('Signature status: Rejected Signatures', async function(assert) {
		this.server.isDeclined = true;
		await renderComponent();

		await SignatureStatus.viewStatus();
		assert.ok(SignatureStatus.signatureActivityModal, 'Signature activity modal is displayed');
		assert.ok(SignatureStatus.signRejectedBannerShown, 'Signature rejected banner is shown');
		// Signee 1
		assert.equal(SignatureStatus.rows[0].statusCell.text, this.intl.t('fs.module_admin.document_templates.sign_status.declined'), 'Signee 1 signature status is declined');
		assert.ok(SignatureStatus.rows[0].activityCell.signeeRejectedData.isVisible, 'Signee 1 rejected date time is visible');
		assert.ok(SignatureStatus.rows[0].activityCell.rejectedReasion.isVisible, 'Signee 1 rejected reason is visible');
		assert.notOk(SignatureStatus.rows[0].activityCell.reminderBtnContainer.isVisible, 'Signee 1 reminder button container is not visible');
		// Signee 2
		assert.ok(SignatureStatus.rows[1].activityCell.sendReminderBtn.isDisabled, 'Second signee reminder button was disabled');

		assert.notOk(SignatureStatus.cancelSignaturesBtn.isVisible, 'Cancel signatures button is not visible');
	});

	test('Signature status: 1 Completed signature', async function(assert) {
		this.server.isSigned = true;
		await renderComponent();

		await SignatureStatus.viewStatus();
		assert.ok(SignatureStatus.signatureActivityModal, 'Signature activity modal is displayed');
		// Signee 1
		assert.equal(SignatureStatus.rows[0].statusCell.text, this.intl.t('fs.module_admin.document_templates.sign_status.signed'), 'Signee 1 signature status is completed');
		assert.notOk(SignatureStatus.rows[0].activityCell.reminderBtnContainer.isVisible, 'Signee 1 reminder button container is not visible');
		// Signee 2
		assert.equal(SignatureStatus.rows[1].statusCell.text, this.intl.t('fs.module_admin.document_templates.sign_status.awaiting_signature'), 'Signee 2 signature status is pending');
		assert.ok(SignatureStatus.rows[1].activityCell.reminderBtnContainer.isVisible, 'Signee 2 reminder button container is visible');

		assert.ok(SignatureStatus.cancelSignaturesBtn.isVisible, 'Cancel signatures button is visible');
	});

	test('Signature status: All Completed signature', async function(assert) {
		this.server.isFullfilled = true;
		await renderComponent();

		await SignatureStatus.viewStatus();
		assert.ok(SignatureStatus.signatureActivityModal, 'Signature activity modal is displayed');
		// Signee 1
		assert.equal(SignatureStatus.rows[0].statusCell.text, this.intl.t('fs.module_admin.document_templates.sign_status.signed'), 'Signee 1 signature status is completed');
		assert.notOk(SignatureStatus.rows[0].activityCell.reminderBtnContainer.isVisible, 'Signee 1 reminder button container is not visible');
		// Signee 2
		assert.equal(SignatureStatus.rows[1].statusCell.text, this.intl.t('fs.module_admin.document_templates.sign_status.signed'), 'Signee 2 signature status is completed');
		assert.notOk(SignatureStatus.rows[1].activityCell.reminderBtnContainer.isVisible, 'Signee 2 reminder button container is not visible');

		assert.notOk(SignatureStatus.cancelSignaturesBtn.isVisible, 'Cancel signatures button is visible');
	});

	test('Signature status: 1 Expired signature', async function(assert) {
		this.set('activeDocument', { id: 1, status: 'signature_expired', expired_at: 1696758226 });

		await renderComponent();

		await SignatureStatus.viewStatus();
		assert.ok(SignatureStatus.signatureActivityModal, 'Signature activity modal is displayed');
		assert.ok(SignatureStatus.signExpiredBannerShown, 'Signature expired banner is shown');
		// Signee 1
		assert.equal(SignatureStatus.rows[0].statusCell.text, this.intl.t('fs.module_admin.document_templates.sign_status.awaiting_signature'), 'Signee 1 signature status is expired');
		assert.notOk(SignatureStatus.rows[0].activityCell.reminderBtnContainer.isVisible, 'Signee 1 reminder button container is not visible');
		// Signee 2
		assert.equal(SignatureStatus.rows[1].statusCell.text, this.intl.t('fs.module_admin.document_templates.sign_status.awaiting_signature'), 'Signee 2 signature status is completed');
		assert.notOk(SignatureStatus.rows[1].activityCell.reminderBtnContainer.isVisible, 'Signee 2 reminder button container is not visible');

		assert.notOk(SignatureStatus.cancelSignaturesBtn.isVisible, 'Cancel signatures button is not visible');
	});

	test('Signature status: Cancelled signature', async function(assert) {
		this.set('activeDocument', { id: 1, status: 'signature_cancelled', cancelled_at: 1696758226, cancelled_by: { id: 1, name: 'Jack'} });

		await renderComponent();

		await SignatureStatus.viewStatus();
		assert.ok(SignatureStatus.signatureActivityModal, 'Signature activity modal is displayed');
		assert.ok(SignatureStatus.signCancelledBannerShown, 'Signature cancelled banner is shown');
		// Signee 1
		assert.equal(SignatureStatus.rows[0].statusCell.text, this.intl.t('fs.module_admin.document_templates.sign_status.awaiting_signature'), 'Signee 1 signature status is cancelled');
		assert.notOk(SignatureStatus.rows[0].activityCell.reminderBtnContainer.isVisible, 'Signee 1 reminder button container is not visible');
		// Signee 2
		assert.equal(SignatureStatus.rows[1].statusCell.text, this.intl.t('fs.module_admin.document_templates.sign_status.awaiting_signature'), 'Signee 2 signature status is pending');
		assert.notOk(SignatureStatus.rows[1].activityCell.reminderBtnContainer.isVisible, 'Signee 2 reminder button container is not visible');

		assert.notOk(SignatureStatus.cancelSignaturesBtn.isVisible, 'Cancel signatures button is not visible');
	});

	test('Signature status: Cancel all Signatures success', async function(assert) {
		let successToastrSpy = spyFlashMessage('success');

		await renderComponent();

		await SignatureStatus.viewStatus();

		assert.ok(SignatureStatus.cancelSignaturesBtn.isVisible, 'Cancel signatures button is visible');
		await SignatureStatus.cancelSignaturesBtn.click();
		assert.ok(this.refreshDocumentStatusSpy.calledOnce, 'Active document polling is triggered');
		assert.ok(successToastrSpy.calledOnce, 'Success toastr is shown');
		assert.notOk(SignatureStatus.signatureActivityModal, 'Signature activity modal is hidden');
	});

	test('Signature status: Cancel all Signatures failure', async function(assert) {
		this.server.isCancelSignatureError = true;
		let failureToastrSpy = spyFlashMessage("danger");

		await renderComponent();

		await SignatureStatus.viewStatus();

		assert.ok(SignatureStatus.cancelSignaturesBtn.isVisible, 'Cancel signatures button is visible');
		await SignatureStatus.cancelSignaturesBtn.click();
		assert.ok(failureToastrSpy.calledOnce, 'Failure toastr is shown');
	});

	test('Signature status: Refresh signature status', async function(assert) {
		await renderComponent();

		await SignatureStatus.viewStatus();
		await SignatureStatus.refreshSignStatus();
		assert.ok(this.refreshDocumentStatusSpy.calledOnce, 'Active document polling is triggered');
	});

	test('Signature status: Signature status API fetch failure', async function(assert) {
		this.server.isSignStatusError = true;
		let failureToastrSpy = spyFlashMessage("danger");

		await renderComponent();

		await SignatureStatus.viewStatus();
		assert.ok(failureToastrSpy.calledOnce, 'Failure toastr is shown');
	});

});
