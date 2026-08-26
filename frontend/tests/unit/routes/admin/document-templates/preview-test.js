import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { getSinonContext, setupSinonSandbox } from "freshservice/tests/lib/sinon-context";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupTranslations } from "freshservice/tests/lib/intl";
import workspace from "freshservice/utils/workspace"

module('Unit | Route | admin/document-templates/preview', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount();
		setProperties(this, {
			route: this.owner.lookup('route:admin/document-templates/preview'),
			sinon: getSinonContext(),
			currentAccount: this.owner.lookup('service:current-account'),
			store: this.owner.lookup('service:store')
		});
		this.workspace = this.server.create('workspace', { id: 8 });
		this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8/');
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:currentAccount');
	});

	test('Check for Route Existence', function (assert) {
		assert.expect(1);
		assert.ok(this.route, "The route should exist.");
	});

	test('model hook: Should return the document template record', async function (assert) {
		assert.expect(1);
		await this.server.create('document-template', {
			id: 1,
			name: 'Verification letter',
			description: 'This is a verification letter',
			state: 'active',
			workspaceId: 8,
			config: null
		});
		const params = { document_template_id: 1 };
		const documentTemplate = await this.route.model(params);
		assert.equal(documentTemplate.name, 'Verification letter', "Document template name should match");
	});

	test('willTransition action: Should return false', function (assert) {
		assert.expect(1);
		const result = this.route.send('willTransition');
		assert.false(result, "willTransition action should return false");
	});

	test('didTransition action: Should return false', function (assert) {
		assert.expect(1);
		const result = this.route.send('didTransition');
		assert.false(result, "didTransition action should return false");
	});

	test('error action: Should return false', function (assert) {
		assert.expect(1);
		const result = this.route.send('error');
		assert.false(result, "error action should return false");
	});

});
