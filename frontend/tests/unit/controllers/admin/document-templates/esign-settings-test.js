import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import {
	NATIVE_APP_INSTALL,
	NATIVE_APP_VERSION_UPDATE
} from "freshservice/constants/admin/marketplace";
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

module('Unit | Controller | Document Templates | Esign Settings', function(hooks) {

	setupTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		this.server.put(`api/_/gallery_v2_prerequisites/update_cache`, {}, 200);
	});

	test('it exists', function(assert) {
		const controller = this.owner.lookup('controller:admin/document-templates/esign-settings');
		assert.ok(controller);
	});


	test('it should check _marketplaceEventHandler install', function(assert) {
		const controller = this.owner.lookup('controller:admin/document-templates/esign-settings');
		const successFlash = spyFlashMessage('success');
		controller._marketplaceEventHandler({
			event_type: NATIVE_APP_INSTALL,
			extension_name: 'adobe-sign',
			extension_id: 1,
			extension_type: 1,
			version_id: 1
		});
		assert.ok(successFlash.calledOnce);
	});

	test('it should check _marketplaceEventHandler update', function(assert) {
		const controller = this.owner.lookup('controller:admin/document-templates/esign-settings');
		const successFlash = spyFlashMessage('success');
		controller._marketplaceEventHandler({
			event_type: NATIVE_APP_VERSION_UPDATE,
			extension_name: 'docu-sign',
			extension_id: 1,
			extension_type: 1,
			version_id: 1
		});
		assert.ok(successFlash.calledOnce);
	});

	test('it should check onAppSelect callback', function(assert) {
		this.owner.register('service:marketplace-adapter', MarketplaceAdapter);
		const controller = this.owner.lookup('controller:admin/document-templates/esign-settings');
		const installCbk = function(){}
		controller.onAppSelect({ name: 'DocuSign', id: 12345 }, installCbk);
		assert.equal(controller.appEventCbk, installCbk);
	});

});
