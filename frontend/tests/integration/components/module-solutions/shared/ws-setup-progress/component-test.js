import { set } from '@ember/object';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

module('Integration | Component | module-solutions/shared/ws-setup-progress', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function(){
		stubCurrentUser();
		this.currentUser = this.owner.lookup('service:current-user');
	})

	hooks.afterEach(function(){
		if (window.localStorage) {
      window.localStorage.clear();
    }
	})

 test('Continue progress banner is visible if user has permission', async function(assert) {
		set(this.currentUser, 'isWsOnboardingEnabled', true);

		await render(hbs`<ModuleSolutions::Shared::WsSetupProgress />`);

  assert.dom('.continue-progress-banner').isVisible('Continue progress banner is visible');
	});

	test('Continue progress banner is not visible if user doesnt have permission', async function(assert) {
		set(this.currentUser, 'isWsOnboardingEnabled', false);

		await render(hbs`<ModuleSolutions::Shared::WsSetupProgress />`);

  assert.dom('.continue-progress-banner').isNotVisible('Continue progress banner is not visible');

	});
});
