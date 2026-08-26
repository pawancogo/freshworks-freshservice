import { module, test } from "qunit";
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import hbs from "htmlbars-inline-precompile";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";

const TEST_USER_DATA = {
	privileges: ["manage_tickets", "manage_alerts", "publish_solution"],
};

module("Integration | Helper | hasabilities", function (hooks) {
	setupRenderingTest(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER_DATA);
	});

	hooks.after(function () {
		this.owner.destroy("service:current-user");
	});

	test("passes presence check with singular param", async function (assert) {
		await render(hbs`{{ hasabilities 'manage_tickets' }}`);
		assert.equal(this.element.textContent.trim(), "true");
	});

	test("passes presence check with checkOwnsObject=true and modelId", async function (assert) {
		this.set("modelId", 123);
		await render(hbs`{{ hasabilities 'manage_tickets' this.modelId true}}`);
		assert.equal(this.element.textContent.trim(), "true");
	});

	test("passes presence check with checkOwnsObject=false and modelId", async function (assert) {
		this.set("modelId", 123);
		await render(hbs`{{ hasabilities 'manage_tickets' this.modelId false}}`);
		assert.equal(this.element.textContent.trim(), "true");
	});

	test("passes presence check with multiple params", async function (assert) {
		await render(hbs`{{hasabilities 'manage_tickets' 'manage_alerts'}}`);
		assert.equal(this.element.textContent.trim(), "true");
	});

	test("passes absence check", async function (assert) {
		await render(hbs`{{hasabilities 'admin_tasks'}}`);
		assert.equal(this.element.textContent.trim(), "false");
	});

	test("passes absence check with checkOwnsObject=true and modelId", async function (assert) {
		this.set("modelId", 123);
		await render(hbs`{{hasabilities 'admin_tasks' this.modelId true}}`);
		assert.equal(this.element.textContent.trim(), "false");
	});

	test("passes absence check with checkOwnsObject=false and modelId", async function (assert) {
		this.set("modelId", 123);
		await render(hbs`{{hasabilities 'admin_tasks' this.modelId false}}`);
		assert.equal(this.element.textContent.trim(), "false");
	});

});
