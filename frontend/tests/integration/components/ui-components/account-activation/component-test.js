import {module, test} from "qunit";
import {setupRenderingTest} from "ember-qunit";
import {render} from "@ember/test-helpers";
import {hbs} from "ember-cli-htmlbars";
import {setupTranslations} from "freshservice/tests/lib/intl";
import {stubCurrentUser} from "freshservice/tests/lib/stub-current-user";

const TEST_USER_DATA = {
	hasActiveFreshId: true,
};

module("Integration | Component | ui-components/account-activation", function (
	hooks
) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	test("should render account activation screen", async function (assert) {
		await render(hbs`<UiComponents::AccountActivation />`);
		let activationTitle = this.intl.t("fs.projects.activation_title");
		let activationDescription = this.intl.t("fs.projects.activation_description");
		assert.ok(this.element.textContent.trim().includes(activationTitle));
		assert.ok(this.element.textContent.trim().includes(activationDescription));
	});

	test("should render given child components", async function (assert) {
		stubCurrentUser(TEST_USER_DATA);
		this.set('test_data', 'template block text');

		await render(hbs`
			 <UiComponents::AccountActivation>
			   <h1>{{this.test_data}}</h1>
			 </UiComponents::AccountActivation>
	   `);

		assert.equal(this.element.textContent.trim(), this.test_data);
	});
});
