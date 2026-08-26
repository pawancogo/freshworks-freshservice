// import { A } from '@ember/array';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { render } from '@ember/test-helpers';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

// setup
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import { APPROVAL_TYPE_BY_ID } from 'freshservice/constants/common/approvals';
import agentGroups from 'freshservice/mirage/fixtures/agents_groups';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import Approvals  from 'freshservice/tests/pages/components/ui-components/approvals/approvals';

import approvalChains from 'freshservice/mirage/fixtures/approval_chains';

const TEST_USER = {
	isAdmin: true,
	privileges: ['view_changes', 'edit_changes', 'delete_changes','edit_ticket_properties', 'admin_tasks',
		'cancel_change_approvals', 'edit_change_approval_groups', 'edit_change_approval_chains', 'edit_ticket_approval_groups', 'edit_ticket_approval_chains'
	],
	scoped_privileges: {
		0: ['view_changes', 'edit_changes', 'delete_changes', 'edit_ticket_properties', 'admin_tasks',
			'cancel_change_approvals', 'edit_change_approval_groups', 'edit_change_approval_chains', 'edit_ticket_approval_groups', 'edit_ticket_approval_chains'
		]
	}
};

const TEST_ACCOUNT = {
	publicUrlRestricted: true
};

async function renderApprovalsComponent() {
	await render(hbs`<UiComponents::CommonModule::Tabs::Approvals
    @model={{this.model}}
		@parentModel={{this.parentModel}}
    @moduleName={{this.moduleName}}
    @updateTabCount = {{this.updateTabCount}}
		@updateTabTitle = {{this.updateTabTitle}} />`);
}

async function getComponentProps(store, props = {}) {
	return {
		model: props.model || await store.findRecord('change', 1),
		moduleName: props.moduleName,
		updateTabTitle: () => { },
		updateTabCount: () => { },
		...props
	}
}

