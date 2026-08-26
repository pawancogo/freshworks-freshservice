import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { setupMirage } from "ember-cli-mirage/test-support";
import {
	typeInSearch, clickTrigger, selectChoose
} from 'ember-power-select/test-support/helpers'
import { create } from 'ember-cli-page-object';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import UsersGroupsSelectPageObject from 'freshservice/tests/pages/components/app-components/users-groups-select';

const UsersGroupsSelectObject = create(UsersGroupsSelectPageObject);

const FIELD_DD_SELECTOR = '[data-test-id="multi-select-with-tabs"] .ember-basic-dropdown';

module('Integration | Component | app-components/users-groups-select', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	
	hooks.beforeEach(async function(){
		this.agentsGroupsService = this.owner.lookup('service:agents-groups');
		this.requestersMRs = this.server.createList('requester', 5);
		this.server.get("/api/_/requesters");
		this.tabs = ['agentGroups', 'agents', 'requesters'];
	});
	
	async function renderComponent(){
		await render(hbs`
			<div class="ember-form">
				<form>
					<AppComponents::UsersGroupsSelect
						@object = {{this}}
						@propertyName = "responders"
						@modules = {{this.tabs}}
						@placeholder = {{t "fs.tickets.oncall_details.add_responders_placeholder" }}
						@labelClasses = "hide"
					/>
				</form>
			</div>
		`);
	}

  test('it renders', async function(assert) {
		await renderComponent();

		assert.equal(
			UsersGroupsSelectObject.placeholderValue,
			t('fs.tickets.oncall_details.add_responders_placeholder'),
			'Placeholder is  visible'
		);
		
		await clickTrigger(FIELD_DD_SELECTOR);
		
		assert.ok(UsersGroupsSelectObject.groupsTab.isVisible);
		assert.ok(UsersGroupsSelectObject.agentsTab.isVisible);
		assert.ok(UsersGroupsSelectObject.requestersTab.isVisible);
  });
	
	test('it renders tabs with correct data', async function(assert) {
		await renderComponent();

		await clickTrigger(FIELD_DD_SELECTOR);

		assert.equal(UsersGroupsSelectObject.options.length, this.agentsGroupsService.groups.length, 'Groups are rendered');
		assert.ok(UsersGroupsSelectObject.options.objectAt(0).typeLabel.includes(this.intl.t('fs.common.agent_group')),
			'Groups tab has groups');

		await UsersGroupsSelectObject.agentsTab.click();

		//1 agent is marked as deleted in the fixture which gets filtered in the componennt
		assert.equal(UsersGroupsSelectObject.options.length, this.agentsGroupsService.agents.length - 1, 'Agents are rendered');
		assert.ok(UsersGroupsSelectObject.options.objectAt(0).typeLabel.includes(this.intl.t('fs.common.agent')),
			'Agent tab has agents');
		
		await UsersGroupsSelectObject.requestersTab.click();
		
		assert.equal(UsersGroupsSelectObject.options.length, this.requestersMRs.length, 'Requesters are rendered');
		assert.ok(UsersGroupsSelectObject.options.objectAt(0).typeLabel.includes(this.intl.t('fs.common.requester')),
		'Requester tab has requesters');
	});

	test('search functionality works', async function(assert) {
		await renderComponent();

		await clickTrigger(FIELD_DD_SELECTOR);

		// Search for groups
		await typeInSearch('Capacity Management Team');

		assert.ok(UsersGroupsSelectObject.options.objectAt(0).text.includes('Capacity Management Team'),
			'Searched group is present');

		await typeInSearch('Agent One');

		assert.equal(UsersGroupsSelectObject.options.length, 0, 'No groups found with the searched term');

		assert.ok(UsersGroupsSelectObject.noOptionsMessageShown, 'No options found message is displayed');

		await UsersGroupsSelectObject.agentsTab.click();

		assert.ok(UsersGroupsSelectObject.options.objectAt(0).text.includes('Agent One'),
			'Searched agent is present');
	});

	test('it renders agents and requesters in same list if user is passed in modules and search user works', async function(assert) {
		this.tabs = ['agentGroups', 'users'];
		
		await renderComponent();

		await clickTrigger(FIELD_DD_SELECTOR);
		
		assert.ok(UsersGroupsSelectObject.groupsTab.isVisible);
		assert.ok(UsersGroupsSelectObject.usersTab.isVisible);

		await UsersGroupsSelectObject.usersTab.click();

		assert.ok(UsersGroupsSelectObject.options.objectAt(0).typeLabel.includes(this.intl.t('fs.common.agent')),
			'Agent tab has agents');
		
		const lastUserIndex = UsersGroupsSelectObject.options.length - 1;

		assert.ok(UsersGroupsSelectObject.options.objectAt(lastUserIndex).typeLabel.includes(this.intl.t('fs.common.requester')),
			'Users tab has requesters');
		
		await typeInSearch('Support Man');

		assert.ok(UsersGroupsSelectObject.options.objectAt(0).text.includes('Support Man'),
			'Searched user is present');
	});

	test('Selecting options works as expected', async function(assert) {
		await renderComponent();

		await clickTrigger(FIELD_DD_SELECTOR);
		
		// Select group
		await selectChoose(FIELD_DD_SELECTOR, '.ember-power-select-option', 0);

		assert.equal(UsersGroupsSelectObject.selectedOptions.length, 1, 'Group is selected');

		// Select agent
		await UsersGroupsSelectObject.agentsTab.click();
		await selectChoose(FIELD_DD_SELECTOR, '.ember-power-select-option', 0);

		assert.equal(UsersGroupsSelectObject.selectedOptions.length, 2, 'Agent is selected');

		await UsersGroupsSelectObject.requestersTab.click();
		await selectChoose(FIELD_DD_SELECTOR, '.ember-power-select-option',0);
		
		assert.equal(UsersGroupsSelectObject.selectedOptions.length, 3, 'Requester is selected');

		const selectedOptionsLength = UsersGroupsSelectObject.selectedOptions.length;

		// Removing the options
		for (let i = 0; i < selectedOptionsLength; i++) {
			await UsersGroupsSelectObject.selectedOptions.objectAt(0).remove();
		}
		assert.equal(UsersGroupsSelectObject.selectedOptions.length, 0, 'All options are removed');
	});
});
