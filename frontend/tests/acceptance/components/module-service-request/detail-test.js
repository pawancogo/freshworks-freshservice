import { module, test } from 'qunit';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import CatalogDetail from 'freshservice/tests/pages/components/module-service-request/detail';
import SRFields from 'freshservice/tests/pages/components/module-service-request/fields';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupCryptoJs } from 'freshservice/tests/lib/test-helpers/setup-cryptojs';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

module('Acceptance | module-service-request | detail', async function(hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupCryptoJs(hooks);

	hooks.beforeEach(function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('service-items');

		const TEST_ACCOUNT = {
			features: ["business_rules"],
			temp_features: []
		};
		stubCurrentAccount(TEST_ACCOUNT);

		const CURRENT_USER = {
			userName: "Support",
			userEmail: "sample@freshservice.com",
			language: "en"
		};

		stubCurrentUser(CURRENT_USER);
	});

	hooks.afterEach(async function() {
		this.owner.destroy('service:store');
	});

	//1
	test('BR - Form has no attachment but BR mandates it with system wide enforcement - SR should save with no error', async function(assert) {
		this.router= this.owner.lookup('service:router');

		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');

		await CatalogDetail.visitOfficeDesktop();

		await SRFields.incQty();
		await SRFields.placeReq();

		assert.ok(this.router.transitionTo.calledOnce);
	});

	//2
	test('Show error message, when the user doesnt have access to the service item', async function (assert) {
		this.server.get('/api/_/catalog/service-items/:id', {}, 403);
		let failureToastrSpy = spyFlashMessage('danger');
		await CatalogDetail.visitOfficeDesktop();

		assert.ok(failureToastrSpy.calledOnce, 'Expected failure toastr is shown');
	});

})
