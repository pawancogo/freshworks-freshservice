import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { A } from '@ember/array';
import { StubReactComponent } from 'freshservice/tests/lib/react-mfe-test-utils';

module('Integration | Component | admin/document-templates/form/placeholder-list/component', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function() {
		// Stub React component to prevent loading errors
		this.reactStub = new StubReactComponent();

		this.intl = this.owner.lookup('service:intl');
		this.store = this.owner.lookup('service:store');

		// Create a mock modalSchema with form containing deleted_field_ids
		set(this, 'modalSchema', {
			form: {
				deleted_field_ids: [],
				fields: A([])
			}
		});

		// Create a mock placeholder list
		set(this, 'placeholderList', A([
			{
				_id: '1',
				label: 'employee.name',
				type: 'dropdown',
				choices: [
					{ id: 'c1', value: 'Option 1' },
					{ id: 'c2', value: 'Option 2' }
				],
				fieldOptions: {}
			},
			{
				_id: '2',
				label: 'current.date',
				type: 'date_time',
				choices: [],
				fieldOptions: {}
			}
		]));

		set(this, 'showDataTypeNotSelectedWarning', false);
		set(this, 'showDropdownChoicesErrorOnFields', false);
		set(this, 'isEditPage', false);
	});

	hooks.afterEach(function() {
		this.reactStub.restore();
	});

	test('it renders the placeholder list component', async function(assert) {
		assert.expect(1);

		await render(hbs`
			<Admin::DocumentTemplates::Form::PlaceholderList
				@placeholderList={{this.placeholderList}}
				@showDataTypeNotSelectedWarning={{this.showDataTypeNotSelectedWarning}}
				@showDropdownChoicesErrorOnFields={{this.showDropdownChoicesErrorOnFields}}
				@modalSchema={{this.modalSchema}}
				@isEditPage={{this.isEditPage}}
			/>
		`);

		assert.dom('#placeholder-fields-list').exists('Placeholder list is rendered');
	});

	test('it renders with showDropdownChoicesErrorOnFields class when error flag is set', async function(assert) {
		set(this, 'showDropdownChoicesErrorOnFields', true);

		await render(hbs`
			<Admin::DocumentTemplates::Form::PlaceholderList
				@placeholderList={{this.placeholderList}}
				@showDataTypeNotSelectedWarning={{this.showDataTypeNotSelectedWarning}}
				@showDropdownChoicesErrorOnFields={{this.showDropdownChoicesErrorOnFields}}
				@modalSchema={{this.modalSchema}}
				@isEditPage={{this.isEditPage}}
			/>
		`);

		assert.dom('.ember-table-wrapper').hasClass('show-dropdown-choices-error', 'Has error class when showDropdownChoicesErrorOnFields is true');
	});

	test('it renders with showDataTypeNotSelectedErrorOnFields class when error flag is set', async function(assert) {
		set(this, 'showDataTypeNotSelectedErrorOnFields', true);

		await render(hbs`
			<Admin::DocumentTemplates::Form::PlaceholderList
				@placeholderList={{this.placeholderList}}
				@showDataTypeNotSelectedWarning={{this.showDataTypeNotSelectedWarning}}
				@showDropdownChoicesErrorOnFields={{this.showDropdownChoicesErrorOnFields}}
				@showDataTypeNotSelectedErrorOnFields={{this.showDataTypeNotSelectedErrorOnFields}}
				@modalSchema={{this.modalSchema}}
				@isEditPage={{this.isEditPage}}
			/>
		`);

		assert.dom('.ember-table-wrapper').hasClass('show-unselected-field-type-error', 'Has error class when showDataTypeNotSelectedErrorOnFields is true');
	});
});
