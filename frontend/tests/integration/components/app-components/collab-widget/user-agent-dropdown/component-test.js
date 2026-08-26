import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import AgentGroups from 'freshservice/mirage/fixtures/agents_groups'
import newChannelCollab from 'freshservice/tests/pages/components/app-components/collab-widget/tools/slack/new-channel-collab';
import { selectChoose, selectSearch } from 'ember-power-select/test-support';
import slackUsers from 'freshservice/mirage/fixtures/slack-users';
import { tracked } from '@glimmer/tracking';

const slackUsersAPI = '/api/_/servicebot/filter-user';
const selectedSlackUser = slackUsers.data.items[0];
const selectedAgentGroup = AgentGroups.groups[0];

class SelectedUsers {
	@tracked selectedAppUsers = [];
	@tracked selectedAgentGroups = [];
}

module(
	'Integration | Component | AppComponents | CollabWidget | UserAgentDropdown',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(function () {
			this.setProperties({selectedUsers : new SelectedUsers()});
			this.appUsers = async function (search_term) {
				const mappedSlackUsers = slackUsers.data.items.map(el => {
					return {
						name: `${el.realms.slack.first_name} ${el.realms.slack.last_name || ''}`,
						email: el.email,
					}
				})
				const filteredSlackUsers = mappedSlackUsers.filter(item => item.name.includes(search_term || ''));
				return filteredSlackUsers;
			};
		})

		test('Show the slack user based on search key in dropdown', async function(assert) {
			this.server.get(slackUsersAPI, (schema, request) => {
				const filteredSlackUsers = slackUsers.data.items.filter(item => item.realms.slack.first_name.includes(request.queryParams.search_term));
				return { data : { items: filteredSlackUsers } }
			 });

			await render(
				hbs`
						<AppComponents::CollabWidget::UserAgentDropdown @object={{this.selectedUsers}} @getAppUsers={{this.appUsers}} />
					`
			);

			await selectSearch(newChannelCollab.slackUserSelector, 'Us');

			assert.equal(newChannelCollab.slackOptionsCount, 2, 'there are 2 options with search key');

		})

		test('Add / remove the slack users and agent groups', async function(assert) {
			this.server.get(slackUsersAPI, slackUsers);
			await render(
				hbs`
						<AppComponents::CollabWidget::UserAgentDropdown @object={{this.selectedUsers}} @getAppUsers={{this.appUsers}}/>
					`
			);

			await selectChoose(newChannelCollab.slackUserSelector, `${selectedSlackUser.realms.slack.first_name} ${selectedSlackUser.realms.slack.last_name}`);
			await selectChoose(newChannelCollab.agentGroupSelector, selectedAgentGroup.name);

			assert.equal(newChannelCollab.selectedUserCount, 2);

			await newChannelCollab.removeSelectedUser();

			assert.equal(newChannelCollab.selectedUserCount, 1, 'selected slack user is removed');

			await newChannelCollab.removeSelectedUser();

			assert.equal(newChannelCollab.selectedUserCount, 0, 'selected agent group is removed');

		});
})
