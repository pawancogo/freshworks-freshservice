import sinon from 'sinon';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
// import ShareModalPage from 'freshservice/tests/pages/components/app-components/tcpr-common/share-modal';
import ShareGrantEntityModalPage from 'freshservice/tests/pages/components/app-components/tcpr-common/share-grant-entity-modal';

import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

const renderComponent = async () => {
	await render(hbs `<AppComponents::TcprCommon::Share::GrantEntityModal
		@moduleName = "ticket"
		@model = {{this.ticketModel}}
		@conversation = {{this.recentlyAddedConversation}}
		@modalClosed = {{this.closeGrantShareAccessModal}}/>`);
}

const setupComponentData = async (context, id, closeModalCB = () => {}) => {
	const model = await context.store.findRecord('ticket', id);
	context.set('ticketModel', model);
	context.set('module', module);
	context.set('recentlyAddedConversation', { id: 111 });
	context.set('closeGrantShareAccessModal', closeModalCB)
}

module('Integration | Component | app-components/tcpr-common/share/grant-entity-modal', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentAccount();
		this.server.loadFixtures('tickets');
		this.server.createList('sharer', 5);
	});

  test('should show the modal, on suggest shares api has not empty list of users', async function(assert) {
		await setupComponentData(this, 368);
		await renderComponent();
		assert.ok(ShareGrantEntityModalPage.isModalVisible, 'should visible the modal dialog');
  });

	test('should render the auto suggested users', async function(assert) {
		await setupComponentData(this, 368);
		await renderComponent();
		assert.equal(ShareGrantEntityModalPage.usersList.cards.length, 5, 'Should render 5 suggested user in the modal');
  });

	test('should render the user details in the modal', async function(assert) {
		await setupComponentData(this, 368);
		await renderComponent();
		assert.equal(ShareGrantEntityModalPage.usersList.cards.length, 5, 'Should render 5 suggested user in the modal');
		let userCard = ShareGrantEntityModalPage.usersList.cards[0];
		let dbUser = this.server.db.sharers[0];
		assert.equal(userCard.name, dbUser.name, `${dbUser.name} as name in the card`);
		assert.equal(userCard.email, dbUser.email, `${dbUser.email} as name in the card`);
  });

	test('should not render modal if response has empty list', async function(assert) {
		this.server.get('/api/_/:parentEntity/:parentId/sharers/auto-suggest', { users: [] }, 200);
		await setupComponentData(this, 368);
		await renderComponent();
		assert.notOk(ShareGrantEntityModalPage.isModalVisible, 'should not show the modal, as response is empty')
  });

	test('should not render modal if api throws error', async function(assert) {
		let dangerToastrSpy = spyFlashMessage('danger');
		this.server.get('/api/_/:parentEntity/:parentId/sharers/auto-suggest', { errors: ['There was an error'] }, 500);
		await setupComponentData(this, 368);
		await renderComponent();
		assert.notOk(ShareGrantEntityModalPage.isModalVisible, 'should not show the modal, as response is empty')
		assert.ok(
			dangerToastrSpy.calledWith(
				this.intl.t('fs.errors.something_went_wrong')
			), 'should show error flash message'
		);
  });

	test('on clicking on skip button should close the modal', async function(assert) {
		await setupComponentData(this, 368);
		await renderComponent();
		assert.ok(ShareGrantEntityModalPage.isModalVisible, 'should show modal before skip click');
		assert.equal(ShareGrantEntityModalPage.usersList.cards.length, 5, 'Should render 5 suggested user in the modal');
		await ShareGrantEntityModalPage.skipBtn.click();
		assert.notOk(ShareGrantEntityModalPage.isModalVisible, 'should not show modal on skip click');
  });

	test('share button should be disabled, if no user selected from the list', async function(assert) {
		await setupComponentData(this, 368);
		await renderComponent();
		assert.ok(ShareGrantEntityModalPage.isModalVisible, 'should show modal before skip click');
		assert.equal(ShareGrantEntityModalPage.usersList.cards.length, 5, 'Should render 5 suggested user in the modal');
		assert.ok(ShareGrantEntityModalPage.shareBtn.isDisabled, 'share button should be disabled');
  });

	test('on selecting user, share button should be enabled', async function(assert) {
		await setupComponentData(this, 368);
		await renderComponent();
		assert.ok(ShareGrantEntityModalPage.isModalVisible, 'should show modal before skip click');
		let suggestUsersCard = ShareGrantEntityModalPage.usersList.cards;
		assert.equal(suggestUsersCard.length, 5, 'Should render 5 suggested user in the modal');
		assert.ok(ShareGrantEntityModalPage.shareBtn.isDisabled, 'share button should be disabled');
		let user = suggestUsersCard[1];
		assert.notOk(user.checkbox.isChecked, '2nd user checkbox status should be unchecked');
		await user.checkbox.toggle();
		assert.ok(user.checkbox.isChecked, '2nd user checkbox status checked, after checkbox click');
		assert.notOk(ShareGrantEntityModalPage.shareBtn.isDisabled, 'share button should be enabled');
  });

	test('on share action, it should call api to share, and show success flash messages', async function(assert) {
		let successToastrSpy = spyFlashMessage('success');
		let requestHandlerStub = sinon.stub().returns({ results: []});
		this.server.post('/api/_/tickets/2/sharers', requestHandlerStub);
		await setupComponentData(this, 368);
		await renderComponent();
		assert.ok(ShareGrantEntityModalPage.isModalVisible, 'should show modal before skip click');
		let suggestUsersCard = ShareGrantEntityModalPage.usersList.cards;
		assert.equal(suggestUsersCard.length, 5, 'Should render 5 suggested user in the modal');
		assert.ok(ShareGrantEntityModalPage.shareBtn.isDisabled, 'share button should be disabled');
		// 2nd user card
		let userTwo = suggestUsersCard[1];
		assert.notOk(userTwo.checkbox.isChecked, '2nd user checkbox status should be unchecked');
		await userTwo.checkbox.toggle();
		assert.ok(userTwo.checkbox.isChecked, '2nd user checkbox status checked, after checkbox click');
		assert.notOk(ShareGrantEntityModalPage.shareBtn.isDisabled, 'share button should be enabled');

		// 4th user card
		let userFour = suggestUsersCard[3];
		assert.notOk(userFour.checkbox.isChecked, '2nd user checkbox status should be unchecked');
		await userFour.checkbox.toggle();
		assert.ok(userFour.checkbox.isChecked, '2nd user checkbox status checked, after checkbox click');
		assert.notOk(ShareGrantEntityModalPage.shareBtn.isDisabled, 'share button should be enabled');

		await ShareGrantEntityModalPage.shareBtn.click();
		let dbUser2ndUser = this.server.db.sharers[1];
		let dbUser4thUser = this.server.db.sharers[3];
		let reqeustCall = requestHandlerStub.getCall(0).args[1];
		let parsedBody = JSON.parse(reqeustCall.requestBody);
		let sharerIds = parsedBody.sharer_ids.split(',');
		assert.ok(sharerIds.includes(dbUser2ndUser.id), `${dbUser2ndUser.id} should be in the requestBody`);
		assert.ok(sharerIds.includes(dbUser4thUser.id), `${dbUser4thUser.id} should be in the requestBody`);


		assert.equal(JSON.parse(reqeustCall.requestBody).sharer_ids, `${dbUser2ndUser.id},${dbUser4thUser.id}`, 'should call with save share api with selected user id in the requestBody');
		assert.ok(
			successToastrSpy.calledWith(
				this.intl.t('fs.common.shared_entity.share_action.success_message')
			), 'should show success flash message'
		);
  });

	test('user id should not be part of save sharer api body if user has been uncheck', async function(assert) {
		let successToastrSpy = spyFlashMessage('success');
		let requestHandlerStub = sinon.stub().returns({ results: []});
		this.server.post('/api/_/tickets/2/sharers', requestHandlerStub);
		await setupComponentData(this, 368);
		await renderComponent();
		assert.ok(ShareGrantEntityModalPage.isModalVisible, 'should show modal before skip click');
		// 1st user select
		await ShareGrantEntityModalPage.usersList.cards[0].checkbox.toggle();
		// 3nd user select-> checked
		await ShareGrantEntityModalPage.usersList.cards[2].checkbox.toggle();
		// 3nd user unselect-> unchecked
		await ShareGrantEntityModalPage.usersList.cards[2].checkbox.toggle();
		// 5th user select
		await ShareGrantEntityModalPage.usersList.cards[4].checkbox.toggle();
		// db user ids
		let userId1st = this.server.db.sharers[0].id;
		let userId3rd = this.server.db.sharers[2].id;
		let userId5th = this.server.db.sharers[4].id;
		// save sharer
		await ShareGrantEntityModalPage.shareBtn.click();

		let reqeustCall = requestHandlerStub.getCall(0).args[1];
		let parsedBody = JSON.parse(reqeustCall.requestBody);
		let sharerIds = parsedBody.sharer_ids.split(',');
		assert.ok(sharerIds.includes(userId1st), `${userId1st} should be in the requestBody`);
		assert.notOk(sharerIds.includes(userId3rd), `${userId3rd} should not be in the requestBody, as it has been unselected`);
		assert.ok(sharerIds.includes(userId5th), `${userId5th} should be in the requestBody`);
		assert.ok(
			successToastrSpy.calledWith(
				this.intl.t('fs.common.shared_entity.share_action.success_message')
			), 'should show error flash message'
		);
  });

	test('should show error flash message on share api throws error', async function(assert) {
		let dangerToastrSpy = spyFlashMessage('danger');
		this.server.post('/api/_/tickets/2/sharers',  { errors: ['There was an error'] }, 500);
		await setupComponentData(this, 368);
		await renderComponent();
		assert.ok(ShareGrantEntityModalPage.isModalVisible, 'should show modal before skip click');
		// 2nd user make selection
		await ShareGrantEntityModalPage.usersList.cards[1].checkbox.toggle();
		await ShareGrantEntityModalPage.shareBtn.click();
		assert.ok(
			dangerToastrSpy.calledWith(
				this.intl.t('fs.errors.something_went_wrong')
			), 'should show error flash message'
		);
  });

	test('should show max share error message, if error thrown with max_sharer_emails_added code', async function(assert) {
		let dangerToastrSpy = spyFlashMessage('danger');
		this.server.post('/api/_/tickets/2/sharers',  {  errors: [{ code: 'max_sharer_emails_added'}]}, 400);
		await setupComponentData(this, 368);
		await renderComponent();
		assert.ok(ShareGrantEntityModalPage.isModalVisible, 'should show modal before skip click');
		// 2nd user make selection
		await ShareGrantEntityModalPage.usersList.cards[1].checkbox.toggle();
		await ShareGrantEntityModalPage.shareBtn.click();
		assert.ok(
			dangerToastrSpy.calledWith(
				this.intl.t('fs.common.shared_entity.share_action.max_sharer_emails_added')
			), 'should show error flash message'
		);
  });
});
