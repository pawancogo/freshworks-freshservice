import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, triggerKeyEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from "ember-cli-mirage/test-support";
import {
	typeInSearch, clickTrigger, selectChoose
} from 'ember-power-select/test-support/helpers'

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import GroupUsersSelectObjects from 'freshservice/tests/pages/components/app-components/group-users-select';

const FIELD_DD_SELECTOR = '[data-test-field-name="notify"] .ember-basic-dropdown';

const TEST_CURRENT_USER = {
	privileges: ['view_contacts'],
};

module('Integration | Component | app-components/group-users-select', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function(){
		this.server.get("/api/_/requesters");
		let store = this.owner.lookup('service:store');
		this.agentsGroupsService = this.owner.lookup('service:agents-groups');
		this.requestersMRs = this.server.createList('requester', 5);

		this.formSchema = {
			name: 'new-email-form',
			formOptions: { class: 'ember-form' },
			fields: [{
				name: 'notify',
				label: 'Notify',
				placeholder: 'Search for groups or users',
				inputType: 'render-component',
				required: true,
				editable: true,
				autocomplete: 'off',
				fieldOptions: {
					componentPath: 'app-components/group-users-select'
				}
			}]
		};
		this.model = store.createRecord('email-communication');
	})

	async function renderComponent(){
		await render(hbs`
			<DynamicFormFor
				@schema={{this.formSchema}}
				@model={{this.model}} as |f|>
				<f.drawForm />
			</DynamicFormFor>
		`);
	}

  test('it renders', async function(assert) {
		await renderComponent();

		assert.equal(GroupUsersSelectObjects.label.text, 'Notify *');
		assert.equal(GroupUsersSelectObjects.placeholderValue, 'Search for groups or users');

		await clickTrigger(FIELD_DD_SELECTOR);

		assert.ok(GroupUsersSelectObjects.groupsTab.isVisible);
		// assert.ok(GroupUsersSelectObjects.usersTab.isSelected);

		assert.ok(GroupUsersSelectObjects.usersTab.isVisible);
  });

	test('it renders groups and users tabs with correct data', async function(assert) {

		stubCurrentUser(TEST_CURRENT_USER);
		await renderComponent();

		await clickTrigger(FIELD_DD_SELECTOR);

		assert.ok(GroupUsersSelectObjects.groups.objectAt(0).typeLabel.includes(this.intl.t('fs.common.agent_group')),
			'Groups tab has groups');

		await GroupUsersSelectObjects.usersTab.click();

		assert.ok(GroupUsersSelectObjects.users.objectAt(0).typeLabel.includes(this.intl.t('fs.common.agent')),
			'Users tab has agents');

		let lastUserIndex = GroupUsersSelectObjects.users.length - 1;

		assert.ok(GroupUsersSelectObjects.users.objectAt(lastUserIndex).typeLabel.includes(this.intl.t('fs.common.requester')),
			'Users tab has requesters');
	});

	test('search functionality works', async function(assert) {
		await renderComponent();

		await clickTrigger(FIELD_DD_SELECTOR);

		// Search for groups
		await typeInSearch('Capacity Management Team');

		assert.ok(GroupUsersSelectObjects.groups.objectAt(0).text.includes('Capacity Management Team'),
			'Searched group is present');

		await typeInSearch('Agent One');

		assert.equal(GroupUsersSelectObjects.groups.length, 0, 'No groups found with the searched term');

		assert.ok(GroupUsersSelectObjects.noOptionsMessageShown, 'No options found message is displayed');

		await GroupUsersSelectObjects.usersTab.click();

		assert.ok(GroupUsersSelectObjects.users.objectAt(0).text.includes('Agent One'),
			'Searched agent is present');

		await typeInSearch('Aaron');

		await GroupUsersSelectObjects.usersTab.click();
		assert.ok(GroupUsersSelectObjects.users.objectAt(0).text.includes('Aaron'),
			'Searched requester is present');
	});

	test('Selecting options works as expected', async function(assert) {

		stubCurrentUser(TEST_CURRENT_USER);
		await renderComponent();

		// Select group
		await selectChoose(FIELD_DD_SELECTOR, '.ember-power-select-option', 0);

		assert.equal(GroupUsersSelectObjects.selectedOptions.length, 1, 'Group is selected');

		// Select agent
		await clickTrigger(FIELD_DD_SELECTOR);
		await GroupUsersSelectObjects.usersTab.click();
		await selectChoose(FIELD_DD_SELECTOR, '.ember-power-select-option', 0);

		assert.equal(GroupUsersSelectObjects.selectedOptions.length, 2, 'Agent is selected');

		// Selecting first requester
		await clickTrigger(FIELD_DD_SELECTOR);
		await GroupUsersSelectObjects.usersTab.click();
		await selectChoose(FIELD_DD_SELECTOR, '.ember-power-select-option', this.agentsGroupsService.agents.length);

		let selectedOptionsLength = GroupUsersSelectObjects.selectedOptions.length;
		assert.equal(selectedOptionsLength, 3, 'Requester is selected');

		// Removing the options
		for (let i = 0; i < selectedOptionsLength; i++) {
			await GroupUsersSelectObjects.selectedOptions.objectAt(0).remove();
		}
		assert.equal(GroupUsersSelectObjects.selectedOptions.length, 0, 'All options are removed');
	});

	test('free text email adding and removing is working', async function(assert) {
		// Returning empty array for requesters search as we show free text email only
		// when results are empty
		this.server.get('/api/_/search/autocomplete/requesters', () => {
			return {
				results: []
			};
		});
		await renderComponent();

		await clickTrigger(FIELD_DD_SELECTOR);

		let freeTextEmail = 'john.smith@freshservice.com';

		await typeInSearch(freeTextEmail);

		await triggerKeyEvent('.ember-power-select-trigger-multiple-input', 'keydown', 'Enter');

		assert.ok(GroupUsersSelectObjects.selectedOptions.objectAt(0).text.includes(freeTextEmail), 'Free text email is added');

	});

});
