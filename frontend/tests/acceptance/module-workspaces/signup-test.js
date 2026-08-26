import { module, test } from 'qunit';
import { visit } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

module('Acceptance | admin | workspaces | signup', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);

	test('Visit workspace signup page', async function (assert) {
		await visit('/admin/workspaces/signup');
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes('/admin/workspaces/signup'));
	});
});
