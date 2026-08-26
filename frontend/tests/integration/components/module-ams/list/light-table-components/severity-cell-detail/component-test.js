import { module, test } from "qunit";
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import { hbs } from "ember-cli-htmlbars";
import { setupMirage } from "ember-cli-mirage/test-support";

import { setupTranslations } from "freshservice/tests/lib/intl";
import alertDetails from "freshservice/tests/pages/components/module-ams/alert-details";
import { SEVERITY_COLOR_MAP } from "freshservice/constants/ams/details";

async function renderComponent() {
	await render(hbs`<ModuleAms::List::LightTableComponents::SeverityCellDetail
		@value = {{value}}
	/>`);
}

module(
	"Integration | Component | module-ams | list | light-table-components | severity-cell-detail",
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);

		test("it renders the expected badge for the given severity", async function (assert) {
			// Arrange
			const ACTUAL_ALERT_SEVERITY = "ok";
			const EXPECTED_CLASSNAMES = `ember-badge ember-badge-${SEVERITY_COLOR_MAP["ok"]} severity-ok`;
			const EXPECTED_SEVERITY_TEXT = "ok";

			this.set("value", ACTUAL_ALERT_SEVERITY);

			// Act
			await renderComponent();

			// Assert
			assert.equal(alertDetails.severityBadgeClassNames, EXPECTED_CLASSNAMES);
			assert.equal(alertDetails.severityBadgeText, EXPECTED_SEVERITY_TEXT);
		});
	}
);
