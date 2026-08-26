import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import page from 'freshservice/tests/pages/components/admin/servicebot/settings/controlled-rollout/users-search';
import { module, test } from 'qunit';
import sinon from 'sinon';

const SEARCH_URL = '/search/autocomplete/all_users';

const REQUESTER1 = {
	id: 'req1',
	details: 'Requester 1 <requester_1@email.com>',
	value: 'Requester 1',
	email: 'requester_1@email.com',
	helpdesk_agent: false,
};
const REQUESTER2 = {
	id: 'req2',
	details: 'Requester name <requester_2@email.com>',
	value: 'Requester 2',
	email: 'requester_2@email.com',
	helpdesk_agent: false,
};
const AGENT1 = {
	id: 'agent1',
	details: 'Agent name <agent_1@email.com>',
	value: 'Agent 1',
	email: 'agent_1@email.com',
	helpdesk_agent: true,
};
const AGENT2 = {
	id: 'agent2',
	details: 'Agent name <agent_2@email.com>',
	value: 'Agent 2',
	email: 'agent_2@email.com',
	helpdesk_agent: true,
};

module(
	'Integration | Component | admin/servicebot/settings-page/controlled-rollout/users-search',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupMirage(hooks);

		hooks.beforeEach(function () {
			this.server.get(SEARCH_URL, () => [
				REQUESTER1,
				REQUESTER2,
				AGENT1,
				AGENT2,
			]);
		});

		function renderComponent() {
			return render(
				hbs`
					<Admin::Servicebot::SettingsPage::ControlledRollout::UsersSearch 
						@selectedUsers={{this.selectedUsers}} 
						@maxUsers={{this.maxUsers}}
						@onUserSelect={{this.onUserSelect}}
						@isValidated={{this.isValidated}}
					/>
				`
			);
		}

		test('Should render a search box', async function (assert) {
			assert.expect(2);

			await renderComponent();
			await page.inputBox.fill('ABC');

			assert.equal(page.sections.length, 2, 'Agent/requester titles rendered');
			assert.equal(page.options.length, 4, 'All options rendered');
		});

		test('Should prepopulated users & not include them in search', async function (assert) {
			assert.expect(1);

			this.selectedUsers = [AGENT1, REQUESTER1, AGENT2];

			await renderComponent();
			await page.inputBox.fill('ABC');

			assert.equal(page.selectedUsers.length, 3, '3 users prepopulated');
		});

		test('Should show error on adding users above maxLimit', async function (assert) {
			assert.expect(1);

			this.maxUsers = 2;
			this.isValidated = true;
			this.selectedUsers = [AGENT1, REQUESTER1, AGENT2];

			await renderComponent();
			await page.inputBox.fill('ABC');
			await page.options.objectAt(0).clickOption();

			assert.ok(page.maxUsersErrorVisible, 'Max limit error shown');
		});

		test('Should pass selectedUsers in callback on select', async function (assert) {
			assert.expect(1);

			this.selectedUsers = [AGENT1, REQUESTER1, AGENT2];
			this.onUserSelect = sinon.spy();

			await renderComponent();
			await page.inputBox.fill('ABC');
			await page.options.objectAt(0).clickOption();

			assert.ok(this.onUserSelect.calledOnce, 'Select callback called');
		});

		test('Should pass selectedUsers in callback on delete', async function (assert) {
			assert.expect(2);

			this.selectedUsers = [AGENT1, REQUESTER1, AGENT2];
			this.onUserSelect = sinon.spy();

			await renderComponent();
			await page.selectedUsers.objectAt(0).deleteUser();

			assert.equal(page.selectedUsers.length, 2, 'User removed');
			assert.ok(this.onUserSelect.calledOnce, 'Delete callback triggered');
		});
	}
);
