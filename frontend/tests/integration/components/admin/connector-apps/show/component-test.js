import { module, test } from 'qunit';
import { render, triggerEvent } from "@ember/test-helpers";
import { setupRenderingTest } from "ember-qunit";
import { setupMirage } from "ember-cli-mirage/test-support";
import { hbs } from "ember-cli-htmlbars";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import Service from '@ember/service';
import connectorApp from 'freshservice/tests/pages/components/admin/connector-apps/connector-apps';

import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

let appIframeElement;

class MockMarketplaceAdapterService extends Service {
	static self;

	constructor() {
		super(...arguments);
	}

	initializeMarketplaceManager() {
		return {
			getApps: this.getApps
		}
	}

	getApps() {
		appIframeElement = document.createElement('iframe');
		return Promise.resolve([{id: 1, displayName: 'Workday', element: appIframeElement, trigger: function(){}}]);
	}

}

module("Integration | Component | admin | connector-apps | show", function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser(PLAY_GOD_USER);
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1
		});
		this.router = this.owner.lookup("router:main");
		this.router.currentRoute = {
			params: {
				id: 1
			},
			queryParams: {}
		}
		this.router.setupRouter();
		this.owner.unregister('service:marketplaceAdapter');
		MockMarketplaceAdapterService.self = this;
		this.owner.register('service:marketplaceAdapter', MockMarketplaceAdapterService);
	});

	test("show installed full page app", async function (assert) {
		await render(hbs`<Admin::ConnectorApps::Show/>`);
		await triggerEvent(appIframeElement, 'load');
		assert.ok(connectorApp.isFullPageAppVisible, 'Fullpage app shown');
	});
})
