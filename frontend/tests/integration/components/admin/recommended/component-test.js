import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox , getSinonContext } from 'freshservice/tests/lib/sinon-context';

const TEST_ACCOUNT_1 = {
	hasTempFeature() {
		return true;
	}
};

module('Integration | Component | admin/recommended', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

  test('Recomended page title and Info gets displayed properly', async function(assert) {

    await render(hbs`<Admin::Recommended />`);

		// Assert
		assert.dom('.recommended-page-info').exists('title exists')
		.hasTagName('p')
		.hasText(this.intl.t("recommended_for_you.info"));

		assert.dom('.recommended-page-title').exists('title exists')
		.hasTagName('h2')
		.hasText(this.intl.t("recommended_for_you.title"));

  });

	test('Recomended page gets redirected to dashboard', async function (assert) {
		const router = this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		this.sinon.stub(router, 'transitionTo');
		stubCurrentAccount(TEST_ACCOUNT_1);
		await render(hbs`<Admin::Recommended />`);

		// Assert
		assert.true(router.transitionTo.calledWithExactly('dashboard'));
	});
});
