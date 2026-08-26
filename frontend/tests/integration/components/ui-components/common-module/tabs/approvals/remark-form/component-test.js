import { module, test } from 'qunit';

import { render, getContext } from '@ember/test-helpers';
import { A } from '@ember/array';
import { setProperties } from '@ember/object';

import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

import RemarkFormPageObject from 'freshservice/tests/pages/components/ui-components/common-module/tabs/approvals/remark-form';

import { APPROVAL_ID_BY_KEY } from 'freshservice/constants/common/approvals';

function setupApprovalData(approvalData) {
	const context = getContext();

	const memberData = A(context.server.db.agents).findBy('id', '1');
	const userData = A(context.server.db.agents).findBy('id', '2');

	const memberServerData = context.server.create('agent', { ...memberData });
	const userServerData = context.server.create('agent', { ...userData });

	return {
		id: 20,
		change_id: approvalData.id,
		member_id: memberData.id,
		member_name: memberData.name,
		member: memberServerData,
		user_id: userData.id,
		user: userServerData,
	}
}

module('Integration | Component | ui-components/common-module/tabs/approvals/remark-form', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.moment = this.owner.lookup('service:moment');
		this.fetch = this.owner.lookup('service:fetch');

		stubCurrentAccount();
		stubCurrentUser();

		this.server.loadFixtures('agents');
		this.server.loadFixtures('requesters');

		const changeServerData = this.server.create('change', 'withRequester');
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester' });

		const extendedApprovalData = setupApprovalData(changeServerData);
		const approvalServerData = this.server.create('approval', 'asRequested', extendedApprovalData);
		
		this.store.pushPayload({ 'approval': approvalServerData });
		const approvalModel = this.store.peekRecord('approval', approvalServerData.id);

		setProperties(this, {
			model: changeModel,
			modelType: 'changes',
			approval: approvalModel
		});
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
	});

	const renderComponent = async function () {
		await render(hbs`
			<UiComponents::CommonModule::Tabs::Approvals::RemarkForm
				@model             = {{this.model}}
				@modelType         = {{this.modelType}}
				@summaryModule     = {{true}}
				@approval          = {{this.approval}}
			/>
		`);
	};

	test('it renders approval actions with its btns and shows respective remark form on action clicks', async function(assert) {
		await renderComponent();

		assert.ok(RemarkFormPageObject.approvalActionsExists, 'Remark form component renders');
		assert.ok(RemarkFormPageObject.approveBtnExists, 'Approve button renders');
		assert.ok(RemarkFormPageObject.rejectBtnExists, 'Reject button renders');

		await RemarkFormPageObject.clickApproveBtn();
		assert.ok(RemarkFormPageObject.remarkFormOpen, 'Remark form opens on click of approve button');
		assert.notOk(RemarkFormPageObject.remarkIsMandated, 'Remark is not mandated on click of approve button');

		await RemarkFormPageObject.clickCancelBtn();

		await RemarkFormPageObject.clickRejectBtn();
		assert.ok(RemarkFormPageObject.remarkFormOpen, 'Remark form opens on click of reject button');
		assert.ok(RemarkFormPageObject.remarkIsMandated, 'Remark is mandated on click of reject button');
		assert.ok(RemarkFormPageObject.submitBtnDisabled, 'Submit button is disabled since no value is present in remark field');

		await RemarkFormPageObject.fillRemark('test remark');
		assert.notOk(RemarkFormPageObject.submitBtnDisabled, 'Submit button is enabled since value is present in remark field');
	});

	test('it performs update approval status to approved on click of approve submit button', async function(assert) {
		await renderComponent();

		await RemarkFormPageObject.clickApproveBtn();
		await RemarkFormPageObject.fillRemark('test remark');
		await RemarkFormPageObject.clickSubmitBtn();

		assert.strictEqual(parseInt(this.model.approvalStatus), parseInt(APPROVAL_ID_BY_KEY['approved']), 'Approval status is updated to approved and it is reflected in model');

		assert.notOk(RemarkFormPageObject.remarkFormOpen, 'Remark form closes on click of submit button');
	});

	test('it performs update approval status to rejected on click of reject submit button', async function(assert) {
		const rejectRemark = 'rejected for this reason';
		await renderComponent();

		await RemarkFormPageObject.clickRejectBtn();
		await RemarkFormPageObject.fillRemark(rejectRemark);
		await RemarkFormPageObject.clickSubmitBtn();

		assert.strictEqual(parseInt(this.model.approvalStatus), parseInt(APPROVAL_ID_BY_KEY['rejected']), 'Approval status is updated to rejected and it is reflected in model');

		assert.notOk(RemarkFormPageObject.remarkFormOpen, 'Remark form closes on click of submit button');

		assert.equal(this.approval.remark[0].data, rejectRemark, 'Remark is updated in approval model');
	});

	// TODO: Add test for flash error message
	// TODO: Add forceAuth case for approval
});
