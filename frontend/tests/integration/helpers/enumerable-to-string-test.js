import { module, test } from "qunit";
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import hbs from "htmlbars-inline-precompile";

module("Integration | Helper | enumerable-to-string", function (hooks) {
	setupRenderingTest(hooks);

	test("should pass with array of strings", async function (assert) {
		this.set("inputValue", ["foo", "bar"]);

		// simple join, if plain array
		await render(hbs`{{enumerable-to-string inputValue 'foo'}}`);

		assert.equal(this.element.textContent.trim(), "foo, bar");
	});

	test("should pass with array of multiple objects", async function (assert) {
		this.set("inputValue", [
			{ id: 1, name: "foo" },
			{ id: 2, name: "bar" },
		]);

		// collects value based on given attribute, if array of objects
		await render(hbs`{{enumerable-to-string inputValue 'name'}}`);

		assert.equal(this.element.textContent.trim(), "foo, bar");
	});

	test("should pass with array of single object", async function (assert) {
		this.set("inputValue", [{ id: 1, name: "foo" }]);

		// collects value based on given attribute, if array of object
		await render(hbs`{{enumerable-to-string inputValue 'name'}}`);

		assert.equal(this.element.textContent.trim(), "foo");
	});

	test("should return empty string for any unsupported input (object)", async function (assert) {
		this.set("inputValue", { id: 1, name: "foo" });

		await render(hbs`{{enumerable-to-string inputValue 'name'}}`);

		assert.equal(this.element.textContent.trim(), "");
	});

	test("should return empty string for any unsupported input (null)", async function (assert) {
		this.set("inputValue", null);

		await render(hbs`{{enumerable-to-string inputValue 'name'}}`);

		assert.equal(this.element.textContent.trim(), "");
	});
});
