import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import caAccessDenied from 'freshservice/tests/pages/components/module-error-pages/ca-access-denied/ca-access-denied';

const CONNECTOR_APPS_ROUTE = '/a/admin/connector-apps';

module('Integration | Component | module-error-pages/ca-access-denied', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		await render(hbs`<ModuleErrorPages::CaAccessDenied/>`);
	});

	test('should load the Connector Apps acccess denied page', async function(assert) {
		assert.ok(caAccessDenied.accessDeniedPageContainer);
		assert.equal(caAccessDenied.connectorAppsRouteLink, CONNECTOR_APPS_ROUTE);
	});
})

