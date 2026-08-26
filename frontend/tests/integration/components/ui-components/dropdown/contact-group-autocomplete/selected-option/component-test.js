import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { set } from '@ember/object';
import { create } from 'ember-cli-page-object';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import workspaces from 'freshservice/mirage/fixtures/workspaces/list';

module('Integration | Component | ui-components/dropdown/contact-group-autocomplete/selected-option', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);

	hooks.beforeEach(function() {
		set(this, 'store', this.owner.lookup('service:store'));
		this.store.pushPayload(workspaces);
		stubCurrentAccount({
			msp: true,
		});
	});

	hooks.afterEach(function() {
		this.store.unloadAll('workspace');
	});

  test('MSP_ENV: it renders workspace option when workspace id is provided', async function(assert) {
		this.set('option', {
			workspace_id: 8,
			id: 1,
			value: 'Test Workspace',
		});

		await render(hbs`<UiComponents::Dropdown::ContactGroupAutocomplete::SelectedOption
			@option={{this.option}}
		/>`);

		assert.dom(`[data-test-id=selected-option-${this.option.id}]`).hasText('Test Workspace (HR Admin)', 'Workspace name is displayed');
  });

  test('MSP_ENV: it renders workspace option when workspace object is provided', async function(assert) {
		this.set('option', {
			workspace: {
				id: 8,
				name: 'HR Admin',
			},
			id: 1,
			value: 'Test Workspace',
		});

		await render(hbs`<UiComponents::Dropdown::ContactGroupAutocomplete::SelectedOption
			@option={{this.option}}
		/>`);

		const selectedOptionPageObject = create({
			scope: `[data-test-id=selected-option-${this.option.id}]`,
		});

		assert.equal(selectedOptionPageObject.text, 'Test Workspace (HR Admin)', 'Workspace name is displayed');
  });
});
