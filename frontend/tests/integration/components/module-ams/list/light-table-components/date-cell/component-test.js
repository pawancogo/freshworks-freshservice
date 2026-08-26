import { module, test } from "qunit";
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import { hbs } from "ember-cli-htmlbars";
import { setupMirage } from "ember-cli-mirage/test-support";

import moment from 'moment';

import { setupTranslations } from "freshservice/tests/lib/intl";
import alertList from "freshservice/tests/pages/components/module-ams/alert-list";

async function renderComponent() {
	await render(hbs`<ModuleAms::List::LightTableComponents::DateCell
		@value = {{value}}
	/>`);
}

module(
	"Integration | Component | module-ams | list | light-table-components | date-cell",
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);

		// 1. Current year
		test("it displays date without year, for a current year date", async function (assert) {
			// Arrange
			const ACTUAL_DATE = new Date();
			const EXPECTED_DATE = moment(ACTUAL_DATE).format("ddd, D MMM h:mm:ss A");

			this.set("value", ACTUAL_DATE);

			// Act
			await renderComponent();

			// Assert
			assert.equal(alertList.dateCellText, EXPECTED_DATE);
		});

		// 2. Non-current year
		test("it displays date with year, for a non-current year date", async function (assert) {
			// Arrange
			const ACTUAL_DATE = new Date(2014, 1, 21); // Freshservice product launch date ;-)
			const EXPECTED_DATE = moment(ACTUAL_DATE).format("ddd, D MMM YYYY h:mm:ss A");

			this.set("value", ACTUAL_DATE);

			// Act
			await renderComponent();

			// Assert
			assert.equal(alertList.dateCellText, EXPECTED_DATE);
		});
	}
);
