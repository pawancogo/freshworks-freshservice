import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from "ember-cli-mirage/test-support";

import {
	CUSTOM_EMAIL_TYPE, OPTION_LABEL_PATH
} from 'freshservice/constants/common/groups-users-field';
import SelectedOptionsObjects from 'freshservice/tests/pages/components/app-components/group-users-select/selected-options';

module('Integration | Component | app-components/group-users-select/selected-options', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);

	hooks.beforeEach(function(){
		this.store = this.owner.lookup('service:store');
	});

	async function renderComponent(){
		await render(hbs `
			<div class="ember-power-select-multiple-option">
				<AppComponents::GroupUsersSelect::SelectedOptions
					@option={{this.option}} />
			</div>
		`);
	}

  test('it renders group option', async function(assert) {
		let groupName = 'Group 1';
		this.option = this.store.createRecord('group', {
			name: groupName
		});
		await renderComponent();

		assert.equal(SelectedOptionsObjects.primaryLabel, groupName);
		assert.notOk(SelectedOptionsObjects.secondaryLabel.isVisible, 'Secondary label not available for group');
		assert.notOk(SelectedOptionsObjects.hasErrorClass, 'No error class for a group option');
	});

	test('it renders agent option', async function (assert) {
		let name = 'John Smith',
			email = 'john.smith@freshservice.com';
		this.option = this.store.createRecord('agent', {
			name, email
		});
		await renderComponent();

		assert.equal(SelectedOptionsObjects.primaryLabel, name);
		assert.equal(SelectedOptionsObjects.secondaryLabel.text, `(${email})`);
		assert.notOk(SelectedOptionsObjects.hasErrorClass, 'No error class for an agent option');
	});

	test('it renders requester option', async function (assert) {
		let name = 'John Smith',
			primaryEmail = 'john.smith@freshservice.com';
		this.option = this.store.createRecord('requester', {
			name, primaryEmail
		});
		await renderComponent();

		assert.equal(SelectedOptionsObjects.primaryLabel, name);
		assert.equal(SelectedOptionsObjects.secondaryLabel.text, `(${primaryEmail})`);
		assert.notOk(SelectedOptionsObjects.hasErrorClass, 'No error class for an requester option');
	});

	test('it renders custom email option', async function (assert) {
		// Proper custom email
		let customEmail = 'john.smith@freshservice.com';
		this.option = {
			type: CUSTOM_EMAIL_TYPE
		};
		this.option[OPTION_LABEL_PATH] = customEmail;

		await renderComponent();

		assert.equal(SelectedOptionsObjects.primaryLabel, customEmail);
		assert.notOk(SelectedOptionsObjects.secondaryLabel.isVisible, 'Secondary label not available for custom email');
		assert.notOk(SelectedOptionsObjects.hasErrorClass, 'No error class for a proper custom email');

		// Improper custom email
		customEmail = 'john.smith';
		this.option[OPTION_LABEL_PATH] = customEmail;

		await renderComponent();
		assert.equal(SelectedOptionsObjects.primaryLabel, customEmail);
		assert.ok(SelectedOptionsObjects.hasErrorClass, 'Error class present for an improper custom email');
	});
});
