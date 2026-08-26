import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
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

module('Unit | Controller | Connector Apps | index', function(hooks) {

	setupTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	test('it exists', function(assert) {
		let controller = this.owner.lookup('controller:admin/connector-apps/index');
		assert.ok(controller);
	});


	test('it should check _marketplaceEventHandler install', function(assert) {
		const controller = this.owner.lookup('controller:admin/connector-apps/index');
		const successFlash = spyFlashMessage('success');
		controller._marketplaceEventHandler({
			event_type: NATIVE_APP_INSTALL,
			extension_name: 'jira',
			extension_id: 1,
			extension_type: 1,
			version_id: 1
		});
		assert.ok(successFlash.calledOnceWithExactly(this.intl.t('fs.cloud_management.integration.app_installed')));
	});

	test('it should check _marketplaceEventHandler update', function(assert) {
		const controller = this.owner.lookup('controller:admin/connector-apps/index');
		const successFlash = spyFlashMessage('success');
		controller._marketplaceEventHandler({
			event_type: NATIVE_APP_VERSION_UPDATE,
			extension_name: 'jira-freshservice',
			extension_id: 1,
			extension_type: 1,
			version_id: 1
		});
		assert.ok(successFlash.calledOnceWithExactly(this.intl.t('fs.cloud_management.integration.app_updated')));
	});

	test('it should check onAppSelect callback', function(assert) {
		this.owner.register('service:marketplace-adapter', MarketplaceAdapter);
		const controller = this.owner.lookup('controller:admin/connector-apps/index');
		const installCbk = function(){}
		controller.onAppSelect({ name: 'Workday', id: 12345 }, installCbk);
		assert.equal(controller.appInstallCbk, installCbk);
	});

});
