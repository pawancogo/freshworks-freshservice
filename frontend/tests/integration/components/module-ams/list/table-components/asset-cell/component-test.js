import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import ALERTS from "freshservice/mirage/fixtures/alerts";

module('Integration | Component | module-ams/list/table-components/asset-cell', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		this.set('store', this.owner.lookup('service:store'));
		this.set('workspaces', this.owner.lookup("service:workspaces"));
		this.set('servicesService', this.owner.lookup("service:services"));
		stubCurrentAccount({ isD42Enabled: false });
		this.store.pushPayload({alerts: ALERTS});
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:store');
		this.owner.destroy('service:workspaces');
		this.owner.destroy('service:services');
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleAms::List::TableComponents::AssetCell
				@row = {{this.alert}}
			/>
		`);
	}

  test('it renders', async function(assert) {
    // Set any properties
		this.set('alert', this.store.peekRecord('alert', 117));
    // Template block usage:
    await renderComponent();
    assert.equal(this.element.innerText.trim(), '-', 'No data to render');
  });

	test('non D42 continues to use assets count', async function(assert) {
		stubCurrentAccount({ isD42Enabled: false });
		this.set('alert', {
			assets: [{ id: 101, name: 'Core Service' }, { id: 202, name: 'Legacy Service' }],
			businessServiceIdArray: [101]
		});

		await renderComponent();

		assert.dom('.btn-link.ml6').exists('More assets indicator is shown from assets in non D42');
		assert.dom('.btn-link.ml6 span').hasText('+1', 'More assets indicator count is derived from assets');
	});

	test('D42 uses business service ids count', async function(assert) {
		stubCurrentAccount({ isD42Enabled: true });
		this.set('alert', {
			assets: [{ id: 101, name: 'Core Service' }, { id: 202, name: 'Legacy Service' }],
			businessServiceIdArray: [101]
		});

		await renderComponent();

		assert.dom('.btn-link.ml6').doesNotExist('More assets indicator is hidden when business service ids contains one item in D42');
	});
});
