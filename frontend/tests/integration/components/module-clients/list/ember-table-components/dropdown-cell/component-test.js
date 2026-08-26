import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import CLIENT_FORM_FIELDS from 'freshservice/mirage/fixtures/clients/client-form-fields';
import { hbs } from 'ember-cli-htmlbars';

module(
	'Integration | Component | module-clients/list/ember-table-components/dropdown-cell',
	function (hooks) {
		setupRenderingTest(hooks);

		hooks.beforeEach(function () {
			this.store = this.owner.lookup('service:store');
			// Add a workspace-form-field record to the store
			this.store.pushPayload('workspace-form-field', CLIENT_FORM_FIELDS);
		});

		test('it renders the dropdown value when record and choice exist', async function (assert) {
			this.setProperties({
				column: { name: 'cf_dropdown_field' },
				value: '5712862',
			});

			await render(hbs`
				<ModuleClients::List::EmberTableComponents::DropdownCell
					@column={{this.column}}
					@value={{this.value}}
				/>
    		`);

			assert
				.dom('[data-test-id="dropdown-value-cell"]')
				.hasText('Third Choice');
		});

		test('it renders null when record exists but choice does not', async function (assert) {
			this.setProperties({
				column: { name: 'cf_dropdown_field' },
				value: '1122', // not in choices
			});

			await render(hbs`
				<ModuleClients::List::EmberTableComponents::DropdownCell
					@column={{this.column}}
					@value={{this.value}}
				/>
    		`);

			assert.dom('[data-test-id="dropdown-value-cell"]').hasText('-');
		});

		test('it renders null when record does not exist', async function (assert) {
			this.setProperties({
				column: { name: 'cf_nonexistent_field' },
				value: 'a',
			});

			await render(hbs`
				<ModuleClients::List::EmberTableComponents::DropdownCell
					@column={{this.column}}
					@value={{this.value}}
				/>
    		`);

			assert.dom('[data-test-id="dropdown-value-cell"]').hasText('-');
		});
	}
);
