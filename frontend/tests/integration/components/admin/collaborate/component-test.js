import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import collaborate from 'freshservice/tests/pages/components/admin/collaborate/collaborate';

const testAccount = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	temp_features: ['zoom_integration'],
	subscription: {
		subscription_plan: 'Enterprise',
	},
};

module('Integration | Component | Admin | Collaborate', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	async function renderComponent(){
		return render(hbs`<Admin::Collaborate @model={{this.model}} />`);
	}

	hooks.beforeEach(function () {
		stubCurrentAccount(testAccount);
		this.currentAccount = this.owner.lookup('service:current-account');
		this.currentAccount.accountData={};
	});

	test('Should render the collaborate page with no apps installed', async function (assert) {
		this.setProperties({
			model: { config : { ms_teams: { installation_status: false, enabled: true } }},
		});

		await renderComponent();

		assert.equal(collaborate.isDefaultCollabSectionVisible, true);
	});

	test('Should render the collaborate page with app installed', async function (assert) {
		this.setProperties({
			model: { config : { ms_teams: { installation_status: true, enabled: true } }},
		});

		await renderComponent();
		assert.equal(collaborate.isConfiguredCollabSectionVisible, true);
	});
});
