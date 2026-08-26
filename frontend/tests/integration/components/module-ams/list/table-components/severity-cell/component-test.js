import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Component | module-ams/list/table-components/severity-cell', function(hooks) {
  setupRenderingTest(hooks);

	async function renderComponent() {
		await render(hbs`
			<ModuleAms::List::TableComponents::SeverityCell
				@value = {{this.value}}
			/>
		`);
	}

  test('it renders', async function(assert) {
    // Set any properties
		const ACTUAL_ALERT_SEVERITY = "ok";
		const EXPECTED_SEVERITY_TEXT = "OK";

		this.set("value", ACTUAL_ALERT_SEVERITY);

    // Template block usage:
    await renderComponent();
    assert.equal(this.element.innerText.trim(), EXPECTED_SEVERITY_TEXT);
  });
});
