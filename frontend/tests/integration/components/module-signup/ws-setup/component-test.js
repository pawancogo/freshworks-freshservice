import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, click } from '@ember/test-helpers';
import Service from '@ember/service';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import workspaceSetup from 'freshservice/tests/pages/components/admin/module-workspaces/setup';

import commonUtils from 'freshservice/utils/common';

module('Integration | Component | module-signup/ws-setup', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function() {
		stubCurrentAccount({cloudType: {}});
		this.sinon = getSinonContext();
		this.sinon.stub(commonUtils, "openUrl");
		this.flashMessages = this.owner.lookup('service:flashMessages');
		this.owner.lookup("router:main").setupRouter();
		await render(hbs`<ModuleSignup::WsSetup/>`);
	});

	hooks.afterEach(function() {
		this.sinon.restore();
	});

	test('should show prefined workspace list to setup', async function(assert) {
		assert.equal(workspaceSetup.predefinedWSCount, 6, '6 workspace');
	});

	test('should select IT workspace on skip', async function(assert) {
		assert.expect(3)
		
		class MockService1 extends Service {
			signupWorkspace = async function(data) {
				assert.equal(data.cloud_type.template_type, 'it');
				assert.equal(data.cloud_type.name, 'ITSM');
				return new Response(200, {}, {});
			}
		}

		this.owner.unregister('service:workspaces');
		this.owner.register('service:workspaces', MockService1);
		await click('[data-test-id="skip-for-now"]');
		assert.ok(commonUtils.openUrl.calledWith('a/dashboard'), 'Redirect to dashboard page');
	});

	test('should select other workspace on skip', async function(assert) {
		stubCurrentAccount({cloudType: {name: 'ESM'}});
		assert.expect(3)
		await render(hbs`<ModuleSignup::WsSetup/>`);
		class MockService2 extends Service {
			signupWorkspace = async function(data) {
				assert.equal(data.cloud_type.template_type, 'all_purpose');
				assert.equal(data.cloud_type.name, 'ESM');
				return new Response(200, {}, {});
			}
		}

		this.owner.unregister('service:workspaces');
		this.owner.register('service:workspaces', MockService2);
		await click('[data-test-id="skip-for-now"]');
		assert.ok(commonUtils.openUrl.calledWith('a/dashboard'), 'Redirect to dashboard page');
	});

	test('Should select predefined IT workspace', async function(assert) {
		await render(hbs`<ModuleSignup::WsSetup/>`);
		await workspaceSetup.itWsBtn();
		assert.ok(commonUtils.openUrl.calledWith('a/dashboard'), 'Redirect to dashboard page');
	});

	test('Should throw error on signup failure', async function(assert) {
		this.server.post('/api/_/workspaces/signup', {}, 500);
		this.flashMessages.danger = this.sinon.spy();
		await render(hbs`<ModuleSignup::WsSetup/>`);
		await workspaceSetup.itWsBtn();
		assert.ok(this.flashMessages.danger.calledOnce);
	});
})

