import { module, test } from 'qunit';
import { visit } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

module('Acceptance | error-pages | ca-access-denied', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);

	test('Visit connector apps access denied page', async function (assert) {
		await visit('/error-pages/ca-access-denied');
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes('error-pages/ca-access-denied'));
	});
});
