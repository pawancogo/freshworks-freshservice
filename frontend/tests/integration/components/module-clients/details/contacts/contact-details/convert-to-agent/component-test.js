import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import commonUtils from 'freshservice/utils/common';
import { setupWindowMock } from 'ember-window-mock';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import Contacts from 'freshservice/tests/pages/components/module-clients/contacts';
import sinon from 'sinon';

const renderComponent = async () => {
	await render(hbs`<ModuleClients::Details::Contacts::ContactDetails::ConvertToAgent
            @requesterId={{this.contactId}}
        />`);
};

module(
	'Integration | Component | module-clients | details | contacts | contact-details | convert-to-agent',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupWindowMock(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.setProperties({
				contactId: 1,
			});
		});

		hooks.after(function () {
			this.commonUtilsStub.restore();
		});

		test('MSP_ENV: it renders', async function (assert) {
			await renderComponent();

			assert.ok(
				Contacts.convertToAgentButtonPresent,
				'convert to agent button is present'
			);
		});

		test('MSP_ENV: it shows an error message on failed conversion', async function (assert) {
			const errorFlashSpy = spyFlashMessage('danger');
			this.server.put('/requesters/:id/convert_to_agent', {}, 500);

			await renderComponent();

			await Contacts.clickConvertToAgentButton();
			await Contacts.clickConvertToFullTimeAgentButton();

			assert.ok(
				errorFlashSpy.calledOnceWith(
					this.intl.t('fs.errors.something_went_wrong')
				),
				'Error message is displayed on failed conversion'
			);
		});

		test('MSP_ENV: it calls the convertToAgentAction with "occasional" when occasional option is clicked', async function (assert) {
			const successFlashSpy = spyFlashMessage('success');
			const agentId = 1;
			let requestHandlerStub = sinon.stub().returns(Promise.resolve({agent: {agent_id: agentId}}));
			this.commonUtilsStub = sinon.stub(commonUtils, 'openUrl');
			this.server.put(
				'/api/_/requesters/:id/convert_to_agent',
				requestHandlerStub
			);
			await renderComponent();

			await Contacts.clickConvertToAgentButton();
			await Contacts.clickConvertToOccasionalAgentButton();

			let requestCall = requestHandlerStub.getCall(0).args[1];
			assert.ok(
				JSON.parse(requestCall.requestBody).occasional,
				'should call with occasional=true in the body'
			);
			assert.ok(
				successFlashSpy.calledOnceWith(
					this.intl.t('fs.flash.to_agent_esm_msp')
				),
				'Success message is displayed'
			);
            assert.ok(this.commonUtilsStub.calledWithMatch('agents', agentId), 'openUrl called with correct URL');
			this.commonUtilsStub.restore();
		});

		test('MSP_ENV: it calls shows failure message if response does not have agent id', async function (assert) {
			let requestHandlerStub = sinon.stub().returns(Promise.resolve({agent: {}}));
			const errorFlashSpy = spyFlashMessage('danger');
			this.commonUtilsStub = sinon.stub(commonUtils, 'openUrl');
			this.server.put(
				'/api/_/requesters/:id/convert_to_agent',
				requestHandlerStub
			);
			await renderComponent();

			await Contacts.clickConvertToAgentButton();
			await Contacts.clickConvertToOccasionalAgentButton();

			assert.ok(
				errorFlashSpy.calledOnceWith(
					this.intl.t('fs.errors.something_went_wrong')
				),
				'Error message is displayed on failed conversion'
			);
            assert.ok(this.commonUtilsStub.notCalled, 'openUrl is not called');
			this.commonUtilsStub.restore();
		});
	}
);
