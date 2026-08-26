import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { module, test } from 'qunit';
import sinon from 'sinon';
import usersList from 'freshservice/tests/pages/components/admin/servicebot/settings/controlled-rollout/users-list';

const USERS = [
	{
		name: 'User 1',
		email: 'user.1@freshworks.com',
		avatarUrl: '/a/assets/images/venkat.jpg',
	},
	{
		name: 'User 2',
		email: 'user.2@freshworks.com',
		avatarUrl: '',
	},
];

module(
	'Integration | Component | admin/servicebot/settings-page/controlled-rollout/users-list',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);

		function renderComponent() {
			return render(
				hbs`
					<Admin::Servicebot::SettingsPage::ControlledRollout::UsersList 
						@users={{this.users}} 
						@onEditUsers={{this.onEditUsers}} 
						@onAddUsers={{this.onAddUsers}}
					/>
				`
			);
		}

		test('it renders list of users, given a list of user objects', async function (assert) {
			assert.expect(4);
			this.users = USERS;

			await renderComponent();

			const userNameElems = this.element.querySelectorAll('.avatar-name');
			const user1Name = userNameElems[0].textContent;
			const user2Name = userNameElems[1].textContent;

			assert.equal(user1Name, USERS[0].name, 'User 1: Name rendered');
			assert.equal(user2Name, USERS[1].name, 'User 2: Name rendered');

			const userEmailElems = this.element.querySelectorAll('.avatar-email');
			const user1Email = userEmailElems[0].textContent;
			const user2Email = userEmailElems[1].textContent;

			assert.equal(user1Email, USERS[0].email, 'User 1: Email rendered');
			assert.equal(user2Email, USERS[1].email, 'User 2: Email rendered');
		});

		test('it calls @onEditUsers on click of edit button', async function (assert) {
			assert.expect(1);
			this.users = USERS;

			const onEditUsersSpy = sinon.spy();
			this.onEditUsers = onEditUsersSpy;

			await renderComponent();
			await usersList.editButtonClick();

			assert.ok(onEditUsersSpy.calledOnce, 'onEditUsers was called');
		});

		test('it renders exception if no users and calls @onAddUsers on click of Get started button', async function (assert) {
			assert.expect(3);
			this.users = [];

			const onAddUsersSpy = sinon.spy();
			this.onAddUsers = onAddUsersSpy;

			await renderComponent();
			await usersList.exception.getStartButtonClick();

			assert.ok(usersList.exception.title, 'Exception title generated');
			assert.ok(usersList.exception.desc, 'Exception description rendered');
			assert.ok(onAddUsersSpy.calledOnce, 'onEditUsers was called');
		});
	}
);
