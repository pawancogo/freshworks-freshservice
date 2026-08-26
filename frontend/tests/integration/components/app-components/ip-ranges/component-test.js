import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { A } from '@ember/array';
import { t } from 'ember-intl/test-support';
import { set, setProperties } from '@ember/object';
import { create } from 'ember-cli-page-object';

import IPRangesObject from 'freshservice/tests/pages/components/app-components/ip-ranges';

const IPRanges = create(IPRangesObject);

const testData = [
	{ start: '123.0.0.1', end: '124.0.0.0' },
	{ start: '125.0.0.1', end: '126.0.0.0' },
];

module('Integration | Component | app-components/ip-ranges', function (hooks) {
	setupRenderingTest(hooks);

	const renderComponent = () => {
		return render(hbs`<AppComponents::IpRanges
			@ipRanges={{this.ipRanges}}
			@showErrorMessage = {{this.showErrorMessage}}
			@ipLimit = {{this.ipLimit}}
			@disableAddTooltip = {{this.disableAddTooltip}}
		/>`);
	};

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
	});

	test('it renders', async function (assert) {
		set(this, 'ipRanges', A([]));
		await renderComponent();

		const ipRangeRows = IPRanges.ipRangeRows;
		const firstIPRangeRow = ipRangeRows[0].ipRangeRow;

		assert.equal(IPRanges.header.text, t('fs.ip_ranges.label'), 'renders header successfully');

		// when @ipRanges is empty, should render empty ip range row
		assert.equal(ipRangeRows.length, 1, 'renders initially one IP range row successfully');
		assert.ok(firstIPRangeRow.delete.isVisible, 'renders delete button');
		assert.ok(firstIPRangeRow.delete.disabled, 'delete button is disabled');
		assert.equal(firstIPRangeRow.startIPInputField.placeholder, t('fs.ip_ranges.start_ip'), 'renders start ip input field with placeholder');
		assert.equal(firstIPRangeRow.startIPInputField.value.length, 0, 'renders empty start ip input field');
		assert.ok(firstIPRangeRow.text.includes(t('fs.ip_ranges.to')), 'renders "to" label successfully');
		assert.equal(firstIPRangeRow.endIPInputField.placeholder, t('fs.ip_ranges.end_ip'), 'renders end ip input field with placeholder');
		assert.equal(firstIPRangeRow.endIPInputField.value.length, 0, 'renders empty end ip input field');

		assert.equal(IPRanges.addNewIPRangeButton.text, t('fs.form.button.add_new'), 'renders add new button');
		assert.ok(IPRanges.addNewIPRangeButton.addIcon.isVisible, 'renders addIcon successfully');
	});

	test('renders ip ranges row', async function(assert) {
		const ipRangeFragments = testData.map((data) => this.store.createFragment('fragments/ip-range', { ...data }));
		this.ipRanges = A(ipRangeFragments);

		await renderComponent(ipRangeFragments);

		const ipRangeRows = IPRanges.ipRangeRows;
		assert.expect(ipRangeRows.length * 3 + 1);

		assert.equal(ipRangeRows.length, testData.length, 'renders IP range rows successfully');

		ipRangeRows.forEach(({ipRangeRow}, index) => {
			assert.ok(ipRangeRow.delete.isVisible, 'renders delete button');
			assert.equal(ipRangeRow.startIPInputField.value, testData[index].start, 'renders start ip');
			assert.equal(ipRangeRow.endIPInputField.value, testData[index].end, 'renders end ip');
		});
	});

	test('it renders adding and deleting ip ranges', async function(assert) {
		const ipRangeFragments = testData.map((data) => this.store.createFragment('fragments/ip-range', { ...data }));
		this.ipRanges = A(ipRangeFragments);

		await renderComponent(ipRangeFragments);

		const ipRangeRows = IPRanges.ipRangeRows;
		let ipRangeRowsLength = ipRangeRows.length;

		//add new IP range
		ipRangeRowsLength = ipRangeRows.length;
		await IPRanges.addNewIPRangeButton.click();
		const currentFocussedField = document.activeElement;
		assert.equal(currentFocussedField, document.querySelector(`.ip-ranges-row-wrapper:nth-child(${ipRangeRowsLength + 1}) .ip-range-start input`), 'Newly added IP range input field is auto-focussed');
		assert.equal(ipRangeRows.length, ipRangeRowsLength + 1, 'one ipRange is added successfully');

		let lastIPRangeRow = ipRangeRows[ipRangeRowsLength].ipRangeRow;
		assert.equal(lastIPRangeRow.startIPInputField.value.length, 0, 'created empty start ip input field');
		assert.equal(lastIPRangeRow.endIPInputField.value.length, 0, 'created empty end ip input field');

		//delete action
		ipRangeRowsLength = ipRangeRows.length;
		lastIPRangeRow = ipRangeRows[ipRangeRowsLength - 1].ipRangeRow;
		await lastIPRangeRow.delete.click();
		assert.equal(ipRangeRows.length, ipRangeRowsLength - 1, 'ipRange row is deleted successfully');
	});

	test('should be able to edit ip value and render error message', async function(assert) {
		setProperties(this, {
			ipRanges: A([]),
			showErrorMessage: true
		});

		await renderComponent();

		const ipRangeRows = IPRanges.ipRangeRows;
		//edit ip value
		const startIPInput = ipRangeRows[0].ipRangeRow.startIPInputField;
		const firstRow = ipRangeRows[0];
		const ipValue = '123.123.123.123';
		await startIPInput.fillIn(ipValue);
		assert.equal(startIPInput.value, ipValue, 'inputs ip value successfully');

		//invalid input
		const invalidIPValue = '126.0.abc.123';
		await startIPInput.fillIn(invalidIPValue);
		assert.equal(firstRow.errorMessage.text, t('fs.validation.invalid_ip_address'), 'renders error message');
	});

	test('should not be able not ip ranges more than the limit', async function(assert) {
		const ipLimit = 5;
		setProperties(this, {
			ipRanges: A([]),
			ipLimit,
			disableAddTooltip: 'limit exceeded'
		});
		await renderComponent();

		// renders one ip range by default, so i starts from 2
		for(let i = 2; i <= ipLimit; i++ ) {
			await IPRanges.addNewIPRangeButton.click();
		}

		assert.ok(IPRanges.addNewIPRangeButton.disabled, "add new button is disabled after adding ip ranges to max limit");
	});



});
