import { module, test } from "qunit";
import { setupTest } from "ember-qunit";
import { htmlSafe } from "@ember/template";
import { setupWindowMock } from "ember-window-mock";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import ENV from "freshservice/config/environment";
import { setupTranslations } from 'freshservice/tests/lib/intl';

const LOCALE = "en";
const TEST_ACCOUNT = {
	customTranslations: {
		module_names: {
			Ticket: "Case",
			Tickets: "Cases",
			ticket: "case",
			tickets: "cases",
		},
	},
};
const LOCALE_TRANSLATIONS = {
	foo: {
		bar: {
			ticket: "'{Ticket}'",
			tickets_list: "'{Tickets}' list",
			ticket_description: "'{ticket}' description",
			tickets_count: "<b>{count}</b> '{tickets}'",
		},
	},
};

module("Unit | Service | intl", function (hooks) {
	setupTest(hooks);
	setupWindowMock(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		this.intl.setLocale(LOCALE);
		this.intl.addTranslations(LOCALE, LOCALE_TRANSLATIONS);

		stubCurrentAccount(TEST_ACCOUNT);
	});

	hooks.afterEach(function () {
		this.owner.lookup("service:current-account").destroy();
	});

	// 1.
	test("Intl service exists with proper locale and build environment", function (assert) {
		assert.ok(this.intl);
		assert.equal(this.intl.locale, LOCALE);
		assert.ok(this.intl.exists("foo.bar.ticket", "en"));
		assert.equal(ENV.buildEnvironment, "test");
		assert.equal(ENV.environment, "test");
	});

	// 2.
	test("Intl service supports custom translations", async function (assert) {
		// Act
		const value1 = this.intl.t("foo.bar.ticket");
		const value2 = this.intl.t("foo.bar.tickets_list");
		const value3 = this.intl.t("foo.bar.ticket_description");
		const value4 = this.intl.t("foo.bar.tickets_count", { count: 123 });

		// Assert
		assert.equal(value1, "Case");
		assert.equal(value2, "Cases list");
		assert.equal(value3, "case description");
		assert.equal(value4, "<b>123</b> cases");
	});

	// 3.
	test("Intl service with test lang enabled (via window variable)", async function (assert) {
		// Assert
		window.TEST_LANGUAGE_ENABLER = true;

		// Act
		const value1 = this.intl.t("foo.bar.ticket");
		const value2 = this.intl.t("foo.bar.tickets_list");
		const value3 = this.intl.t("foo.bar.ticket_description");
		const value4 = this.intl.t("foo.bar.tickets_count", {
			count: 456,
			htmlSafe: true,
		});

		// Assert
		assert.equal(value1, "Case$$$$");
		assert.equal(value2, "Cases list$$$$");
		assert.equal(value3, "case description$$$$");
		assert.deepEqual(value4, htmlSafe("<b>456</b> cases$$$$"));

		window.TEST_LANGUAGE_ENABLER = false;
	});

	// 4.
	test("Intl service with test lang enabled (via localStorage)", async function (assert) {
		// Assert
		window.localStorage.setItem("EMBER_TEST_LANGUAGE_ENABLER", "true");

		// Act
		const value1 = this.intl.t("foo.bar.ticket");
		const value2 = this.intl.t("foo.bar.tickets_list");
		const value3 = this.intl.t("foo.bar.ticket_description");
		const value4 = this.intl.t("foo.bar.tickets_count", {
			count: 456,
			htmlSafe: true,
		});

		// Assert
		assert.equal(value1, "Case$$$$");
		assert.equal(value2, "Cases list$$$$");
		assert.equal(value3, "case description$$$$");
		assert.deepEqual(value4, htmlSafe("<b>456</b> cases$$$$"));

		window.localStorage.removeItem("EMBER_TEST_LANGUAGE_ENABLER");
	});
});
