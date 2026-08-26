import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import window, { setupWindowMock } from 'ember-window-mock';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubServiceWorker } from 'freshservice/tests/lib/stub-service-worker';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

module('Unit | Service | pjax-service-worker-interceptor', function(hooks) {
	setupTest(hooks);
	setupMirage(hooks);
	setupWindowMock(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser();
		stubCurrentAccount();
		localStorage.clear();
		this.requestHeaderService = this.owner.lookup('service:request-header');
		stubServiceWorker();

		const pjaxSwInterceptorService = this.owner.factoryFor('service:pjax-service-worker-interceptor');
		this.service = pjaxSwInterceptorService.create();

		this.options = {
			urlPath: '',
			headers: this.requestHeaderService.headers,
			callback: () => { }
		};
	});

	hooks.afterEach(function () {
		localStorage.clear();
	});

	// 1. Custom put
	// eslint-disable-next-line qunit/require-expect
	test('Check interceptor custom-put flow', async function(assert) {
		this.server.loadFixtures('agents_groups');
		window.localStorage.setItem('pjax-to-ember-without-sw-cache', 'true');
		const done = assert.async();

		this.options.urlPath = 'bootstrap/agents_groups';
		this.options.callback = ({ agents, groups }) => {
			assert.equal(agents.length, 9, `Callback data from sw contains agents=9 as expected`);
			assert.equal(groups.length, 25, `Callback data from sw contains groups=24 as expected`);
			done();
		};

		await this.service.addInterceptor.perform(this.options);
		assert.expect(2);
	});

	// 2. Custom fetch
	// eslint-disable-next-line qunit/require-expect
	test('Check interceptor custom-fetch flow', async function (assert) {
		this.server.loadFixtures('ticket-form-fields');
		window.localStorage.setItem('pjax-to-ember-with-sw-cache', 'true');
		const done = assert.async();

		this.options.urlPath = 'ticket_form_fields';
		this.options.callback = (ticketFormFields) => {
			assert.equal(ticketFormFields.length, 64, `Callback data from sw contains ticketFormFields length matching mirage/fixtures/ticket-form-fields.js`);
			done();
		};

		await this.service.addInterceptor.perform(this.options);
		assert.expect(1);
  });
});
