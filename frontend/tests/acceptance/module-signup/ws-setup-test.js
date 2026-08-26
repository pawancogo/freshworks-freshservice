import { module, test } from 'qunit';
import { visit } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

module('Acceptance | signup | ws-setup', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);

	test('Visit workspace signup setup page', async function (assert) {
		stubCurrentAccount({cloudType: {}});
		await visit('/signup/ws-setup');
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes('/signup/ws-setup'));
	});
});
