import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';


module('Integration | Component | Admin | Day Pass', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser();
		stubCurrentAccount({
			isSuspended() {
				return false;
			},
			isActive() {
				return true;
			},
			subscription: {
				has_credit_card: true, 
				not_editable_plan: false
			},
		});
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
	});

	test('Should render day pass tabs', async function (assert) {
		await render(hbs`<Admin::DayPass::Tabs />`);
		assert
			.dom('[data-test-id="day-pass-tab"]')
			.isVisible('day pass tab is visible');
		assert
			.dom('[data-test-id="day-pass-tab"]')
			.hasClass('active', 'day pass tab is visible');
		assert
			.dom('[data-test-id="activities-tab"]')
			.isVisible('day pass tab is visible');
	});
});
