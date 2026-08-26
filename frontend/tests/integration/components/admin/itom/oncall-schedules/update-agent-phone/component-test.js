import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { set } from '@ember/object';
import { setProperties } from '@ember/object';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import INVALID_AGENT_CONTACT_MODAL from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/update-agent-phone';
import INVALID_AGENTS from 'freshservice/mirage/fixtures/invalid_agents_contacts';

const TEST_USER = {
	privileges: [
		'view_schedules',
		'manage_schedules',
		'manage_agents',
		'manage_contacts',
	],
};

async function renderComponent() {
	await render(hbs`
		<Admin::Itom::OncallSchedules::UpdateAgentPhone
			@isInvalidPhModalOpen = {{this.isInvalidPhModalOpen}}
			@invalidAgentPhList = {{this.invalidPhoneAgentList}}
			@updateAgentContact = {{this.updateAgentContact}}
			@podRegionName = {{this.podRegionName}}
		/>
	`);
}

module(
	'Integration | Component | admin/itom/oncall-schedules/update-agent-phone',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks, {
			fs: {
				oncall_schedule: {
					shift: {
						update_invalid_ph: {
							update_ph_notification: {
								bulk_update_all:
									"Bulk update the <a {agent_download_attr}>'{agents}' {download_icon}</a> and <a {req_download_attr}>'{requesters}' {download_icon}</a> contacts in the CSV files and import it to their respective profiles in the admin section.",
								ensure_call_receiving: 'To ensure receiving calls and SMS,',
							},
						},
					},
				},
			},
		});
		
		async function fillPhNumber(invalidAgentPhContainer, index, phoneNumber) {
			await invalidAgentPhContainer.objectAt(index)
				.openCountryCodeDropdown();
			await invalidAgentPhContainer.objectAt(index)
				.selectCountryCode();
			await invalidAgentPhContainer.objectAt(index)
				.fillPhoneNumber(phoneNumber);
		}

		hooks.beforeEach(async function () {
			stubCurrentUser(TEST_USER);
			set(this, 'store', this.owner.lookup('service:store'));
			this.oncallScheduleService = this.owner.lookup('service:oncall-schedule');
			await this.oncallScheduleService.libPhoneNumberTaskInstance;
			setProperties(this, {
				updateAgentContact: sinon.spy(),
				invalidPhoneAgentList: INVALID_AGENTS,
				isInvalidPhModalOpen: true,
				podRegionName: 'US'
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:current-user');
		});

		test('it should render invalid agent list', async function (assert) {
			await renderComponent();
			assert.ok(INVALID_AGENT_CONTACT_MODAL.exists);
		});

		test('it should show agent download csv link, requester download csv link and download the respective csv', async function (assert) {
			this.oncallScheduleService.downloadCsv = sinon.spy();

			await renderComponent();
			assert.ok(INVALID_AGENT_CONTACT_MODAL.hasAgentLink);
			assert.ok(INVALID_AGENT_CONTACT_MODAL.hasRequesterLink);

			await INVALID_AGENT_CONTACT_MODAL.clickRequesterCsvLink();
			assert.ok(
				this.oncallScheduleService.downloadCsv.calledOnce,
				'Requester contact csv is downloaded'
			);
			await INVALID_AGENT_CONTACT_MODAL.clickAgentCsvLink();
			assert.ok(
				this.oncallScheduleService.downloadCsv.calledTwice,
				'Agent contact csv is downloaded'
			);
		});

		test('it should click update agent contact save button', async function (assert) {
			await renderComponent();
			const invalidAgentPhContainer = INVALID_AGENT_CONTACT_MODAL.agentList.objectAt(0).phoneNumberContainer;

			await fillPhNumber(invalidAgentPhContainer, 0, '3232323232');
			await fillPhNumber(invalidAgentPhContainer, 1, '3434444443');
			await INVALID_AGENT_CONTACT_MODAL.actions.save();
			assert.ok(this.updateAgentContact.called);
		});

		test('it should close update agent contact modal on cancel button', async function (assert) {
			await renderComponent();
			await INVALID_AGENT_CONTACT_MODAL.actions.cancel();
			assert.notOk(INVALID_AGENT_CONTACT_MODAL.exists);
		});
		
		test('it should show alert banner if user privilege is not there', async function (assert) {
			const TEST_USER_PRIV = {
				privileges: [
					'view_schedules',
					'manage_schedules',
				],
			};
			stubCurrentUser(TEST_USER_PRIV);
			await renderComponent();
			assert.true(INVALID_AGENT_CONTACT_MODAL.isAlertBannerVisible, 'Alert banner is visible');
			assert.notOk(INVALID_AGENT_CONTACT_MODAL.hasAgentLink);
			assert.notOk(INVALID_AGENT_CONTACT_MODAL.hasRequesterLink);
		});
	}
);
