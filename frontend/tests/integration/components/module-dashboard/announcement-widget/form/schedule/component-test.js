import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import SchedulePage from 'freshservice/tests/pages/components/module-announcement/multi-step-form/schedule';

const MODEL_STUB = {
	isNew: true,
	reopen(){/* Do Nothing */}
};

module('Integration | Component | module-dashboard/announcement-widget/form/schedule', function(hooks) {
  setupRenderingTest(hooks);

	hooks.beforeEach(function () {
    this.set('moment', this.owner.lookup('service:moment'));
    this.set('model', MODEL_STUB);
    this.set('updateCurrentDateTime', ()=>{/* Do Nothing */});
  })

  test('it renders', async function(assert) {

    await render(hbs`
		<ModuleDashboard::AnnouncementWidget::Form::Schedule
			@isVisible = {{true}}
			@model = {{this.model}}
			@updateCurrentDateTime = {{this.updateCurrentDateTime}}
		/>
		<div id="announcement-actions"></div>`);

		assert.ok(SchedulePage.startDate.isVisible, 'it renders Start Date');
		assert.ok(SchedulePage.endDate.isVisible, 'it renders End Date');
  });

	test('it sets start date to current date', async function(assert) {

    await render(hbs`
		<ModuleDashboard::AnnouncementWidget::Form::Schedule
			@isVisible = {{true}}
			@model = {{this.model}}
			@updateCurrentDateTime = {{this.updateCurrentDateTime}}
		/>
		<div id="announcement-actions"></div>`);

		let currentDate  = this.moment.moment(new Date()).format('DD MMM, YYYY');
		let fromDateField = await SchedulePage.startDate.getDateData();

		assert.equal(fromDateField.selected[0], currentDate, 'It sets start date to current date');
  });

	test("it sets To Date's time to next available interval when chosen current date", async function(assert) {

    await render(hbs`
		<ModuleDashboard::AnnouncementWidget::Form::Schedule
			@isVisible = {{true}}
			@model = {{this.model}}
			@updateCurrentDateTime = {{this.updateCurrentDateTime}}
		/>
		<div id="announcement-actions"></div>`);

		let currentDate  = this.moment.moment(new Date()).format('YYYY-MM-DD');
		await SchedulePage.endDate.setDate(currentDate);
		let toDateField = await SchedulePage.endDate.getDateData();


		await SchedulePage.endDate.timeDropdownTrigger.click();

		let firstTimePickerOption = await SchedulePage.endDate.firstTimeOption.text;

		assert.equal(toDateField.selected[1], firstTimePickerOption, "To Date's time set to next available interval");
  });

	skip("it should not set old date", async function(assert) {

    await render(hbs`
		<ModuleDashboard::AnnouncementWidget::Form::Schedule
			@isVisible = {{true}}
			@model = {{this.model}}
			@updateCurrentDateTime = {{this.updateCurrentDateTime}}
		/>
		<div id="announcement-actions"></div>`);

		let oldDate  = this.moment.moment(new Date()).subtract(1, 'days').format('YYYY-MM-DD');

		await SchedulePage.startDate.dateDropdownTrigger.click();

		let isOldDateDisabled = await SchedulePage.startDate.isDateDisabled(oldDate);

		assert.ok(isOldDateDisabled, 'Old date is disabled');

  });

	test("it should show next 5 years", async function(assert) {

    await render(hbs`
		<ModuleDashboard::AnnouncementWidget::Form::Schedule
			@isVisible = {{true}}
			@model = {{this.model}}
			@updateCurrentDateTime = {{this.updateCurrentDateTime}}
		/>
		<div id="announcement-actions"></div>`);

		let currentYear  = this.moment.moment().format('YYYY');

		let maxYear = Number(currentYear)+5; //Max year is 5 years from current year

		await SchedulePage.startDate.dateDropdownTrigger.click();

		await SchedulePage.startDate.yearDropdownTrigger.click()

		let options = await SchedulePage.startDate.yearOptions;

		let optionsLength = options.length;

		assert.equal(optionsLength, 6, 'Next 5 years available');
		assert.equal(options.objectAt(optionsLength-1).text, maxYear.toString(), 'Max year is 5 years from current year');
  });

});
