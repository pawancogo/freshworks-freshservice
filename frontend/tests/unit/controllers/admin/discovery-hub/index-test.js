import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import {
	NATIVE_APP_INSTALL,
	NATIVE_APP_VERSION_UPDATE
} from 'freshservice/constants/admin/marketplace';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import Service from '@ember/service';

class MarketplaceAdapter extends Service {
	getGallery() {
	  return {
		redirectUrl: '',
		iframeElement: {
			src:'',
			contentWindow:'',
			document: {
				addEventListener: () => {}
			}
		}
	  }
	}
}

module('Unit | Controller | Admin | Discovery Hub | index', function(hooks) {
	setupTest(hooks);
    setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

    let controller;

	hooks.beforeEach(async function () {
		this.server.put(`api/_/gallery_v2_prerequisites/update_cache`, {}, 200);
		controller = this.owner.lookup('controller:admin/discovery-hub/index');
		window.CONNECTOR_APPS_IDS = [448911];
	});

	test('it exists', function(assert) {
		assert.ok(controller);
	});

	test('it should check _marketplaceEventHandler install', function(assert) {
		const successFlash = spyFlashMessage('success');
		controller._marketplaceEventHandler({
			event_type: NATIVE_APP_INSTALL,
			extension_name: 'Jamf',
			extension_id: 1,
			extension_type: 1,
			version_id: 1
		});
		assert.ok(successFlash.calledOnceWithExactly(this.intl.t('fs.cloud_management.integration.app_installed')));
	});

	test('it should check _marketplaceEventHandler update', function(assert) {
		const successFlash = spyFlashMessage('success');
		controller._marketplaceEventHandler({
			event_type: NATIVE_APP_VERSION_UPDATE,
			extension_name: 'Jamf',
			extension_id: 1,
			extension_type: 1,
			version_id: 1
		});
		assert.ok(successFlash.calledOnceWithExactly(this.intl.t('fs.cloud_management.integration.app_updated')));
	});

	test('it should check onAppSelect callback', function(assert) {
		this.owner.register('service:marketplace-adapter', MarketplaceAdapter);
		const installCbk = function(){}
		controller.onAppSelect({ name: 'Jamf', id: 12345 }, installCbk);
		assert.equal(controller.appInstallCbk, installCbk);
	});

});
