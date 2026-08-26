import { module, test } from "qunit";
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import hbs from "htmlbars-inline-precompile";

module("Integration | Helper | file-size-test", function (hooks) {
	setupRenderingTest(hooks);

	test('it should convert negative bytes into "0 B"', async function (assert) {
		this.set("inputValue", -1); // bytes

		await render(hbs`{{file-size inputValue}}`);

		assert.equal(this.element.textContent.trim(), "0 B");
	});

	test('it should convert 0 bytes into "0 B"', async function (assert) {
		this.set("inputValue", 0); // bytes

		await render(hbs`{{file-size inputValue}}`);

		assert.equal(this.element.textContent.trim(), "0 B");
	});

	test('it should convert 99 bytes into "99 B"', async function (assert) {
		this.set("inputValue", 99); // bytes

		await render(hbs`{{file-size inputValue}}`);

		assert.equal(this.element.textContent.trim(), "99 B");
	});

	test('it should convert 101 bytes into "0.1 KB"', async function (assert) {
		this.set("inputValue", 101); // bytes

		await render(hbs`{{file-size inputValue}}`);

		assert.equal(this.element.textContent.trim(), "0.1 KB");
	});

	test('it should convert 1024 bytes into "1 KB"', async function (assert) {
		this.set("inputValue", 1024); // bytes

		await render(hbs`{{file-size inputValue}}`);

		assert.equal(this.element.textContent.trim(), "1 KB");
	});

	test('it should convert 1048576 bytes into "1 MB" ', async function (assert) {
		this.set("inputValue", 1048576); // bytes

		await render(hbs`{{file-size inputValue}}`);

		assert.equal(this.element.textContent.trim(), "1 MB");
	});
});
