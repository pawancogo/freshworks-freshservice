import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { set } from '@ember/object';
import { setProperties } from '@ember/object';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import INVALID_AGENT_CONTACT_MODAL from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/update-agent-phone';
import INVALID_AGENTS from 'freshservice/mirage/fixtures/invalid_agents_contacts';

const TEST_USER = { privileges: ['view_schedules', 'manage_schedules', 'manage_contacts'] };

async function renderComponent() {
	await render(hbs `<UiComponents::PhoneNumber @phone = {{phoneClone}}
	@onNumberChange={{fn this.disableSubmit false}}
	@onUpdateContactExt = {{fn this.onUpdateContactExt user 'work'}}
	@label="{{t "fs.oncall_schedule.shift.update_invalid_ph.work_phone"}}" />`);
}

module('Integration | Component | ui-components | phone-number', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		stubCurrentUser(TEST_USER);
		set(this, 'store', this.owner.lookup('service:store'));
	});

	hooks.after(function () {
		this.owner.destroy("service:current-user");
	});

	test('Should render phone number component', async function(assert) {
		setProperties(this, {
			disableSubmit: () => true,
			onUpdateContactExt: () => true,
			phoneClone: INVALID_AGENTS.phoneClone
		});
		await renderComponent();
		assert.ok(INVALID_AGENT_CONTACT_MODAL.phoneNumberCompExists);
	});

	test('Should render country extension dropdown', async function(assert) {
		setProperties(this, {
			disableSubmit: () => true,
			onUpdateContactExt: () => true,
			phoneClone: INVALID_AGENTS.phoneClone
		});
		await renderComponent();
		assert.ok(INVALID_AGENT_CONTACT_MODAL.countryExtExists);
	});

	test('Should render phone number textbox', async function(assert) {
		setProperties(this, {
			disableSubmit: () => true,
			onUpdateContactExt: () => true,
			phoneClone: INVALID_AGENTS.phoneClone
		});
		await renderComponent();
		assert.ok(INVALID_AGENT_CONTACT_MODAL.numberFieldExists);
	});

	test('Should show phone number error message', async function(assert) {
		setProperties(this, {
			disableSubmit: () => true,
			onUpdateContactExt: () => true,
			phoneClone: INVALID_AGENTS.phoneClone
		});
		await renderComponent();
		assert.ok(INVALID_AGENT_CONTACT_MODAL.isErrorMsgVisible);
	});

});
