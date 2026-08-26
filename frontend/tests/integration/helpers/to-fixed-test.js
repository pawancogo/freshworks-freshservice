import { module, test } from "qunit";
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import hbs from "htmlbars-inline-precompile";

module("Integration | Helper | to-fixed", function (hooks) {
	setupRenderingTest(hooks);

	test("it should convert 0 as 0.00", async function (assert) {
		this.set("inputValue", 0);

		await render(hbs`{{to-fixed inputValue}}`);

		assert.equal(this.element.textContent.trim(), "0.00");
	});

	test("it should convert 99 as 99.00", async function (assert) {
		this.set("inputValue", 99);

		await render(hbs`{{to-fixed inputValue}}`);

		assert.equal(this.element.textContent.trim(), "99.00");
	});

	test("it should convert -99 as -99.00", async function (assert) {
		this.set("inputValue", -99);

		await render(hbs`{{to-fixed inputValue}}`);

		assert.equal(this.element.textContent.trim(), "-99.00");
	});

	test("it should truncate Math.PI as 3.14", async function (assert) {
		this.set("inputValue", Math.PI);

		await render(hbs`{{to-fixed inputValue}}`);

		assert.equal(this.element.textContent.trim(), "3.14");
	});
});
