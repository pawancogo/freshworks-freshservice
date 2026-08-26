import { module, test  } from "qunit";
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import hbs from "htmlbars-inline-precompile";
import moment from 'moment';

module("Integration | Helper | get-date-time", function (hooks) {
	setupRenderingTest(hooks);

	test('it renders formatted date when "accountDateFormat" format is provided as a parameter', async function(assert) {
		this.set('date', '2024-04-01T12:00:00Z');

		await render(hbs`{{get-date-time this.date 'accountDateFormat'}}`);

		assert.dom().hasText('01 Apr, 2024', 'Renders the date in the specified format');
	});

	test('it renders formatted date when "fullDateTimeAt" format is provided as a parameter', async function(assert) {
		const date = new Date();
		this.set('date', date);
		const expected = moment(date).format('ddd, D MMM h:mm:ss A');

		await render(hbs`{{get-date-time this.date 'fullDateTimeAt'}}`);

		assert.dom().hasText(expected, 'Renders the date in the specified format');
	});

	test('it renders relative date from now when displayType is "dateFromNow"', async function(assert) {
		this.set('date', moment().subtract(2, 'days'));

		await render(hbs`{{get-date-time this.date 'dateFromNow'}}`);

		assert.dom().hasText('2 days ago', 'Renders the relative date from now');
	});

	test('it renders the date in the specified format when format is fetched from currentAccount service', async function(assert) {
		this.set('date', '2024-04-01T12:00:00Z');

		await render(hbs`{{get-date-time this.date 'accountDateFormat'}}`);

		assert.dom().hasText('01 Apr, 2024', 'Renders the date in the specified format fetched from currentAccount service');
	});


	test("it renders given date in current year without year value if format isn't part of FORMATS_WITH_YEAR", async function (assert) {
		const CURRENT_YEAR_DATE = new Date();
		this.set("testDate", CURRENT_YEAR_DATE);
		this.set("testFormat", 'dateTimeAtWithoutSecsAt');
		await render(hbs`{{get-date-time this.testDate this.testFormat}}`);
		assert.equal(this.element.textContent.trim(), moment(CURRENT_YEAR_DATE).format('ddd, D MMM h:mm A'));
	});

	test("it renders given date in non-current year with year value", async function (assert) {
		const NON_CURRENT_YEAR_DATE = new Date("01-01-2019 12:00:00");
		this.set("testDate", NON_CURRENT_YEAR_DATE);
		this.set("testFormat", 'fullDateWithoutTime');

		await render(hbs`{{get-date-time this.testDate this.testFormat}}`);

		assert.equal(
			this.element.textContent.trim(),
			"Tue, 01 Jan, 2019"
		);
	});

	test('it renders correct date on for date only format', async function (assert) {
		const DATE_ONLY_VAL = '2023-05-31', DATE_ONLY_FORMAT = 'fullDateWithoutTime';
		this.set('testDate', DATE_ONLY_VAL);
		this.set('testFormat', DATE_ONLY_FORMAT);

		await render(hbs`{{get-date-time this.testDate this.testFormat}}`);

		assert.equal(
			this.element.textContent.trim(),
			"Wed, 31 May, 2023"
		);
	})
});
