import { module, test } from 'qunit';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import samList from 'freshservice/tests/pages/components/module-sam/sam-list';
import sams from 'freshservice/mirage/fixtures/sams';

import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

const ADRESS_BOOK_MANAGER = sams.find((app) => app.id === 1);

const SOFTWARENAME = 'AddressBookManager';
const SOFTWARENAMENEW = 'AddressBookManager new';

// module('Acceptance | Component | module-sam | list | table-search', function(hooks) {
module('Acceptance | Component | module-sam | list | table-search', function(hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function() {
		stubCurrentUser(PLAY_GOD_USER);
		// loading a single entry to improve performance
		this.server.create('sam', ADRESS_BOOK_MANAGER);
	});

	test('Search functionality in sam table should display the search results properly', async function(assert) {
		// Act - navigating to all filer due to the existing console error in absence of filter
		await samList.visitAll()
			.searchSoftare(SOFTWARENAME);

		// Assert
		assert.equal(samList.tableRows.objectAt(0).name, SOFTWARENAME);
	});

	test('Search functionality should return empty state when no application is found', async function(assert) {
		// Act - navigating to all filer due to the existing console error in absence of filter
		await samList.visitAll()
			.searchSoftare(SOFTWARENAMENEW);

		// Assert
		assert.ok(samList.isTableEmpty);
	});

});
