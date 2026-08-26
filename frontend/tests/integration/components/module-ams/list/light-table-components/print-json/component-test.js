import { module, test, skip } from "qunit";
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import { hbs } from "ember-cli-htmlbars";
import { setupMirage } from "ember-cli-mirage/test-support";

import { setupTranslations } from "freshservice/tests/lib/intl";

async function renderComponent() {
	await render(hbs`<ModuleAms::List::LightTableComponents::PrintJson
		@value = {{value}}
	/>`);
}

module(
	"Integration | Component | module-ams | list | light-table-components | print-json",
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);

		// 1. Empty input test
		test("it should render '-' in case of empty input", async function (assert) {
			// Arrange
			const ACTUAL = null;
			const EXPECTED = "-";

			this.set("value", ACTUAL);

			// Act
			await renderComponent();

			// Assert
			assert.equal(this.element.innerText, EXPECTED);
		});

		// 2. Basic render test
		skip("it should render given object as space separated string", async function (assert) {
			// Arrange
			const ACTUAL = {
				custom_attribute1: "attr1",
				custom_attribute2: "attr2",
				custom_attribute3: "attr3",
			};
			const EXPECTED =
				"custom_attribute1:attr1 custom_attribute2:attr2 custom_attribute3:attr3";

			this.set("value", ACTUAL);

			// Act
			await renderComponent();

			// Assert
			assert.equal(this.element.innerText, EXPECTED);
		});
	}
);
