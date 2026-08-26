import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import Service from '@ember/service';

class MarketplaceAdapter extends Service {
	getGallery() {
		return {
			redirectUrl: '',
			iframeElement: {
				src: '',
				contentWindow: '',
				document: {
					addEventListener: () => {},
				},
			},
		};
	}
}

module('Unit | Controller | Admin | Cloud Management | index', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	let controller;

	hooks.beforeEach(function () {
		this.server.put(`api/_/gallery_v2_prerequisites/update_cache`, {}, 200);
		controller = this.owner.lookup('controller:admin/cloud-management/index');
		window.CONNECTOR_APPS_IDS = [448911];
	});

	test('it should handle _marketplaceEventHandler for install', function (assert) {
		const successFlash = spyFlashMessage('success');

		controller._marketplaceEventHandler({
			event_type: 'install',
		});

		assert.notOk(
			controller.galleryAppView,
			'Gallery view is set to false after install'
		);
		assert.ok(
			successFlash.calledOnceWithExactly(
				controller.intl.t('fs.cloud_management.integration.app_installed')
			),
			'Flash message for app installed is shown'
		);
	});

	test('it should handle _marketplaceEventHandler for update', function (assert) {
		const successFlash = spyFlashMessage('success');

		controller._marketplaceEventHandler({
			event_type: 'update',
		});

		assert.notOk(
			controller.galleryAppView,
			'Gallery view is set to false after update'
		);
		assert.ok(
			successFlash.calledOnceWithExactly(
				controller.intl.t('fs.cloud_management.integration.app_updated')
			),
			'Flash message for app updated is shown'
		);
	});

	test('it should set appInstallCbk on onAppSelect', function (assert) {
		this.owner.register('service:marketplace-adapter', MarketplaceAdapter);

		const installCbk = function () {};
		controller.onAppSelect({ name: 'Sample App', id: 9876 }, installCbk);

		assert.equal(controller.name, 'Sample App', 'App name is set correctly');
		assert.equal(controller.id, 9876, 'App ID is set correctly');
		assert.equal(controller.route, 'app', 'Route is set correctly');
		assert.equal(
			controller.appInstallCbk,
			installCbk,
			'Callback is set correctly'
		);
	});
});
