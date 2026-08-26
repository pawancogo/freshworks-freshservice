import { module, test } from "qunit";
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import hbs from "htmlbars-inline-precompile";

module("Integration | Helper | file-icon", function (hooks) {
	setupRenderingTest(hooks);

	test("should return default icon", async function (assert) {
		this.set("inputValue", { contentType: "audio/mpeg" });

		await render(hbs`{{file-icon inputValue}}`);

		assert.equal(this.element.textContent.trim(), "default-icon");
	});

	test("should return image icon for image/png", async function (assert) {
		this.set("inputValue", { contentType: "image/png" });

		await render(hbs`{{file-icon inputValue}}`);

		assert.equal(this.element.textContent.trim(), "image-icon");
	});

	test("should return default icon for null input", async function (assert) {
		this.set("inputValue", null);

		await render(hbs`{{file-icon inputValue}}`);

		assert.equal(this.element.textContent.trim(), "default-icon");
	});
});
