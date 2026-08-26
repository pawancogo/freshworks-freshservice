import { module, test } from "qunit";
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import hbs from "htmlbars-inline-precompile";

module("Integration | Helper | add-default-dash", function (hooks) {
	setupRenderingTest(hooks);

	test("it should render the value", async function (assert) {
		this.set("inputValue", "1234");

		await render(hbs`{{add-default-dash inputValue}}`);

		assert.equal(this.element.textContent.trim(), "1234");
	});

	test("it should render dashed(-) value", async function (assert) {
		await render(hbs`{{add-default-dash}}`);

		assert.equal(this.element.textContent.trim(), "-");
	});


	test("it should render custom dashed(--) value", async function (assert) {
		await render(hbs`{{add-default-dash null  "--" }}`);

		assert.equal(this.element.textContent.trim(), "--");
	});
});
