import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';

const TEST_USER = {
	privileges: ['manage_business_calendars_and_sla_policies', 'admin_tasks']
}

module('Integration | Component | Admin | PoliciesRules', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function() {
		this.store = this.owner.lookup('service:store');
		this.store.pushPayload({ workspace: workspaceListData.workspaces });
		stubCurrentUser(TEST_USER);
	});

	test('Should show the policies which user has access in the list', async function(assert) {
		stubCurrentAccount({ currentWorkspaceId: 8, features: ['business_hours'] });
		await render(hbs`<Admin::PoliciesRules />`);
		assert.dom('.policy-card').exists({ count: 2 });
	});

	test('Should show the policies which user has access in the list in single ws mode', async function(assert) {
		stubCurrentAccount({ isSingleWsMode: true, features: ['business_hours'], currentWorkspaceId: 8 })
		await render(hbs`<Admin::PoliciesRules />`);
		assert.dom('.policy-card').exists({ count: 2 });
});
})
