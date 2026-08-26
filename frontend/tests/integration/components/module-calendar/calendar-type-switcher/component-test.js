import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { click, find, render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

module('Integration | Component | module-calendar/calendar-type-switcher', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

  test('should render the component', async function(assert) {
    await render(hbs`<ModuleCalendar::CalendarTypeSwitcher @calendarType= {{'work'}}/>`);
		let triggerEle = find('[data-test-id="calendar-type-switcher-dropdown-trigger"]');
		assert.ok(triggerEle, 'should exist trigger element');
		assert.equal(triggerEle.textContent.trim(), this.intl.t('fs.calendar.types.work'))
  });

	test('should have on-call calendar options on features enabled', async function(assert) {
		stubCurrentAccount({
			features: ['oncall_scheduling']
		});

		stubCurrentUser({
			privileges: ['view_changes'],
			isAgent: true
		});

    await render(hbs`<ModuleCalendar::CalendarTypeSwitcher @calendarType= {{'work'}}/>`);
		// show dropdown
		await click('[data-test-id="calendar-type-switcher-dropdown-trigger"]');
		assert.dom('[data-test-id="go-to-oncall-calendar"]').exists('should have oncall calendar in the dropdown exist');
  });

	test('should not have on-call calendar options on features disabled', async function(assert) {

		stubCurrentUser({
			privileges: ['view_changes']
		});

    await render(hbs`<ModuleCalendar::CalendarTypeSwitcher @calendarType= {{'work'}}/>`);
		// show dropdown
		await click('[data-test-id="calendar-type-switcher-dropdown-trigger"]');
		assert.dom('[data-test-id="go-to-oncall-calendar"]').doesNotExist('should not exist oncall calendar in the dropdown exist');
  });

	test('should have work-calendar as ember route', async function(assert) {
		stubCurrentAccount({
			features: ['oncall_scheduling']
		});

		stubCurrentUser({
			privileges: ['view_changes']
		});

    await render(hbs`<ModuleCalendar::CalendarTypeSwitcher @calendarType= {{'work'}}/>`);
		// show dropdown
		await click('[data-test-id="calendar-type-switcher-dropdown-trigger"]');
		let workCalendarEle =  find('[data-test-id="go-to-work-calendar"]');
		assert.ok(workCalendarEle);
		assert.equal(workCalendarEle.dataset.pjax, '#ember-body-content', 'should have render data-pjax as #ember-body-content')
  });

	test('should render oncall-calendar as lagacy route', async function(assert) {
		stubCurrentAccount({
			features: ['oncall_scheduling']
		});

		stubCurrentUser({
			privileges: ['view_changes'],
			isAgent: true
		});

    await render(hbs`<ModuleCalendar::CalendarTypeSwitcher @calendarType= {{'work'}}/>`);
		// show dropdown
		await click('[data-test-id="calendar-type-switcher-dropdown-trigger"]');
		let oncallCalendarEle =  find('[data-test-id="go-to-oncall-calendar"]');
		assert.ok(oncallCalendarEle);
		assert.equal(oncallCalendarEle.dataset.pjax, '#body-container', 'should have render data-pjax as #ember-body-content')
  });

});
