import { module, test } from 'qunit';
import { visit, currentURL, waitFor } from '@ember/test-helpers';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';
import { setupFullCalendar } from '../lib/test-helpers/full-calendar';

const STUB_USER = {
	isAgent: true,
	privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets']
};

const STUB_ACCOUNT = {
	features: ["oncall_scheduling", "workload_management"]
};

module('Acceptance | calendar', function(hooks) {
  setupApplicationTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setLocaleAndTimeZoneForMoment(hooks);
	setupFullCalendar(hooks);

  test('visiting /calendar/work should load the route if temp features enabled', async function(assert) {
		stubCurrentUser(STUB_USER);
		stubCurrentAccount(STUB_ACCOUNT);
		let queryParams = '?agent_group_tab=agent&entity_type=task&group_id=6&user_id=1';
    await visit(`/calendar/work${queryParams}`);
		await waitFor('#fullcalendar_container');
		queryParams = queryParams.replace('group_id=6&', '');
    assert.equal(currentURL(), `/calendar/work${queryParams}`);
  });



	test('visiting calendar index route should redirect to /calendar/work route', async function(assert) {
		stubCurrentUser(STUB_USER);
		stubCurrentAccount(STUB_ACCOUNT);
    await visit('/calendar');
    assert.equal(currentURL(), '/calendar/work?agent_group_tab=agent&entity_type=task&user_id=1');

  });
});
