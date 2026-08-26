import { module, test } from "qunit";
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import hbs from "htmlbars-inline-precompile";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

const TEST_ACCOUNT_BOOTSTRAP_DATA = {
	features: ["itil_modules", "cmdb", "audit_log", "round_robin"],
};

module("Integration | Helper | hasfeature", function (hooks) {
	setupRenderingTest(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount(TEST_ACCOUNT_BOOTSTRAP_DATA);
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
	});

	test("passes presence check", async function (assert) {
		await render(hbs`{{hasfeature 'itil_modules'}}`);
		assert.equal(this.element.textContent.trim(), "true");
	});

	test("passes absence check", async function (assert) {
		await render(hbs`{{hasfeature 'alert_management'}}`);
		assert.equal(this.element.textContent.trim(), "false");
	});
});