module('Integration | Component | ui-components/common-module/tabs/approvals', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		this.server.createList('cab', 5);
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures("agents");
		this.server.loadFixtures("tickets");

		this.store.pushPayload({ ...agentGroups });

		// TODO: Use factories instead
		this.server.get('/api/_/requester_groups', () => ({ "requester_groups": [{ "id": 1, "name": "Managers" }, { "id": 2, "name": "HR Team" }] }));
	});

	test('Should be able to create cab approval & user able to approve it', async function (assert) {
		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));
		await renderApprovalsComponent();

		assert.ok(Approvals.emptyStateVisible);
		await Approvals.requestApprovalBtn();
		await Approvals.requestCABApproval();

		await FormFields.selectSingleByClassName('.cab-list', 3);
		await FormFields.selectSingleByClassName('.cab-list', 2);

		await Approvals.toggleSelectAll();
		await Approvals.firstCabMember();
		await Approvals.otherCabMember();

		await Approvals.AnyoneApprovalType();
		await Approvals.everyoneApprovalType();
		await Approvals.approvalSubmitBtn();

		assert.ok(Approvals.approvalCard, 'Approval card is shown');
		await Approvals.approveApproval();
		await Approvals.fillRemark('approved');
		await Approvals.remarkSubmitBtn();

		assert.equal(Approvals.approvalStatusText, 't:fs.common.approval.status.approved:()');
	});

	test('Should be able to create cab approval & user able to reject it', async function (assert) {
		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));
		await renderApprovalsComponent();

		await Approvals.requestApprovalBtn();
		await Approvals.requestCABApproval();
		await FormFields.selectSingleByClassName('.cab-list', 2);
		await Approvals.approvalSubmitBtn();

		await Approvals.rejectApproval();
		await Approvals.fillRemark('rejected');
		await Approvals.remarkSubmitBtn();

		assert.equal(Approvals.approvalStatusText, 't:fs.common.approval.status.rejected:()');
	});


	test('Non Admin user should be able to create cab approval & cancel approval button visible - without delete_change privilege', async function (assert) {
		stubCurrentUser({
			privileges: ['view_changes', 'edit_changes', 'delete_changes'],
			scoped_privileges: { 0: ['view_changes', 'edit_changes', 'delete_changes'] }
		});

		this.server.post('/api/_/changes/:change_id/approvals', (schema, request) => {
			const data = JSON.parse(request.requestBody);
			const agentData = schema.db.agents.find("2"); //other data
			const agent = schema.create('agent', agentData);

			const approval = schema.create('approval', {
				change_id: request.params.change_id,
				level_id: 1,
				member_id: "2",
				user_id: "2",
				member: agent,
				user: agent,
				status: { id: 0, name: 'requested' },
				type: { id: data.approval_type, name: APPROVAL_TYPE_BY_ID[data.approval_type] }
			});

			return { approvals: [approval] };
		});

		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));
		await renderApprovalsComponent();

		await Approvals.requestApprovalBtn();
		await Approvals.requestCABApproval();

		await FormFields.selectSingleByClassName('.cab-list', 2);
		await Approvals.approvalSubmitBtn();
		await Approvals.approveMoreBtn();
		assert.ok(Approvals.isCancelApprovalVisible, 'Cancel Approval btn visible to the user')
		await Approvals.cancelApproval();
	});

	test('Non Admin user should be able to create cab approval & cancel approval button not visible - with  delete_change privilege', async function (assert) {
		stubCurrentUser({
			privileges: ['view_changes', 'edit_changes'],
			scoped_privileges: { 0: ['view_changes', 'edit_changes'] }
		});

		this.server.post('/api/_/changes/:change_id/approvals', (schema, request) => {
			const data = JSON.parse(request.requestBody);
			const agentData = schema.db.agents.find("2"); //other data
			const agent = schema.create('agent', agentData);

			const approval = schema.create('approval', {
				change_id: request.params.change_id,
				level_id: 1,
				member_id: "2",
				user_id: "2",
				member: agent,
				user: agent,
				status: { id: 0, name: 'requested' },
				type: { id: data.approval_type, name: APPROVAL_TYPE_BY_ID[data.approval_type] }
			});

			return { approvals: [approval] };
		});

		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));
		await renderApprovalsComponent();

		await Approvals.requestApprovalBtn();
		await Approvals.requestCABApproval();

		await FormFields.selectSingleByClassName('.cab-list', 2);
		await Approvals.approvalSubmitBtn();
		await Approvals.approveMoreBtn();
		assert.notOk(Approvals.isCancelApprovalVisible, 'Cancel Approval btn visible is not visible to the user')
	});

	test('Should be able to owner of impacted services approval & user able to approve it', async function (assert) {
		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));
		await renderApprovalsComponent();

		await Approvals.requestApprovalBtn();
		await Approvals.requestOwnerApproval();

		await Approvals.approvalSubmitBtn();

		await Approvals.approveApproval();
		await Approvals.fillRemark('approved');
		await Approvals.remarkSubmitBtn();

		assert.equal(Approvals.approvalStatusText, 't:fs.common.approval.status.approved:()');
	});

	test('Should throw 500 for CAB API', async function (assert) {
		this.server.get('/api/_/cabs', {}, 500);
		let failureToastrSpy = spyFlashMessage("danger");

		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));
		await renderApprovalsComponent();

		await Approvals.requestApprovalBtn();
		await Approvals.requestCABApproval();

		assert.ok(failureToastrSpy.called);
	});

	test('Should be able to create approval in ticket module - able to sent reminder & cancel it', async function (assert) {
		const mockTicket = await this.store.findRecord('ticket', 375);
		mockTicket.departmentId = 9083;
		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'ticket',
			model: mockTicket
		}));
		await renderApprovalsComponent();

		await Approvals.requestApprovalBtn();
		await FormFields.autocompleteSelectMultiple('approvers', 'fs', '1');
		await FormFields.autocompleteSelectMultiple('approvers', 'fs', '1');
		await FormFields.selectSingle('approvalType', 2);
		await Approvals.fillEmailContent('Desc');
		await Approvals.approvalSubmitBtn();

		assert.ok(Approvals.approverDetails);
		await Approvals.viewApprovalMessageBtn();

		assert.ok(Approvals.approvalContentVisible, 'Approval content is visible');

		await Approvals.approveMoreBtn();
		await Approvals.resendApproval();
		await Approvals.approveMoreBtn();
		await Approvals.cancelApproval();
	});

	test('Should Delegate user can able to approve it', async function (assert) {
		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));

		const agent = this.server.create('agent', {
			id: 2,
			email: "test@freshservice.com",
			value: "Test",
			name: "Support"
		});

		this.server.create('approval', {
			change_id: 1, level_id: 1, member_id: 2, user_id: 2,
			member: agent,
			user: agent,
			status: { id: 0, name: 'requested' },
			type: { id: 1, name: 'everyone' },
			delegatee: {
				id: 1,
				email: "support@freshservice.com",
				value: "Support",
				name: "Support"
			}
		})

		this.server.put("/api/_/approvals/:id", (schema, request) => {
			const id = request.params.id;
	
			const updatedApproval = schema.db.approvals.update(id, {
				approval_status: 1, status: 1,
				remark: [{
					status: 1,
					data: 'test',
					delegatee: {
						id: 1,
						name: "Support"
					}
				}]
			});
	
			return { approvals: [updatedApproval], meta: { approval_status: 1 } };
		});

		await renderApprovalsComponent();

		await Approvals.approveApproval();
		await Approvals.fillRemark('approved');
		await Approvals.remarkSubmitBtn();

		assert.equal(Approvals.approvalStatusText, 't:fs.common.approval.config.approved_by:() Support t:fs.common.approval.behalf:()');
	});

	test('In Cab Approvals, if no cab member is selected disable all radio options', async function (assert) {
		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));
		await renderApprovalsComponent();

		await Approvals.requestApprovalBtn();
		await Approvals.requestCABApproval();

		await FormFields.selectSingleByClassName('.cab-list', 3);

		await Approvals.toggleSelectAll(); //clear all agents selected
		await Approvals.firstCabMember(); //select the first agent
		await Approvals.firstCabMember(); //clears the first agent

		const disabledApprovalTypes = document.querySelectorAll('.approval-type-radio-btn input[disabled]').length
		assert.equal(disabledApprovalTypes, 4, 'All approval types are disabled');
	});

	test('Should be able to open approvals group create modal and select multiple approvers', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			temp_features: ['parallel_approvals']
		});
		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));
		await renderApprovalsComponent();
		await Approvals.requestGroupApproval();

		assert.ok(Approvals.approvalGroupModal, 'Approval group create modal is open');
		await Approvals.approverSelectDropdown();

		// Selecting CAB
		await Approvals.approverSelectCabOption();
		await Approvals.approverSelectFirstOption();
		assert.ok(Approvals.approverSelectionCab, 'A CAB is selected and it is shown below the dropdown');

		// Selecting Service Owners
		await Approvals.approverSelectDropdown();
		await Approvals.approverSelectOwnersOption();
		await Approvals.approvalGroupSelectAllCheckbox();
		assert.ok(Approvals.approverSelectionOwner, 'Service owner are selected and it is shown below the dropdown');

		await Approvals.approvalGroupRemove();
		assert.notOk(Approvals.approverSelectionCab, 'The selected CAB is removed and is no longer shown below the dropdown');
		await Approvals.approvalGroupRemove();
		assert.notOk(Approvals.approverSelectionOwner, 'The selected service owners are removed and is no longer shown below the dropdown');
	});

	test('Should disable Send button when no approvers are selected', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			temp_features: ['parallel_approvals']
		});
		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));
		await renderApprovalsComponent();
		await Approvals.requestGroupApproval();
		assert.ok(Approvals.approvalGroupModal, 'Approval group create modal is open');

		assert.ok(Approvals.approvalSubmitBtnDisabled, 'Send button is disabled when no approvers are selected');
	});

	test('Should handle adding user, unselecting, and using select all functionality correctly', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			temp_features: ['parallel_approvals']
		});
		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));
		await renderApprovalsComponent();
		await Approvals.requestGroupApproval();
		assert.ok(Approvals.approvalGroupModal, 'Approval group create modal is open');

		// Step 1: Add users from the dropdown
		await Approvals.approverSelectDropdown();
		await Approvals.approverSelectUsersOption();
		await Approvals.approverSelectUserSearch('aaron');
		await Approvals.approverSelectFirstOption();
		await Approvals.approverSelectUserSubmit();
		await Approvals.approverSelectDropdown();
		await Approvals.approverSelectUsersOption();
		await Approvals.approverSelectUserSearch('j');
		assert.notOk(Approvals.approverSelectOptionsVisible, 'Options should not be shown for queries shorter than the minimum required length');
		await Approvals.approverSelectUserSearch('jane');
		assert.ok(Approvals.approverSelectOptionsVisible, 'Options should be shown when the query meets the minimum character requirement');
		assert.ok(Approvals.approverSelectUserSubmitDisabled, 'Submit button is disabled when no user is selected');
		await Approvals.approverSelectFirstOption();
		assert.notOk(Approvals.approverSelectUserSubmitDisabled, 'Submit button is enabled after selecting a user');
		await Approvals.approverSelectUserRemove();
		assert.ok(Approvals.approverSelectUserSubmitDisabled, 'Submit button is disabled again after user selection is removed');
		assert.ok(Approvals.approverSelectionUsers, 'Users are selected and shown below the dropdown');
		// Step 2: Try submitting - button should not be disabled
		assert.notOk(Approvals.approvalSubmitBtnDisabled, 'Send button is not disabled since the users are default selected');
		await Approvals.approvalSubmitBtn();
		// Step 3: Unselect added users using "Select All"
		await Approvals.approvalGroupSelectAllCheckbox();
		// Step 4: Send button should be disabled as no approvers are selected
		assert.ok(Approvals.approvalSubmitBtnDisabled, 'Send button is disabled when no approvers are selected');
		// Step 5: Select first added user using the select checkbox
		await Approvals.approvalGroupMemberSelectCheckbox();
		// Step 6: Try submitting again - button should not be disabled
		assert.notOk(Approvals.approvalSubmitBtnDisabled, 'Send button is not disabled since user(s) is selected');
		await Approvals.approvalSubmitBtn();
	});

	test('Should handle approval group creation with validation toasters', async function (assert) {
		this.server.createList('agent', 30); // To verify "You can only choose 30 at a time" limit
		const warningFlashSpy = spyFlashMessage('warning');
		const dangerFlashSpy = spyFlashMessage('danger');
		const successFlashSpy = spyFlashMessage('success');
		stubCurrentAccount({
			...TEST_ACCOUNT,
			temp_features: ['parallel_approvals']
		});
		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));
		await renderApprovalsComponent();
		await Approvals.requestGroupApproval();

		// Step 1: Attempt to add an empty group and verify the warning toaster
		await Approvals.approverSelectDropdown();
		await Approvals.approverSelectAgentGroupsOption();
		await Approvals.approverSelectFirstOption();
		assert.equal(warningFlashSpy.firstCall.args[0].string, this.intl.t('fs.common.approval.no_approvers_group', { name: 'Capacity Management Team' }), 'No members in group toaster is shown');

		// Step 2: Add a valid user group and select all members
		await Approvals.approverSelectDropdown();
		await Approvals.approverSelectRequesterGroupsOption();
		await Approvals.approverSelectFirstOption();
		await Approvals.approvalGroupSelectAllCheckbox();
		assert.ok(Approvals.approverSelectionMaxLimit, 'Approver maximum selection limit is shown');

		// Step 3: Fill out the group details
		await Approvals.fillGroupName('A new approval group');
		await FormFields.selectSingle('approvalType', 2);
		await Approvals.fillEmailContent('Email content (Description)');

		// Step 4: Submit the approval group and verify no warning toaster is shown and success toaster is triggered
		await Approvals.approvalSubmitBtn();
		assert.equal(dangerFlashSpy.callCount, 0, 'Toaster is not shown since user(s) is selected');
		assert.ok(successFlashSpy.calledOnceWithExactly(this.intl.t('fs.common.approval.group_created')), 'Approval group is created successfully');
	});

	test('Should display a toaster when trying to create a approval group with a duplicate name', async function (assert) {
		this.server.post('/api/_/changes/1/approval-groups', { errors: [{ code: 'invalid_value', field: 'name', message: 'Group name already exists' }] }, 400);
		stubCurrentAccount({
			...TEST_ACCOUNT,
			temp_features: ['parallel_approvals']
		});
		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));
		await renderApprovalsComponent();
		await Approvals.requestGroupApproval();
		assert.ok(Approvals.approvalGroupModal, 'Approval group create modal is open');
		await Approvals.approverSelectDropdown();

		// Step 1: Add CAB and select members
		await Approvals.approverSelectCabOption();
		await Approvals.approverSelectFirstOption();
		await Approvals.approvalGroupSelectAllCheckbox();

		// Step 2: Fill out the group details with existing name
		await Approvals.fillGroupName('Duplicate group name');
		await FormFields.selectSingle('approvalType', 2);
		await Approvals.fillEmailContent('Email content (Description)');

		// Step 3: Attempt to submit and verify the duplicate name toaster is shown
		const dangerFlashSpy = spyFlashMessage('danger');
		await Approvals.approvalSubmitBtn();
		assert.ok(dangerFlashSpy.calledOnceWithExactly(this.intl.t('fs.common.approval.same_group_name')), 'Duplicate group name toaster is shown');
	});

	test('Should update the approval group successfully', async function (assert) {
		// The response for the cancel approval endpoint is different when the 'parallel_approvals' feature is enabled.
		// Move this to mirage as part of flag cleanup.
		this.server.put('/api/_/changes/:change_id/approvals/:id/cancel', () => ({}));

		const successFlashSpy = spyFlashMessage('success');
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			temp_features: ['parallel_approvals']
		});
		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));
		await renderApprovalsComponent();

		// Step 1: Click on "Edit approval group" from dropdown
		await FormFields.selectBasicDropdown('approval-group-more-options', this.intl.t('fs.common.approval.edit_group'));
		assert.ok(Approvals.approvalGroupModal, 'Approval group edit modal is opened');

		// Step 2: Add new approvers to the approval group
		await Approvals.approverSelectDropdown();
		await Approvals.approverSelectRequesterGroupsOption();
		await Approvals.approverSelectSearch('HR Team');
		await Approvals.approverSelectFirstOption();
		await Approvals.approvalGroupSelectAllCheckbox();

		// Step 3: Cancel an existing approver
		await Approvals.approvalCancel();
		await Approvals.approvalCancelConfirm();
		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.approval.cancel_approval_success')), 'Approval is cancelled successfully');

		// Step 4: Click on submit button for updating the approval group
		await Approvals.approvalSubmitBtn();
		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.approval.group_updated')), 'Approval group is updated successfully');
	});

	test('Should close the approval group edit modal when all existing approvers are canceled', async function (assert) {
		// The response for the cancel approval endpoint is different when the 'parallel_approvals' feature is enabled.
		// Move this to mirage as part of flag cleanup.
		this.server.put('/api/_/changes/:change_id/approvals/:id/cancel', () => { return { approval_chain: approvalChains[0] }; });

		stubCurrentAccount({
			...TEST_ACCOUNT,
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			temp_features: ['parallel_approvals']
		});
		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));
		await renderApprovalsComponent();

		// Step 1: Click on "Edit approval group" from dropdown
		await FormFields.selectBasicDropdown('approval-group-more-options', this.intl.t('fs.common.approval.edit_group'));

		// Step 2: Cancel all existing approvers in the approval group
		// Cancel the first approver and confirm the action
		await Approvals.approvalCancel();
		await Approvals.approvalCancelConfirm();
		// Cancel the second approver and confirm the action
		await Approvals.approvalCancel();
		await Approvals.approvalCancelConfirm();

		// Step 3: Verify the modal is closed after all approvers are canceled
		assert.notOk(Approvals.approvalGroupModal, 'Approval group create modal is closed');
	});

	test('Should cancel the approval group successfully', async function (assert) {
		const successFlashSpy = spyFlashMessage('success');
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			temp_features: ['parallel_approvals']
		});
		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));
		await renderApprovalsComponent();
		await FormFields.selectBasicDropdown('approval-group-more-options', this.intl.t('fs.common.approval.cancel_approval_group'));
		await Approvals.approvalGroupCancelConfirm();
		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.approval.cancel_approval_group_success')), 'Approval group is cancelled successfully');
	});
	

	test('Should successfully approve approval and cancel approval in the approval group from the list view', async function (assert) {
		// The response for the cancel approval endpoint is different when the 'parallel_approvals' feature is enabled.
		// Move this to mirage as part of flag cleanup.
		this.server.put('/api/_/changes/:change_id/approvals/:id/cancel', () => {
			let approvalChain = approvalChains[0];
			approvalChain.approval_status = 3; // Setting status to cancelled
			return { approval_chain: approvalChain };
		});

		const successFlashSpy = spyFlashMessage('success');
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			temp_features: ['parallel_approvals']
		});
		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));
		await renderApprovalsComponent();

		await Approvals.approveApproval();
		await Approvals.fillRemark('approved');
		await Approvals.remarkSubmitBtn();

		await Approvals.approveMoreBtn();
		await Approvals.cancelApproval();
		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.approval.cancel_approval_success')), 'Approval is cancelled successfully');
	});

	test('Should display error messages when attempting to update an approval that has already been processed (approved/rejected/cancelled)', async function (assert) {
		const errorResponse = { errors: [{ field: 'status', code: 'invalid_value' }] };
		this.server.put('/api/_/changes/:change_id/approvals/:id/cancel', errorResponse, 400);
		this.server.put('/api/_/changes/:change_id/approvals/:id', errorResponse, 400);

		const dangerFlashSpy = spyFlashMessage('danger');
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			temp_features: ['parallel_approvals']
		});
		setProperties(this, await getComponentProps(this.store, {
			moduleName: 'change',
		}));
		await renderApprovalsComponent();

		// Attempt to cancel an already processed approval
		await Approvals.approveMoreBtn();
		await Approvals.cancelApproval();
		assert.equal(dangerFlashSpy.getCall(0).args[0], this.intl.t('fs.common.approval.approval_processed'), 'Error message for cancel approval is shown');
		assert.ok(dangerFlashSpy.callCount, 1);

		// Attempt to approve an already processed approval
		await Approvals.approveApproval();
		await Approvals.fillRemark('approved');
		await Approvals.remarkSubmitBtn();
		assert.equal(dangerFlashSpy.getCall(1).args[0], this.intl.t('fs.common.approval.approval_processed'), 'Error message for approval is shown');
		assert.ok(dangerFlashSpy.callCount, 2);
	});

	/**
	 * ---------------------------------------------------------------
	 * >--- SUB-MODULE FOR GROUPING BUSINESS RULES SPECIFIC CASES ---<
	 * ---------------------------------------------------------------
	 */
	module('BR specific cases', function (hooks) {
		hooks.beforeEach(async function () {
			stubCurrentAccount({
				features: ["business_rules"],
				publicUrlRestricted: true
			});
		});

		test('Initial state of approvals button when Business rules enabled', async function (assert) {
			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'ticket',
			}));

			await renderApprovalsComponent();

			assert.notOk(Approvals.approvalBtnVisible, 'By default approval button should be hidden until BR execution');
		});
	});
	/*-- BR sub-module ends --*/

	/**
	 * ---------------------------------------------------------------
	 * >--- SUB-MODULE FOR GROUPING MSP SPECIFIC CASES ---<
	 * ---------------------------------------------------------------
	 */
	module('MSP_ENV specific cases', function (hooks) {
		const MSP_CLIENT_ID = 3;

		hooks.beforeEach(async function () {
			// Create a ticket record for MSP tests
			this.server.create('workspace', { 
				id: 3,
				displayId: 3,
				name: 'MSP Workspace'
			});
			this.server.create('ticket', { 
				id: 1, 
				displayId: 1,
				workspaceId: 3,
				subject: 'Test Ticket for MSP',
				status: { id: 2, name: 'Open' }
			});

			// Mock WorkspaceStrategiesUtils for MSP tests
			window.WorkspaceStrategiesUtils = {
				getAutoCompleteQueryParams: function(options) {
					if (options.entity === 'requesters') {
						return {
							belongs_to_workspace_id: options.workspaceId
						};
					} else if (options.entity === 'requester_groups') {
						return {
							workspace_id: options.workspaceId
						};
					}
					return {};
				}
			};

			stubCurrentAccount({
				mode: 'msp',
				publicUrlRestricted: true,
				temp_features: ['parallel_approvals'],
				isSingleWsMode: false,
				currentWorkspaceId: MSP_CLIENT_ID
			});

			stubCurrentUser(TEST_USER);
		});

		hooks.afterEach(function () {
			// Clean up mock
			delete window.WorkspaceStrategiesUtils;
		});

		test('MSP_ENV: Should pass correct workspace IDs for requesters autocomplete API when ticket workspace != MSP workspace', async function (assert) {
			let requestersApiCalled = false;
			let apiParams = {};

			// Mock the requesters API to capture parameters
			this.server.get('/api/_/search/autocomplete/requesters', (schema, request) => {
				requestersApiCalled = true;
				apiParams = request.queryParams;
				return {
					results: [
						{ id: 1, value: 'John Doe', email: 'john@example.com', workspace: { name: 'Test Workspace' } },
						{ id: 2, value: 'Jane Smith', email: 'jane@example.com', workspace: { name: 'Another Workspace' } }
					]
				};
			});

			const model = await this.store.findRecord('ticket', 1);
			model.set('workspaceId', 5); // Different workspace ID (not MSP_CLIENT_ID)

			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'ticket',
				model: model
			}));

			await renderApprovalsComponent();

			// Try to create an approval with users
			await Approvals.requestGroupApproval();
			await Approvals.approverSelectDropdown();
			await Approvals.approverSelectUsersOption();
			await Approvals.approverSelectUserSearch('john');

			// Verify that the requesters API was called with both workspace IDs
			assert.ok(requestersApiCalled, 'Requesters autocomplete API should be called');
			assert.ok(apiParams.belongs_to_workspace_id, 'API should include belongs_to_workspace_id parameter for MSP mode');
			assert.equal(apiParams.belongs_to_workspace_id, '5,3', 'belongs_to_workspace_id should include both ticket workspace ID and MSP_CLIENT_ID');
		});

		test('MSP_ENV: Should pass only MSP workspace ID for requesters autocomplete API when ticket workspace == MSP workspace', async function (assert) {
			let requestersApiCalled = false;
			let apiParams = {};

			// Mock the requesters API to capture parameters
			this.server.get('/api/_/search/autocomplete/requesters', (schema, request) => {
				requestersApiCalled = true;
				apiParams = request.queryParams;
				return {
					results: [
						{ id: 1, value: 'MSP User', email: 'msp@example.com', workspace: { name: 'MSP Workspace' } }
					]
				};
			});

			const model = await this.store.findRecord('ticket', 1);
			model.set('workspaceId', MSP_CLIENT_ID); // Same as MSP workspace

			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'ticket',
				model: model
			}));

			await renderApprovalsComponent();

			// Try to create an approval with users
			await Approvals.requestGroupApproval();
			await Approvals.approverSelectDropdown();
			await Approvals.approverSelectUsersOption();
			await Approvals.approverSelectUserSearch('msp');

			// Verify that the requesters API was called with only MSP_CLIENT_ID
			assert.ok(requestersApiCalled, 'Requesters autocomplete API should be called');
			assert.ok(apiParams.belongs_to_workspace_id, 'API should include belongs_to_workspace_id parameter for MSP mode');
			assert.equal(apiParams.belongs_to_workspace_id, MSP_CLIENT_ID.toString(), 'belongs_to_workspace_id should only include MSP_CLIENT_ID when ticket workspace equals MSP workspace');
		});

		test('MSP_ENV: Should pass only ticket workspace_id parameter for requester groups API', async function (assert) {
			let requesterGroupsApiCalled = false;
			let apiParams = {};

			// Mock the requester_groups API to capture parameters
			this.server.get('/api/_/requester_groups', (schema, request) => {
				requesterGroupsApiCalled = true;
				apiParams = request.queryParams;
				return { "requester_groups": [{ "id": 1, "name": "Client Managers" }, { "id": 2, "name": "Client HR Team" }] };
			});

			const model = await this.store.findRecord('ticket', 1);
			model.set('workspaceId', 5); // Different workspace ID (not MSP_CLIENT_ID)

			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'ticket',
				model: model
			}));

			await renderApprovalsComponent();

			// Try to create an approval with requester groups
			await Approvals.requestGroupApproval();
			await Approvals.approverSelectDropdown();
			await Approvals.approverSelectRequesterGroupsOption();

			// Verify that the requester groups API was called with only ticket workspace ID
			assert.ok(requesterGroupsApiCalled, 'Requester groups API should be called');
			assert.ok(apiParams.workspace_id, 'API should include workspace_id parameter for MSP mode');
			assert.equal(apiParams.workspace_id, '5', 'workspace_id should only include the ticket workspace ID, not MSP_CLIENT_ID');
			assert.notOk(apiParams.workspace_id.includes(MSP_CLIENT_ID.toString()), 'workspace_id should not include MSP_CLIENT_ID for requester groups');
		});

		test('MSP_ENV: Should pass only MSP workspace_id for requester groups API when ticket workspace == MSP workspace', async function (assert) {
			let requesterGroupsApiCalled = false;
			let apiParams = {};

			// Mock the requester_groups API to capture parameters
			this.server.get('/api/_/requester_groups', (schema, request) => {
				requesterGroupsApiCalled = true;
				apiParams = request.queryParams;
				return { "requester_groups": [{ "id": 1, "name": "MSP Managers" }, { "id": 2, "name": "MSP HR Team" }] };
			});

			const model = await this.store.findRecord('ticket', 1);
			model.set('workspaceId', MSP_CLIENT_ID); // Same as MSP workspace

			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'ticket',
				model: model
			}));

			await renderApprovalsComponent();

			// Try to create an approval with requester groups
			await Approvals.requestGroupApproval();
			await Approvals.approverSelectDropdown();
			await Approvals.approverSelectRequesterGroupsOption();

			// Verify that the requester groups API was called with MSP workspace ID
			assert.ok(requesterGroupsApiCalled, 'Requester groups API should be called');
			assert.ok(apiParams.workspace_id, 'API should include workspace_id parameter for MSP mode');
			assert.equal(apiParams.workspace_id, MSP_CLIENT_ID.toString(), 'workspace_id should match the MSP workspace ID');
		});

		test('MSP_ENV: Should not pass workspace_id for requester groups API when WorkspaceStrategiesUtils is not present', async function (assert) {
			let requesterGroupsApiCalled = false;
			let apiParams = {};

			window.WorkspaceStrategiesUtils = null;

			// Mock the requester_groups API to capture parameters
			this.server.get('/api/_/requester_groups', (schema, request) => {
				requesterGroupsApiCalled = true;
				apiParams = request.queryParams;
				return { "requester_groups": [{ "id": 1, "name": "MSP Managers" }, { "id": 2, "name": "MSP HR Team" }] };
			});

			const model = await this.store.findRecord('ticket', 1);
			model.set('workspaceId', MSP_CLIENT_ID); // Same as MSP workspace

			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'ticket',
				model: model
			}));

			await renderApprovalsComponent();

			// Try to create an approval with requester groups
			await Approvals.requestGroupApproval();
			await Approvals.approverSelectDropdown();
			await Approvals.approverSelectRequesterGroupsOption();

			// Verify that the requester groups API was called with MSP workspace ID
			assert.ok(requesterGroupsApiCalled, 'Requester groups API should be called');
			assert.notOk(apiParams.workspace_id, 'API should not include workspace_id parameter for MSP mode when WorkspaceStrategiesUtils is not present');
		});

		test('MSP_ENV: Should not pass workspace_id for requesters autocomplete API when WorkspaceStrategiesUtils is not present', async function (assert) {
			let requestersApiCalled = false;
			let apiParams = {};
			window.WorkspaceStrategiesUtils = null;

			// Mock the requesters API to capture parameters
			this.server.get('/api/_/search/autocomplete/requesters', (schema, request) => {
				requestersApiCalled = true;
				apiParams = request.queryParams;
				return {
					results: [
						{ id: 1, value: 'MSP User', email: 'msp@example.com', workspace: { name: 'MSP Workspace' } }
					]
				};
			});

			const model = await this.store.findRecord('ticket', 1);
			model.set('workspaceId', MSP_CLIENT_ID); // Same as MSP workspace

			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'ticket',
				model: model
			}));

			await renderApprovalsComponent();

			// Try to create an approval with users
			await Approvals.requestGroupApproval();
			await Approvals.approverSelectDropdown();
			await Approvals.approverSelectUsersOption();
			await Approvals.approverSelectUserSearch('msp');

			// Verify that the requesters API was called with only MSP_CLIENT_ID
			assert.ok(requestersApiCalled, 'Requesters autocomplete API should be called');
			assert.notOk(apiParams.belongs_to_workspace_id, 'API should not include belongs_to_workspace_id parameter for MSP mode when WorkspaceStrategiesUtils is not present');
		});
	});
});
