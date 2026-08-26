import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import {
	APPROVALTYPES,
	OPEN_STATUSCODE,
	APPROVALKEYBYSTATUS,
} from 'freshservice/constants/purchase-orders/details';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import POApprovalsPage from 'freshservice/tests/pages/components/module-purchase-orders/details/po-approvals'
import commonUtils from 'freshservice/utils/common';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

const MOCK_DATA = {
	purchaseOrderIds: [41],
	approvalLevelIds: [1, 2, 3],
	randomTexts: 'Freshdesk tools',
}

const TEST_USER = {
	privileges: ['create_and_edit_purchase_orders'],
};

async function renderComponent(thisRef, properties = {}) {
	const purchaseOrder = properties.purchaseOrder || await thisRef.store.findRecord('purchaseOrder', MOCK_DATA.purchaseOrderIds[0]);
	const purchaseOrderFields = properties.purchaseOrderFields || await thisRef.store.findAll('purchaseOrderField');

	setProperties(thisRef, {
		model: { purchaseOrder, purchaseOrderFields },
	});
	await render(hbs`<ModulePurchaseOrders::Details::PoApprovals @model={{this.model}} />`);
}

const getApprovalResponse = (id, status = OPEN_STATUSCODE, levels = []) => ({
	id,
	status,
	current_level: levels.length,
	levels: levels,
})

const mockApprovalsApi = (thisRef, { status, levelId, levels = [] }) => {
	const approvalLevels = levelId ? [thisRef.server.db.purchaseOrderApprovalLevels.find(levelId)] : levels;
	thisRef.server.get('/api/_/purchase_orders/:id/approvals', (schema, request) =>
		getApprovalResponse(+request.params.id, status, approvalLevels));
}

