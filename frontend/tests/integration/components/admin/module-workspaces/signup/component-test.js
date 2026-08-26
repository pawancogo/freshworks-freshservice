import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import workspaceSignup from 'freshservice/tests/pages/components/admin/module-workspaces/signup';

import commonUtils from 'freshservice/utils/common';

module('Integration | Component | module-workspaces/signup', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function() {
		stubCurrentAccount();
		this.sinon = getSinonContext();
		this.sinon.stub(commonUtils, "openUrl");
	});

	hooks.afterEach(function() {
		this.sinon.restore();
	});

	test('should show workspace signup account mode list', async function(assert) {
		await render(hbs`<Admin::ModuleWorkspaces::Signup/>`);
		assert.equal(workspaceSignup.workspaceAccountModeCount, 3, '3 account mode');
		await workspaceSignup.workspaceOrgServiceBtn();
		assert.ok(commonUtils.openUrl.calledWith('a/dashboard'), 'Redirect to dashboard after service within org account mode selection');
	});

	test('should select "service to client" account mode', async function(assert) {
		await render(hbs`<Admin::ModuleWorkspaces::Signup/>`);
		await workspaceSignup.workspaceClientServiceBtn();
		assert.ok(commonUtils.openUrl.calledWith('a/dashboard'), 'Redirect to dashboard after service to client account mode selection');
	});
})
