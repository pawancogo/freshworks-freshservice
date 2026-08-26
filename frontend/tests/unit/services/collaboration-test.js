import { module, test } from "qunit";
import { setupTest } from "ember-qunit";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { aggregatedList, groupParents, channels } from 'freshservice/mirage/fixtures/ms-teams-collaboration';

const collabListParams = {
	context_id: '10',
	context: 'tickets',
	tool: 'ms-teams'
}

let groupId = aggregatedList.data.items[0].conversation.group_id;

module("Unit | Service | Collaboration", function (hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);


  hooks.beforeEach(function () {
    this.collaboration = this.owner.lookup('service:collaboration');
  });

  test('Should return the latest collab list data based on id from the API response in descending order',  async function(assert) {
		const response = await this.collaboration.getCollabListAPI(collabListParams);
		assert.equal(response.length, aggregatedList.data.items.length - 1);
		assert.equal(Number(response[0].id) > Number(response[1].id), true); // checking for descending order
  });

  test('Should return the group parents from API response',  async function(assert) {
		const response = await this.collaboration.getGroupParents({tool: 'ms-teams'});
		assert.equal(response.length, groupParents.data.items.length);
		assert.equal(response[0].realm_team_name, groupParents.data.items[0].realm_team_name);
  });

	test('Should return the groups from API response',  async function(assert) {
		const response = await this.collaboration.getGroups({tool: 'ms-teams', group_parent_id: '1234'});
		assert.equal(response.length, channels.data.items.length);
		assert.equal(response[0].realm_channel_name, channels.data.items[0].realm_channel_name);
  });

	test('Should replace the existing collab by updated collab of same channel and return the updated collab', async function(assert) {
		const store = this.owner.lookup('service:store');
		const  collabList  = await this.collaboration.getCollabListAPI(collabListParams);
		store.pushPayload({
			'ms-teams-collaboration': collabList
		});
		const updatedCollab =  await this.collaboration.postMessage({...collabListParams , group_id: groupId});
		assert.equal(updatedCollab.groupId, groupId);
	});

	test('Should create a new group', async function(assert) {
		const response = await this.collaboration.createNewGroup({tool: 'ms-teams', group_parent_id: '1234', realm_channel_name: 'Announcements'});
		assert.equal(response.realm_channel_name, 'Announcements');
	})

	test('Should throw Something went wrong message while fetching group parents', async function(assert) {
		this.server.get('api/_/collaboration/group-parents', {});
		await this.collaboration.getGroupParents({tool: 'ms-teams'}).catch(err => {
			assert.equal(err, this.intl.t('fs.errors.something_went_wrong'));
		})
	})

	test('Should throw Something went wrong message while fetching groups', async function(assert) {
		this.server.get('api/_/collaboration/groups', {});
		await this.collaboration.getGroups({tool: 'ms-teams', group_parent_id: '1234'}).catch(err => {
			assert.equal(err, this.intl.t('fs.errors.something_went_wrong'));
		})
	})

	test('Should throw Something went wrong message when created group_id is not found in collab list while creating a new collab', async function(assert) {
		await this.collaboration.postMessage({...collabListParams , group_id: '1234'}).catch(err => {
			assert.equal(err, this.intl.t('fs.errors.something_went_wrong'));
		})
	})

	test('Should throw Something went wrong message when new group is not created', async function(assert) {
		await this.collaboration.createNewGroup({tool: 'ms-teams', group_parent_id: '1234', realm_channel_name: 'New channel'}).catch(err => {
			assert.equal(err, this.intl.t('fs.errors.something_went_wrong'));
		})
	})
});
