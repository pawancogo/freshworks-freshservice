import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { A } from '@ember/array';

import LogMeIn from 'freshservice/tests/pages/components/app-components/module-native-integrations/logmein';
import { stubNativeService } from 'freshservice/tests/lib/stub-native-service';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

const PRIVILEGES = {
	scoped_privileges: { 0: ['reply_ticket'], 1: [], 2: [], 3: [] },
	privileges: ['reply_ticket']
}

module('Integration | Component | app-components | LogMeIn', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('tickets');
		this.moment = this.owner.lookup('service:moment');
		this.moment.setLocale('en');

		const mockTicket = A(this.server.db.tickets).findBy("display_id", 375);
		const mockTicketData = {
			...mockTicket,
			requesterId: mockTicket.requester_id
		}

		const newMockTicket = A(this.server.db.tickets).findBy("display_id", 376);
		const newMockTicketData = {
			...newMockTicket,
			requesterId: newMockTicket.requester_id
		}

		stubCurrentUser(PRIVILEGES);
		stubCurrentAccount();

		this.set('model', mockTicketData);
		this.set('newModel', newMockTicketData);
		this.set('mockFunction', () => {});
	});

	test('should render logmein component', async function (assert) {
		stubNativeService(['logmein']);

		await render(hbs`<AppComponents::NativeIntegrations::Logmein @model={{this.model}} @showConversationEditor={{this.mockFunction}} @updateTabPaneFn = {{this.mockFunction}}/>`);

		assert.ok(LogMeIn.logMeInIsVisible, "LogMeIn Widget Visible");

		await LogMeIn.clickLogMeInAccordion();

		assert.ok(LogMeIn.remoteBtnIsVisible, "New Remote Session Button Visible");

		assert.notOk(LogMeIn.errorTextVisible, "No error Message available");
	});

	test('should generate pin code when clicking remote session button', async function (assert) {
		stubNativeService(['logmein']);

		await render(hbs`<AppComponents::NativeIntegrations::Logmein @model={{this.model }} @showConversationEditor={{this.mockFunction}} @updateTabPaneFn = {{this.mockFunction}}/>`);

		await LogMeIn.clickLogMeInAccordion();

		assert.notOk(LogMeIn.sessionIsVisible, 'No PinCode is Generated');

		assert.notOk(LogMeIn.resendInstructionIsVisible, 'Resend Instruction not visible');

		assert.ok(LogMeIn.launchConsoleIsVisible, 'Launch console is visible');

		await LogMeIn.clickRemoteBtn();

		assert.ok(LogMeIn.sessionIsVisible, 'PinCode is Generated');

		assert.ok(LogMeIn.resendInstructionIsVisible, 'Resend Instruction visible');

		await LogMeIn.clickConsole();
	});

	test('should render logmein error Message', async function (assert) {
		stubNativeService(['logmein']);

		await render(hbs`<AppComponents::NativeIntegrations::Logmein @model={{this.newModel}} @showConversationEditor={{this.mockFunction}} @updateTabPaneFn = {{this.mockFunction}}/>`);

		assert.ok(LogMeIn.logMeInIsVisible, "LogMeIn Widget Visible");

		assert.ok(LogMeIn.errorTextVisible, "Error Message available");
	});

});