module('Integration | Component | module-purchase-orders | details | approvals tab', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount({
			isSingleWsMode: true
		});
		setProperties(this, {
			store: this.owner.lookup('service:store'),
			fetch: this.owner.lookup('service:fetch'),
			sinon: getSinonContext(),
		});

		this.server.loadFixtures('users');
		this.server.loadFixtures('purchase-order-approval-levels');

		mockApprovalsApi(this, {});
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
	});

	test('Should render approvals tab with initial elements', async function (assert) {

		await renderComponent(this);

		assert.equal(
			POApprovalsPage.noApprovalsDescriptionText,
			this.intl.t('fs.purchase_orders.details.approvals_tab.approval_desc'),
			"Should show proper description for empty approvals",
		);
		assert.ok(POApprovalsPage.isRequestApprovalBtnVisible, "Request approvals button should be visible");
		assert.ok(POApprovalsPage.isReceiveItemsBtnDisabled, "Request approvals button should be disabled");
		assert.notOk(POApprovalsPage.approvalForm.isVisible, "Approval Form should not be visible");
	});

	test('Should toggle request approvals form wrapper', async function (assert) {
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await POApprovalsPage.clickRequestApprovalBtn();
		assert.ok(POApprovalsPage.approvalForm.isVisible, "Approval Form should be visible");
		assert.ok(POApprovalsPage.approvalForm.isApproversAutocompleteVisible, "Approvers autocomplete should be visible");
		assert.ok(POApprovalsPage.approvalForm.isApprovalDropdownVisible, "Approval dropdown should be visible");
		assert.ok(POApprovalsPage.approvalForm.isApprovalDropdownDisabled, "Approval dropdown should be disabled");
		assert.ok(POApprovalsPage.approvalForm.isRequestBtnVisible, "Request button should be visible");
		assert.ok(POApprovalsPage.approvalForm.isCancelBtnVisible, "Cancel button should be visible");

		await POApprovalsPage.approvalForm.cancelApproval();
		assert.notOk(POApprovalsPage.approvalForm.isVisible, "Approval Form should be hidden on cancel");
	});

	test('Should enable approval type dropdown, if at least 2 approvers are selected', async function (assert) {
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await POApprovalsPage.clickRequestApprovalBtn();

		await FormFields.autocompleteSelectMultiple('approvers', MOCK_DATA.randomTexts, 0);
		assert.ok(POApprovalsPage.approvalForm.isApprovalDropdownDisabled, "Approval type dropdown should be disabled for single approver");
		await FormFields.autocompleteSelectMultiple('approvers', MOCK_DATA.randomTexts, 0);
		assert.notOk(POApprovalsPage.approvalForm.isApprovalDropdownDisabled, "Approval type dropdown should be enabled for multi approvers");

		await POApprovalsPage.approvalForm.openApprovalOption();
		const EXPECTED_APPROVAL_OPTIONS = Object.keys(APPROVALTYPES).map((key) => this.intl.t(APPROVALTYPES[key].value));
		const renderedApprovalOptions = POApprovalsPage.approvalForm.approvalOptions.map((elem) => elem.text.trim());
		assert.deepEqual(
			renderedApprovalOptions,
			EXPECTED_APPROVAL_OPTIONS,
			"Should render proper approval type options",
		);
	});

	test('Should auto select approval-type dropdown using current level approval type', async function (assert) {
		const approvalLevel = this.server.db.purchaseOrderApprovalLevels[1];
		mockApprovalsApi(this, { levels: [approvalLevel] });

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await POApprovalsPage.clickRequestApprovalBtn();

		const EXPECTED_SELECTED_APPROVAL_TYPE = this.intl.t(APPROVALTYPES[approvalLevel.approval_type].value);
		const renderedSelectedApprovalType = await FormFields.getBasicDropdownSelectedText('po-approval-dd');
		assert.equal(renderedSelectedApprovalType, EXPECTED_SELECTED_APPROVAL_TYPE);
	});

	test('Should send PO for approval successfully', async function (assert) {
		const showRoute = this.owner.lookup('route:purchase_orders.show');
		this.sinon.stub(showRoute, 'refresh');
		const successFlash = spyFlashMessage('success');

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		const mockRequest = this.sinon.fake(() => getApprovalResponse(this.model.purchaseOrder.id));
		this.server.patch('/api/_/purchase_orders/:id/send_for_approval', mockRequest);

		//select approvers
		await POApprovalsPage.clickRequestApprovalBtn();
		await FormFields.autocompleteSelectMultiple('approvers', MOCK_DATA.randomTexts, 0);
		await FormFields.autocompleteSelectMultiple('approvers', MOCK_DATA.randomTexts, 0);
		//select approval type
		let approvalTypeId = parseInt(Object.keys(APPROVALTYPES)[0]);
		let approvalTypeValue = this.intl.t(APPROVALTYPES[approvalTypeId].value);
		await FormFields.selectBasicDropdown('po-approval-dd', approvalTypeValue);
		await POApprovalsPage.approvalForm.submitForApproval();

		assert.ok(mockRequest.calledOnce, "send_for_approval api should be called once");
		const requesters = await this.fetch.request('search/autocomplete/requesters');
		const EXPECTED_REQUEST_BODY = {
			approvers_ids: requesters.results.slice(0, 2).map(({ id }) => id),
			approval_type: approvalTypeId
		};
		assert.deepEqual(
			mockRequest.lastArg.requestBody,
			JSON.stringify(EXPECTED_REQUEST_BODY),
			"Should call send_for_approval api with proper payload",
		);
		assert.ok(successFlash.calledOnce, "Success flash should be called once");
	});

	test('Should show error flash when send_for_approval api fails', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		stubCurrentUser(TEST_USER);
		this.server.patch('/api/_/purchase_orders/:id/send_for_approval', {}, 500);

		await renderComponent(this);

		//select approvers
		await POApprovalsPage.clickRequestApprovalBtn();
		await FormFields.autocompleteSelectMultiple('approvers', MOCK_DATA.randomTexts, 0);
		await POApprovalsPage.approvalForm.submitForApproval();

		assert.ok(errorFlash.calledOnce, "Error flash should be called once");
	});

	test('Should disable Request approvals button, if add-approval action is not allowed', async function (assert) {
		const purchaseOrder = await this.store.findRecord('purchaseOrder', MOCK_DATA.purchaseOrderIds[0]);
		purchaseOrder.statusActions.addApproval = false;
		stubCurrentUser(TEST_USER);

		await renderComponent(this, { purchaseOrder });
		assert.ok(POApprovalsPage.isRequestApprovalBtnDisabled, "Request approvals button should not be visible");
	});

	test('Should click username on cards and open details page', async function (assert) {
		const level = this.server.db.purchaseOrderApprovalLevels.find(MOCK_DATA.approvalLevelIds[0]);
		mockApprovalsApi(this, { levels: [level] });
		this.sinon.stub(commonUtils, 'openUrl');

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await POApprovalsPage.approvalCards[0].clickApproverFullName();

		assert.ok(commonUtils.openUrl.calledOnce, "openUrl function was called once")
		assert.deepEqual(
			commonUtils.openUrl.getCall(0).args,
			['users', level.approvals[0].user_id, true],
			"openUrl function was called with proper arguments",
		);
	});

	test('Should show approve & reject button on cards if approval request belongs to current user, while reminder & cancel otherwise.', async function (assert) {
		mockApprovalsApi(this, { levelId: MOCK_DATA.approvalLevelIds[2] });

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		assert.ok(POApprovalsPage.approvalCards[0].isApproveBtnVisible, "Approve button should be visible as approval card belongs to current user");
		assert.ok(POApprovalsPage.approvalCards[0].isRejectBtnVisible, "Reject button should be visible as approval card belongs to current user");

		assert.ok(POApprovalsPage.approvalCards[1].isSendReminderBtnVisible, "Send reminder button should be visible as approval card does not belong to current user");
		assert.ok(POApprovalsPage.approvalCards[1].isCancelBtnVisible, "Cancel button should be visible as approval card does not belong to current user");
	});


	test('Should toggle approve modal on approve btn click', async function (assert) {
		mockApprovalsApi(this, { levelId: MOCK_DATA.approvalLevelIds[2] });

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await POApprovalsPage.approvalCards[0].clickApproveBtn();

		assert.ok(POApprovalsPage.approvePopup.isVisible, "Approve modal should be visible");
		assert.ok(POApprovalsPage.approvePopup.isRemarkFieldVisible, "Remark text field should be visible");

		await POApprovalsPage.approvePopup.cancel();
		assert.notOk(POApprovalsPage.approvePopup.isVisible, "Approve modal should be hidden on cancel");
	});

	test('Should approve an approval request successfully', async function (assert) {
		const showRoute = this.owner.lookup('route:purchase_orders.show');
		this.sinon.stub(showRoute, 'refresh');
		const successFlash = spyFlashMessage('success');
		const mockRequest = this.sinon.fake.returns({});
		this.server.put('/public/approvals/token', mockRequest, 200);
		mockApprovalsApi(this, { levelId: MOCK_DATA.approvalLevelIds[2] });

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await POApprovalsPage.approvalCards[0].clickApproveBtn();
		await POApprovalsPage.approvePopup.fillRemark(MOCK_DATA.randomTexts);
		await POApprovalsPage.approvePopup.approve();

		assert.ok(mockRequest.calledOnce, "approval action api was called once");
		const EXPECTED_PAYLOAD = {
			itil_approval: {
				approval_status: APPROVALKEYBYSTATUS.approved,
				remark: MOCK_DATA.randomTexts
			},
		}
		assert.deepEqual(
			mockRequest.lastArg.requestBody,
			JSON.stringify(EXPECTED_PAYLOAD),
			"Approval action api was called with proper payload",
		);
		assert.ok(
			successFlash.calledOnceWithExactly(this.intl.t('fs.purchase_orders.details.approved_success')),
			"Success flash was called once with proper message",
		);
	});

	test('Should show error flash on approve, when approval action api fails', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		this.server.put('/public/approvals/token', {}, 500);
		mockApprovalsApi(this, { levelId: MOCK_DATA.approvalLevelIds[2] });

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await POApprovalsPage.approvalCards[0].clickApproveBtn();
		await POApprovalsPage.approvePopup.fillRemark(MOCK_DATA.randomTexts);
		await POApprovalsPage.approvePopup.approve();

		assert.ok(errorFlash.calledOnce, "Error flash was called once");
	});

	test('Should reject an approval request successfully', async function (assert) {
		const showRoute = this.owner.lookup('route:purchase_orders.show');
		this.sinon.stub(showRoute, 'refresh');
		const successFlash = spyFlashMessage('success');
		const mockRequest = this.sinon.fake.returns({});
		this.server.put('/public/approvals/token', mockRequest, 200);
		mockApprovalsApi(this, { levelId: MOCK_DATA.approvalLevelIds[2] });

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await POApprovalsPage.approvalCards[0].clickRejectBtn();
		await POApprovalsPage.rejectPopup.fillRemark(MOCK_DATA.randomTexts);
		await POApprovalsPage.rejectPopup.reject();

		assert.ok(mockRequest.calledOnce, "approval action api was called once");
		const EXPECTED_PAYLOAD = {
			itil_approval: {
				approval_status: APPROVALKEYBYSTATUS.rejected,
				remark: MOCK_DATA.randomTexts
			},
		}
		assert.deepEqual(
			mockRequest.lastArg.requestBody,
			JSON.stringify(EXPECTED_PAYLOAD),
			"Approval action api was called with proper payload",
		);
		assert.ok(
			successFlash.calledOnceWithExactly(this.intl.t('fs.purchase_orders.details.rejected_success')),
			"Success flash was called once with proper message",
		);
	});

	test('Should show error flash on reject, when approval action api fails', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		this.server.put('/public/approvals/token', {}, 500);
		mockApprovalsApi(this, { levelId: MOCK_DATA.approvalLevelIds[2] });

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await POApprovalsPage.approvalCards[0].clickRejectBtn();
		await POApprovalsPage.rejectPopup.fillRemark(MOCK_DATA.randomTexts);
		await POApprovalsPage.rejectPopup.reject();

		assert.ok(errorFlash.calledOnce, "Error flash was called once");
	});

	test('Should send reminder for an approval request', async function (assert) {
		const successFlash = spyFlashMessage('success');
		const mockRequest = this.sinon.fake();
		this.server.patch('/api/_/purchase_orders/:id/resend_approval/:approvalId', mockRequest, 200);

		const level = this.server.db.purchaseOrderApprovalLevels.find(MOCK_DATA.approvalLevelIds[2]);
		mockApprovalsApi(this, { levels: [level] })

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await POApprovalsPage.approvalCards[1].clickSendReminder();

		assert.ok(mockRequest.calledOnce, "Resend approval api was called once");
		assert.deepEqual(
			mockRequest.lastArg.params,
			{ id: this.model.purchaseOrder.id, approvalId: `${level.approvals[1].id}` },
			"Resend approval api was called with proper params",
		);

		assert.ok(
			successFlash.calledOnceWithExactly(this.intl.t('fs.purchase_orders.details.reminder_success')),
			"Success flash was called once with reminder_success message",
		);
	});

	test('Should show error flash on send reminder, if resend_approval api fails', async function (assert) {
		const errorFlash = spyFlashMessage('danger');

		this.server.patch('/api/_/purchase_orders/:id/resend_approval/:approvalId', {}, 500);
		mockApprovalsApi(this, { levelId: MOCK_DATA.approvalLevelIds[2] });

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await POApprovalsPage.approvalCards[1].clickSendReminder();
		assert.ok(errorFlash.calledOnce, "Error flash was called once on send-reminder button click");
	});

	test('Should cancel an approval request', async function (assert) {
		const showRoute = this.owner.lookup('route:purchase_orders.show');
		this.sinon.stub(showRoute, 'refresh');
		const successFlash = spyFlashMessage('success');

		const level = this.server.db.purchaseOrderApprovalLevels.find(MOCK_DATA.approvalLevelIds[2]);
		const approvalResponse = getApprovalResponse(MOCK_DATA.purchaseOrderIds[0], OPEN_STATUSCODE, [level]);
		const mockRequest = this.sinon.fake(() => approvalResponse);
		this.server.patch('/api/_/purchase_orders/:id/cancel_approval/:approvalId', mockRequest, 200);

		mockApprovalsApi(this, { levels: [level] });

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await POApprovalsPage.approvalCards[1].clickCancelBtn();

		assert.ok(mockRequest.calledOnce, "cancel_approval api was called once");
		assert.deepEqual(
			mockRequest.lastArg.params,
			{ id: this.model.purchaseOrder.id, approvalId: `${level.approvals[1].id}` },
			"cancel_approval api was called with proper params",
		);

		assert.ok(
			successFlash.calledOnceWithExactly(this.intl.t('fs.purchase_orders.details.cancel_success')),
			"Success flash was called once with cancel_approval message",
		);
	});

	test('Should show error flash on cancel, if cancel_approval api fails', async function (assert) {
		const errorFlash = spyFlashMessage('danger');

		this.server.patch('/api/_/purchase_orders/:id/cancel_approval/:approvalId', {}, 500);
		mockApprovalsApi(this, { levelId: MOCK_DATA.approvalLevelIds[2] });

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await POApprovalsPage.approvalCards[1].clickCancelBtn();
		assert.ok(errorFlash.calledOnce, "Error flash was called once on cancel button click");
	});
})
