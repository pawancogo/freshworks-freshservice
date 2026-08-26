import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { settled } from '@ember/test-helpers';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import MultiSlackWorkspace from 'freshservice/Class/announcement-widget/multi-slack-workspace';

module('Unit | Class | multi-slack-workspace', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	function resetFixtures(server){
		server.db.slackWorkspaces.remove()
		server.db.channelGroups.remove()
	}

	hooks.beforeEach(function(){
		this.fetch = this.owner.lookup('service:fetch');
		this.currentUser = this.owner.lookup('service:currentUser');
		stubCurrentAccount({ temp_features: []});
		this.currentAccount = this.owner.lookup('service:currentAccount');
		this.testWorkspaceId = 'test-id'
		this.multiSlackWorkspace = new MultiSlackWorkspace(this, {
			model: { additionalConfig : {slack: {}}},
			updateSlackWorkspacesSchema: () => {/*do nothing */},
			updateSlackGroupsSchema: () => {/*do nothing */ },
			updateModelSlackChannelIds: () => {/*do nothing */ }
		});
	});

	test('should return 2 dependencies on load, when feature is enabled and on edit announcements', async function (assert) {

		this.multiSlackWorkspace.model.additionalConfig.slack.workspace_id = this.testWorkspaceId;

		const sinonContext = getSinonContext();
		const fetchSlackWorkspacesSpy = sinonContext.spy(this.multiSlackWorkspace.fetchSlackWorkspaces, 'perform');
		const fetchSlackGroupsSpy = sinonContext.spy(this.multiSlackWorkspace.fetchSlackGroups, 'perform');

		const dependencies = this.multiSlackWorkspace.getOnLoadDependencies();
		await settled();

		assert.equal(dependencies.length, 2, 'should return 2 dependencies when editing announcement');

		assert.ok(fetchSlackWorkspacesSpy.calledOnce, 'should call fetchSlackWorkspaces on load');
		assert.ok(fetchSlackGroupsSpy.calledOnceWith(this.testWorkspaceId), 'should call fetchSlackGroups on load with respective workspaceId');
	});

	test('should return workspace dependency alone when creating announcement', async function (assert) {
		this.multiSlackWorkspace.model.isNew = true;

		const sinonContext = getSinonContext();
		const fetchSlackWorkspacesSpy = sinonContext.spy(this.multiSlackWorkspace.fetchSlackWorkspaces, 'perform');
		const fetchSlackGroupsSpy = sinonContext.spy(this.multiSlackWorkspace.fetchSlackGroups, 'perform');

		const dependencies = this.multiSlackWorkspace.getOnLoadDependencies();
		await settled();

		assert.equal(dependencies.length, 1, 'should return only workspace dependency when creating announcement');
		assert.ok(fetchSlackWorkspacesSpy.calledOnce, 'should call fetchSlackWorkspaces on load');
		assert.notOk(fetchSlackGroupsSpy.called, 'should not call fetchSlackGroups on load');
	});

	test('should return dependencies along with passed dependency', async function (assert) {
		const dependencies = this.multiSlackWorkspace.getOnLoadDependencies(['test']);
		assert.equal(dependencies.length, 3, 'should return 3 dependencies');
	});

	test('should update slack workspace and groups on load', async function (assert) {

		const slackWorkspaces = this.server.createList('slack-workspace', 2);
		const slackGroups = this.server.createList('channel-group', 2);
		const sinonContext = getSinonContext();
		const updateSlackWorkspacesSpy = sinonContext.spy(this.multiSlackWorkspace, 'updateSlackWorkspacesSchema');
		const updateSlackGroupsSpy = sinonContext.spy(this.multiSlackWorkspace, 'updateSlackGroupsSchema');

		this.multiSlackWorkspace.getOnLoadDependencies();
		await settled();

		assert.ok(updateSlackWorkspacesSpy.calledOnceWith(slackWorkspaces), 'should update slack workspaces');
		assert.ok(updateSlackGroupsSpy.calledOnceWith(slackGroups), 'should update slack groups');
		resetFixtures(this.server);
	});

	test('should fetch slack groups on slack workspace change', async function (assert) {
		const slackGroups = this.server.createList('channel-group', 2);

		const sinonContext = getSinonContext();
		const fetchSlackGroupsSpy = sinonContext.spy(this.multiSlackWorkspace.fetchSlackGroups, 'perform');
		const updateSlackGroupsSpy = sinonContext.spy(this.multiSlackWorkspace, 'updateSlackGroupsSchema');
		const updateSlackChannelIdsSpy = sinonContext.spy(this.multiSlackWorkspace, 'updateModelSlackChannelIds');

		this.multiSlackWorkspace.onSlackWSChange(this.testWorkspaceId);

		await settled();

		assert.ok(fetchSlackGroupsSpy.calledOnce, 'should fetch slack groups on slack workspace change');

		assert.ok(fetchSlackGroupsSpy.calledWith(this.testWorkspaceId), 'should invoke fetchSlackGroups with the correct workspace ID');

		assert.ok(updateSlackGroupsSpy.calledOnceWith(slackGroups), 'should invoke updateSlackGroupsSchema to update it');

		assert.ok(updateSlackChannelIdsSpy.calledOnceWith([]), 'should reset slack channel_ids on Workspace change');
		resetFixtures(this.server);
	});
});
