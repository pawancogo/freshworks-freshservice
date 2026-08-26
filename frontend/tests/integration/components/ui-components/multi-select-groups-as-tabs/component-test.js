import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { setProperties, set } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import {
	typeInSearch,
	clickTrigger,
	selectChoose,
} from 'ember-power-select/test-support/helpers';
import { create } from 'ember-cli-page-object';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import MultiSelectPageObject from 'freshservice/tests/pages/components/ui-components/multi-select-groups-as-tabs';

const MultiSelectObject = create(MultiSelectPageObject);

const FIELD_DD_SELECTOR =
	'[data-test-id="multi-select-with-tabs"] .ember-basic-dropdown';

module(
	'Integration | Component | ui-components/multi-select-groups-as-tabs',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			set(this, 'sinon', getSinonContext());
			this.store = this.owner.lookup('service:store');
			this.server.createList('requester', 5);
			this.server.get('/api/_/requesters');
			let requesters = await this.store.query('requester', {});
			requesters = requesters.toArray();

			const initialOptions = [
				{
					id: 'requesters',
					groupName: 'Requesters',
					options: requesters,
				},
			];

			setProperties(this, {
				onSearch: this.sinon.spy(),
				initialOptions,
			});
		});

		async function renderComponent() {
			await render(hbs`
			<UiComponents::MultiSelectGroupsAsTabs
				@options={{this.initialOptions}}
				@object = {{this}}
				@search = {{this.onSearch}}
				@propertyName = "responders"
				@optionLabelPath = "nameWithType"
				@placeholder = {{t "fs.tickets.oncall_details.add_responders_placeholder" }}
				@labelClasses = "hide"
			/>
		`);
		}

		test('it renders', async function (assert) {
			await renderComponent();

			assert.equal(
				MultiSelectObject.placeholderValue,
				t('fs.tickets.oncall_details.add_responders_placeholder'),
				'Placeholder is visible'
			);

			await clickTrigger(FIELD_DD_SELECTOR);

			assert.ok(MultiSelectObject.requestersTab.isVisible);
		});

		test('it renders tabs with correct data', async function (assert) {
			await renderComponent();

			await clickTrigger(FIELD_DD_SELECTOR);

			assert.true(
				MultiSelectObject.options
					.objectAt(0)
					.text.includes(this.initialOptions[0].options.objectAt(0).name),
				'Requester name is visible'
			);
			assert.ok(
				MultiSelectObject.options
					.objectAt(0)
					.typeLabel.includes(this.intl.t('fs.common.requester')),
				'Requester tab has requesters'
			);
		});

		test('Selecting options works as expected', async function (assert) {
			await renderComponent();

			await clickTrigger(FIELD_DD_SELECTOR);

			await selectChoose(FIELD_DD_SELECTOR, '.ember-power-select-option', 0);

			assert.equal(
				MultiSelectObject.selectedOptions.length,
				1,
				'Requester is selected'
			);

			const selectedOptionsLength = MultiSelectObject.selectedOptions.length;

			// Removing the options
			for (let i = 0; i < selectedOptionsLength; i++) {
				await MultiSelectObject.selectedOptions.objectAt(0).remove();
			}
			assert.equal(
				MultiSelectObject.selectedOptions.length,
				0,
				'All options are removed'
			);
		});

		test('search functionality works', async function (assert) {
			await renderComponent();

			await clickTrigger(FIELD_DD_SELECTOR);

			await typeInSearch('Requester One');

			assert.ok(this.onSearch.calledWith('Requester One'), 'Search works');
		});

		test('close functionality works', async function (assert) {
			await renderComponent();

			await clickTrigger(FIELD_DD_SELECTOR);

			assert.true(MultiSelectObject.dropdownOptionsShown, 'Dropdown is open');

			await MultiSelectObject.input.click();

			assert.false(
				MultiSelectObject.dropdownOptionsShown,
				'Dropdown is closed'
			);
		});
	}
);
