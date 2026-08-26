import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { ALERT_STATES } from 'freshservice/constants/ams/common';

module('Integration | Component | module-ams/list/table-components/state-cell', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);

	async function renderComponent() {
		await render(hbs`
			<ModuleAms::List::TableComponents::StateCell
				@value = {{this.value}}
			/>
		`);
	}

  test('it renders', async function(assert) {
    // Set any properties
		const ACTUAL_STATE_TEXT = "open";

		this.set("value", ACTUAL_STATE_TEXT);

    // Template block usage:
    await renderComponent();
    assert.equal(this.element.innerText.trim(), this.intl.t(ALERT_STATES[this.value]));
  });
});

