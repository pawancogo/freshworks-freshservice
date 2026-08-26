import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import ALERTS from "freshservice/mirage/fixtures/alerts";

module('Integration | Component | module-ams/list/table-components/integration-cell', function(hooks) {
  setupRenderingTest(hooks);

	hooks.beforeEach(function () {
		this.set('store', this.owner.lookup('service:store'));
		this.store.pushPayload({alerts: ALERTS});
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:store');
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleAms::List::TableComponents::IntegrationCell
				@row = {{this.alert}}
				@value = {{this.alert.integrationId}}
			/>
		`);
	}

  test('it renders', async function(assert) {
    // Set any properties
		this.set('alert', this.store.peekRecord('alert', 117));

    // Template block usage:
    await renderComponent();

    assert.equal(this.element.textContent.trim(), 'CI 1');
  });
});
