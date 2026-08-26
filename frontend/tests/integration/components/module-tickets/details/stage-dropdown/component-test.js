import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import requestedItem from 'freshservice/tests/pages/components/module-tickets/requested-item';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

const CURRENT_USER = {
	privileges: ['edit_ticket_properties'],
	language: "en"
};

module('Integration | Component | Module-tickets/Details/Stage-dropdown', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser(CURRENT_USER);
		this.store = this.owner.lookup('service:store');

		this.server.loadFixtures('tickets');
		this.server.loadFixtures('requested-items');

		const serviceRequest = await this.store.findRecord('ticket', 12);
		this.set('model', serviceRequest);
	});

	async function renderComponent() {
		await render(hbs`<ModuleTickets::Details::RequestedItems @model={{this.model}} />`);
	}

	test('Should Render Stage Dropdown Component', async function (assert) {
		await renderComponent();

		assert.ok(requestedItem.isReqItemStageVisible, 'Requested Stage Trigger Visible');
		await requestedItem.clickStageTrigger();

		assert.ok(requestedItem.stageDropdownContentVisible, 'Requested Stage Dropdown Visible');
	});

	test('Should Choose Requested Stage Option', async function (assert) {
		const successFlash = spyFlashMessage('success');

		await renderComponent();

		assert.ok(requestedItem.isReqItemStageVisible, 'Requested Stage Trigger Visible');
		await requestedItem.clickStageTrigger();

		assert.equal(requestedItem.stageDropdownContentChoices.length, 5, "5 choices are visible");

		await requestedItem.stageDropdownContentChoices.objectAt(0).click();
		
		assert.ok(successFlash.calledOnce);
		assert.equal(requestedItem.reqItemStageText, this.intl.t('fs.tickets.assets.requested'));
	});

	test('Should Choose Requested Stage Cancel Option', async function (assert) {
		const successFlash = spyFlashMessage('success');

		await renderComponent();

		assert.ok(requestedItem.isReqItemStageVisible, 'Requested Stage Trigger Visible');
		await requestedItem.clickStageTrigger();

		await requestedItem.stageDropdownContentChoices.objectAt(2).click();
		assert.ok(requestedItem.cancellationModalVisible, 'Requested cancel remark modal visible');

		await requestedItem.fillCancellationModalTextArea('Hello');
		await requestedItem.cancelModalSubmitBtn();
		
		assert.ok(successFlash.calledOnce);
		assert.equal(requestedItem.reqItemStageText, this.intl.t('fs.tickets.assets.cancelled'));
	});


	test('Should List Loaner Item Choices', async function (assert) {
		await renderComponent();

		assert.ok(requestedItem.isReqItemStageVisible, 'Requested Stage Trigger Visible');
		await requestedItem.clickLoanerStageTrigger();

		assert.equal(requestedItem.loanerItemStageDropdownContentChoices.objectAt(1).text, this.intl.t('fs.tickets.assets.reserved'));
		assert.equal(requestedItem.loanerItemStageDropdownContentChoices.objectAt(4).text, this.intl.t('fs.tickets.assets.returned'));
	});
});
