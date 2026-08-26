import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { settled } from '@ember/test-helpers';
import Service from '@ember/service';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { RTS_SUPPORTED_MODULES } from 'freshservice/constants/tcpr/details/auto-refresh';

module('Unit | Service | eager-rts-details-nav', function(hooks) {
  setupTest(hooks);
	setupSinonSandbox(hooks);

  hooks.beforeEach(function () {
    this.service = this.owner.lookup('service:eager-rts-details-nav');
		this.sinon = getSinonContext();

		this.setup = (module) => {
			this.moduleDetailsRTSSevicePath = RTS_SUPPORTED_MODULES.includes(module) ? 'service:sockets.tcpr-details-rts-setup' : `service:sockets.${module}-details-rts`;
			this.owner.register(this.moduleDetailsRTSSevicePath, Service.extend({
				initializeRTSConnection: this.sinon.spy(),
				closeRTSConnection: this.sinon.spy(),
				isInited: true
			}));
			this.moduleDetailsRTSService = this.owner.lookup(this.moduleDetailsRTSSevicePath);
		};
  });

	hooks.afterEach(function () {
		this.owner.destroy(this.moduleDetailsRTSSevicePath);
		this.owner.destroy('service:eager-rts-details-nav');
	});

  test('Eager RTS service exists', function (assert) {
    assert.ok(this.service);
  });

	test('Should be able to initialize RTS connection of module show page', async function (assert) {
		const moduleNames = ['ticket', 'change'];

		for (const moduleName of moduleNames) {
			this.setup(moduleName);
			await this.service.initialize(moduleName);
			await settled();
			assert.ok(this.moduleDetailsRTSService.initializeRTSConnection.calledOnce, `${moduleName} RTS connection is properly initialized`);
		}
  });

	test('Should be able to close RTS connection of module show page if route is not show page route', async function (assert) {
		const moduleNames = ['ticket', 'change'];

		for (const moduleName of moduleNames) {
			this.setup(moduleName);
			await this.service.routeBasedDestroy(moduleName);
			await settled();
			assert.ok(this.moduleDetailsRTSService.closeRTSConnection.calledOnce, `${moduleName} RTS connection is properly closed`);
		}
  });

	test('Should not be able to close RTS connection of module show page if route is show page route', async function (assert) {
		const moduleName = 'ticket';
		this.setup(moduleName);

		let router = this.owner.lookup('router:main');
		router.currentRouteName = 'tickets.show';
		router.setupRouter();

		await this.service.routeBasedDestroy(moduleName);
		await settled();

		assert.notOk(this.moduleDetailsRTSService.closeRTSConnection.calledOnce, 'RTS connection is not closed as the route to which we are navigating is show page');
		this.owner.destroy('router:main');
  });
});
