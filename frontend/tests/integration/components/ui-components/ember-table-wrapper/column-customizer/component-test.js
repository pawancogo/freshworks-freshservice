import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import columnCustomizer, {
	selectors,
} from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-customizer';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { drag } from 'ember-drag-drop-sort/test-support/drag';
import sinon from 'sinon';
import ticketTableHeaders from 'freshservice/mirage/fixtures/ticket-table-headers';

function toJSON() {
	const self = { ...this };
	delete self.toJSON;
	delete self.id;
	return self;
}

const modifiedTableHeaders = ticketTableHeaders.map((item) => {
	const obj = { ...item, toJSON };
	return obj;
});

const viewPreferenceCallbackSpy = sinon.spy();
const mockCloseFnSpy = sinon.spy();

const dropdown = { actions: { close: mockCloseFnSpy } };

const api = {
	headers: 'api/_/tickets/headers',
	view_preference: 'api/_/tickets/set_view_preference',
};

let updatedHeaders = [];

function mockColumnCustomizerCallback({ headers }) {
	updatedHeaders = headers.toArray();
}

module(
	'Integration | Component | UI-components/column-customizer',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(function () {
			this.setProperties({
				config: MODULE_CONFIG,
				headers: modifiedTableHeaders,
				dropdown: dropdown,
				columnCustomizerCallback: mockColumnCustomizerCallback,
				viewPreferenceCallback: viewPreferenceCallbackSpy,
			});
		});

		hooks.afterEach(function () {
			updatedHeaders = [];
		});

		test('Search in headers and add/remove headers and update the column headers ', async function (assert) {
			const successToastrSpy = spyFlashMessage();

			await render(
				hbs`<UiComponents::EmberTableWrapper::ColumnCustomizer
							@config={{this.config}}
							@headers={{this.headers}}
							@dropdown={{this.dropdown}}
							@columnCustomizerCallback={{this.columnCustomizerCallback}} />`
			);
			await columnCustomizer.fillSearchHeader('random');

			assert.equal(columnCustomizer.headersCount, 0); // checking non existing header

			await columnCustomizer.fillSearchHeader('Created Date');

			assert.equal(columnCustomizer.firstHeaderText, 'Created Date');

			assert.notOk(columnCustomizer.isFirstHeaderChecked);

			await columnCustomizer.clickFirstHeaderCheckbox();

			assert.ok(columnCustomizer.isFirstHeaderChecked);

			await columnCustomizer.clickFirstHeaderCheckbox();

			assert.notOk(columnCustomizer.isFirstHeaderChecked);

			await columnCustomizer.fillSearchHeader('Sub-Category'); // searching the nested header

			assert.equal(columnCustomizer.firstHeaderText, 'Category'); // checking the main header of 'Sub-Category(nested header)'

			await columnCustomizer.clickFirstHeaderCheckbox();

			assert.ok(columnCustomizer.isNestedHeadersCheckedwithMainHeader);

			await columnCustomizer.clickUpdateBtn();

			const selectedHeader = updatedHeaders.findBy('label', 'Category');

			assert.equal(selectedHeader.selected, true);

			selectedHeader.nested?.forEach((header) => {
				assert.equal(header.selected, true);
			});

			assert.ok(
				successToastrSpy.calledWith(
					this.intl.t('fs.common.column_customizer.updated') // Columns updated successfully
				)
			);
		});

		test('Should frozen header move to top when updating the headers', async function (assert) {
			const successToastrSpy = spyFlashMessage();

			await render(
				hbs`<UiComponents::EmberTableWrapper::ColumnCustomizer
						@config={{this.config}} @headers={{this.headers}}
						@dropdown={{this.dropdown}}
			 			@columnCustomizerCallback={{this.columnCustomizerCallback}}
			 			@canCustomizeViewPreference={{true}}
			 			@viewPreferenceCallback={{this.viewPreferenceCallback}} />`
			);

			assert.notOk(columnCustomizer.isLastHeaderFrozen);

			await columnCustomizer.clickLastHeaderFreezeBtn();

			assert.ok(columnCustomizer.isLastHeaderFrozen);

			const LastSelectedHeader =
				columnCustomizer.selectedHeaders.objectAt(10).label;

			await columnCustomizer.clickUpdateBtn();

			const movedSelectedHeader =
				columnCustomizer.selectedHeaders.objectAt(1).label; // checking at the 2nd position as there is already one frozen header present

			assert.equal(LastSelectedHeader, movedSelectedHeader); // Frozen headers will move to top on click of update

			const modifiedHeader = updatedHeaders.findBy('label', LastSelectedHeader);

			assert.equal(modifiedHeader.frozen, true);

			assert.ok(
				successToastrSpy.calledWith(
					this.intl.t('fs.common.column_customizer.updated') // Columns updated successfully
				)
			);
		});

		test('Freeze the selected nested header and update the column headers', async function (assert) {
			const successToastrSpy = spyFlashMessage();

			await render(
				hbs`<UiComponents::EmberTableWrapper::ColumnCustomizer
						@config={{this.config}} @headers={{this.headers}}
						@keepCustomizationInLocal={{true}} @dropdown={{this.dropdown}}
			 			@columnCustomizerCallback={{this.columnCustomizerCallback}}
			 			@canCustomizeViewPreference={{true}}
			 			@viewPreferenceCallback={{this.viewPreferenceCallback}} />`
			);

			assert.notOk(columnCustomizer.isNestedHeaderFrozen);

			await columnCustomizer.clickNestedFreezebtn();

			assert.ok(columnCustomizer.isNestedHeaderFrozen);

			await columnCustomizer.clickUpdateBtn();

			const modifiedHeader = updatedHeaders.findBy('label', 'Category');
			const modifiedNestedHeader = modifiedHeader.nested.find(
				(nestedHeader) => nestedHeader.label === 'Item'
			);
			assert.equal(modifiedNestedHeader.frozen, true);

			assert.ok(
				successToastrSpy.calledWith(
					this.intl.t('fs.common.column_customizer.updated') // Columns updated successfully
				)
			);
		});

		test('Add/remove the nested headers and update the column headers in local by passing "keepCustomizationInLocal" prop', async function (assert) {
			const successToastrSpy = spyFlashMessage();

			await render(
				hbs`<UiComponents::EmberTableWrapper::ColumnCustomizer
							@config={{this.config}}
							@headers={{this.headers}}
							@keepCustomizationInLocal={{true}}
							@dropdown={{this.dropdown}}
							@columnCustomizerCallback={{this.columnCustomizerCallback}}
							@canCustomizeViewPreference={{true}}
							@viewPreferenceCallback={{this.viewPreferenceCallback}} />`
			);
			await columnCustomizer.fillSearchHeader('Category');

			await columnCustomizer.clickFirstNestedHeaderCheckbox();

			assert.ok(columnCustomizer.isFirstNestedHeaderChecked);

			await columnCustomizer.clickFirstNestedHeaderCheckbox();

			assert.notOk(columnCustomizer.isFirstNestedHeaderChecked);

			await columnCustomizer.clickUpdateBtn();

			assert.ok(
				successToastrSpy.calledWith(
					this.intl.t('fs.common.column_customizer.updated') // Columns updated successfully
				)
			);
		});

		test('Add/remove the nested-headers/headers with freezing the header/nested-headers', async function (assert) {
			const successToastrSpy = spyFlashMessage();

			await render(
				hbs`<UiComponents::EmberTableWrapper::ColumnCustomizer
							@config={{this.config}}
							@workspaceId={{1}}
							@headers={{this.headers}}
							@dropdown={{this.dropdown}}
							@columnCustomizerCallback={{this.columnCustomizerCallback}}
							@canCustomizeViewPreference={{true}}
							@viewPreferenceCallback={{this.viewPreferenceCallback}} />`
			);

			await columnCustomizer.fillSearchHeader('Category');

			await columnCustomizer.clickFirstNestedHeaderCheckbox();
			assert.ok(columnCustomizer.isFirstNestedHeaderChecked);

			await columnCustomizer.clickNestedFreezebtn();

			await columnCustomizer.clickUpdateBtn();

			const modifiedHeader = updatedHeaders.findBy('label', 'Category');

			assert.equal(modifiedHeader.nested[0].selected, true);
			assert.equal(modifiedHeader.nested[0].frozen, true);

			assert.ok(
				successToastrSpy.calledWith(
					this.intl.t('fs.common.column_customizer.updated') // Columns updated successfully
				)
			);

			await columnCustomizer.fillSearchHeader('Category');

			// checking all the nested headers are checked
			await columnCustomizer.clickFirstHeaderCheckbox();
			assert.ok(columnCustomizer.isNestedHeadersCheckedwithMainHeader);

			await columnCustomizer.clickFirstNestedHeaderCheckbox();
			assert.notOk(columnCustomizer.isFirstNestedHeaderChecked);

			await columnCustomizer.clickFirstNestedHeaderCheckbox();
			assert.ok(columnCustomizer.isFirstNestedHeaderChecked);

			await columnCustomizer.clickUpdateBtn();

			const selectedHeader = updatedHeaders.findBy('label', 'Category');

			assert.equal(selectedHeader.selected, true);
			assert.equal(selectedHeader.nested[0].selected, true);

			assert.ok(
				successToastrSpy.calledWith(
					this.intl.t('fs.common.column_customizer.updated') // Columns updated successfully
				)
			);

			// checking nested headers unchecked
			await columnCustomizer.clickFirstHeaderCheckbox();
			assert.notOk(columnCustomizer.isNestedHeadersCheckedwithMainHeader);

			await columnCustomizer.clickUpdateBtn();

			const uncheckedHeader = updatedHeaders.findBy('label', 'Category');

			assert.equal(uncheckedHeader.selected, false);

			uncheckedHeader.nested.forEach((nestedHeader) => {
				assert.equal(nestedHeader.selected, false);
			});

			assert.ok(
				successToastrSpy.calledWith(
					this.intl.t('fs.common.column_customizer.updated') // Columns updated successfully
				)
			);
		});

		test('Should update the view preference', async function (assert) {
			const successToastrSpy = spyFlashMessage();

			await render(
				hbs`<UiComponents::EmberTableWrapper::ColumnCustomizer
							@config={{this.config}}
							@headers={{this.headers}}
							@dropdown={{this.dropdown}}
							@columnCustomizerCallback={{this.columnCustomizerCallback}}
							@canCustomizeViewPreference={{true}}
							@viewPreferenceCallback={{this.viewPreferenceCallback}} />`
			);

			const selectedView = columnCustomizer.activeViewText;

			await columnCustomizer.clickInActiveViewBtn();

			assert.notEqual(columnCustomizer.activeViewText, selectedView);

			await columnCustomizer.clickUpdateBtn();

			assert.ok(viewPreferenceCallbackSpy.calledWith('compact'));

			assert.ok(
				successToastrSpy.calledWith(
					this.intl.t('fs.common.column_customizer.table.view_preference_updated') // Table view updated successfully
				)
			);
		});

		test('Should update the view preference only in local by passing "keepCustomizationInLocal" prop', async function (assert) {
			const successToastrSpy = spyFlashMessage();

			await render(
				hbs`<UiComponents::EmberTableWrapper::ColumnCustomizer
							@config={{this.config}}
							@headers={{this.headers}}
							@keepCustomizationInLocal={{true}}
							@dropdown={{this.dropdown}}
							@columnCustomizerCallback={{this.columnCustomizerCallback}}
							@canCustomizeViewPreference={{true}}
							@viewPreferenceCallback={{this.viewPreferenceCallback}} />`
			);

			const selectedView = columnCustomizer.activeViewText;

			await columnCustomizer.clickInActiveViewBtn();

			assert.notEqual(columnCustomizer.activeViewText, selectedView);

			await columnCustomizer.clickUpdateBtn();

			assert.ok(viewPreferenceCallbackSpy.calledWith('table'));

			assert.ok(
				successToastrSpy.calledWith(
					this.intl.t('fs.common.column_customizer.table.view_preference_updated') // Table view updated successfully
				)
			);
		});

		test('Drag and drop the second header to top in selected headers', async function (assert) {
			await render(
				hbs`<UiComponents::EmberTableWrapper::ColumnCustomizer
							@config={{this.config}}
							@headers={{this.headers}}
							@dropdown={{this.dropdown}}
							@columnCustomizerCallback={{this.columnCustomizerCallback}}
							@canCustomizeViewPreference={{true}}
							@viewPreferenceCallback={{this.viewPreferenceCallback}} />`
			);

			const secondSelectedHeader =
				columnCustomizer.selectedHeaders.objectAt(1).label;

			await drag(
				'mouse',
				selectors.selectedSecondHeader,
				() => ({ dy: -100, dx: 0 }) // moving the second header to top
			);
			assert.equal(
				secondSelectedHeader,
				columnCustomizer.selectedHeaders.objectAt(0).label
			);
		});

		test('Should close the column customizer popup', async function (assert) {
			await render(
				hbs`<UiComponents::EmberTableWrapper::ColumnCustomizer
							@config={{this.config}}
							@headers={{this.headers}}
							@dropdown={{this.dropdown}}
							@columnCustomizerCallback={{this.columnCustomizerCallback}}
							@canCustomizeViewPreference={{true}}
							@viewPreferenceCallback={{this.viewPreferenceCallback}} />`
			);

			await columnCustomizer.clickCloseBtn();

			assert.ok(mockCloseFnSpy.called); // checking closeColumnCustomizerDropdown is called
		});

		test('Should focus the search input on focus of bottom indicator when view preferences is not present', async function (assert) {
			await render(
				hbs`<UiComponents::EmberTableWrapper::ColumnCustomizer
							@config={{this.config}}
							@headers={{this.headers}}
							@dropdown={{this.dropdown}}
							@columnCustomizerCallback={{this.columnCustomizerCallback}}
							@viewPreferenceCallback={{this.viewPreferenceCallback}} />`
			);

			await columnCustomizer.focusBottomIndicator();
			assert.dom(selectors.headerInput).isFocused();
		});

		test('Should focus the active view preference and update button on focus of bottom indicator and top indicators', async function (assert) {
			await render(
				hbs`<UiComponents::EmberTableWrapper::ColumnCustomizer
							@config={{this.config}}
							@headers={{this.headers}}
							@dropdown={{this.dropdown}}
							@columnCustomizerCallback={{this.columnCustomizerCallback}}
							@canCustomizeViewPreference={{true}}
							@viewPreferenceCallback={{this.viewPreferenceCallback}} />`
			);

			await columnCustomizer.focusBottomIndicator();
			assert.dom(selectors.activeViewBtn).isFocused();

			await columnCustomizer.focusTopIndicator();
			assert.dom(selectors.updateBtn).isFocused();
		});

		test('Should throw 500-SomethingWentWrong error toaster when updating the headers', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');

			this.server.post(api.headers, null, 500);

			await render(
				hbs`<UiComponents::EmberTableWrapper::ColumnCustomizer
							@config={{this.config}}
							@headers={{this.headers}}
							@dropdown={{this.dropdown}}
							@columnCustomizerCallback={{this.columnCustomizerCallback}}
							@canCustomizeViewPreference={{true}}
							@viewPreferenceCallback={{this.viewPreferenceCallback}} />`
			);

			await columnCustomizer.fillSearchHeader('State');

			await columnCustomizer.clickFirstHeaderCheckbox();

			await columnCustomizer.clickUpdateBtn();
			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong'))
			);
		});

		test('Should throw 500-SomethingWentWrong error toaster when updating the view preference', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');

			this.server.put(api.view_preference, null, 500);

			await render(
				hbs`<UiComponents::EmberTableWrapper::ColumnCustomizer
							@config={{this.config}}
							@headers={{this.headers}}
							@dropdown={{this.dropdown}}
							@columnCustomizerCallback={{this.columnCustomizerCallback}}
							@canCustomizeViewPreference={{true}}
							@viewPreferenceCallback={{this.viewPreferenceCallback}} />`
			);

			await columnCustomizer.clickInActiveViewBtn();

			await columnCustomizer.clickUpdateBtn();

			assert.ok(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong'))
			);
		});
	}
);
