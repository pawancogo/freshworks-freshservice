import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import { isPresent } from '@ember/utils';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import { defaultCustomTranslations } from 'freshservice/tests/data/custom-translations';
import { ALL_SUPPORTED_LOCALES } from 'freshservice/constants/locales';

const TEST_ACCOUNT = {
	customTranslations: defaultCustomTranslations
};

// All values from en.json containing html tags
// Any new values with html tags in en.json to be added to this list !!
const LOCALE_VALUES_WITH_HTML_CONTENT = [
	{ key: 'fs.applications.classify_software_desc_second' },
	{
		key: 'fs.applications.detail.tabs.installations_with_count',
		params: [{ key: 'installation_count', value: 0 }],
	},
	{
		key: 'fs.applications.detail.tabs.contracts_with_count',
		params: [{ key: 'license_count', value: 0 }],
	},
	{
		key: 'fs.applications.detail.visuals.users_with_count',
		params: [{ key: 'user_count', value: 0 }],
	},
	{ key: 'fs.applications.detail.visuals.enable_contract_text' },
	{
		key: 'fs.footer.byfreshworks',
		params: [{ key: 'websiteURL', value: 0 }],
	}
];

const getHTMLContent = element => {
	let textArea = document.createElement('textarea');
	let elementHTML = element.innerHTML.replace(`<div id="modal-overlays"></div>`, '');
	elementHTML = elementHTML.replace(`<div id="header-page-title-container"></div>`, '');

	textArea.innerHTML = elementHTML.trim();
	return textArea.value;
}

async function testAllHTMLContentValues(assert) {
	const contentCount = LOCALE_VALUES_WITH_HTML_CONTENT.length;
	let done = assert.async(contentCount);

	async function _test(values) {
		/* eslint-disable no-unused-vars */
		for (let obj of values) {
			let { key, params } = obj;
			let options = {};

			// Build options for the translate method
			if (isPresent(params)) {
				options = params.reduce((obj, { key, value }) => {
					obj[key] = value;
					return obj;
				}, {});
			}

			const expectedText = this.intl.t(key, options);
			this.inputValue = expectedText;

			await render(hbs`{{html-safe this.inputValue}}`);

			const actualText = getHTMLContent(this.element);
			assert.deepEqual(actualText, expectedText);

			done();
		}
	}

	await _test.call(this, LOCALE_VALUES_WITH_HTML_CONTENT);
}

module('Integration | Helper | html-safe-test', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks); // locale = 'en'

	hooks.beforeEach(function () {
		stubCurrentAccount(TEST_ACCOUNT);
	});

	test('it should pass with plain text content', async function (assert) {
		this.inputValue = `safe content`;

		await render(hbs`{{html-safe this.inputValue}}`);

		assert.equal(this.element.textContent.trim(), `safe content`);
	});

	test('it should pass with unescaped html string', async function (assert) {
		this.inputValue = `<script>alert("XSS")</script>`;

		await render(hbs`{{html-safe this.inputValue}}`);

		assert.equal(this.element.textContent.trim(), `alert("XSS")`);
	});

	test('it should pass with escaped html string', async function (assert) {
		this.inputValue = `&lt;div&gt;test string&lt;/div&gt;`;

		await render(hbs`{{html-safe this.inputValue}}`);

		assert.equal(this.element.textContent.trim(), `<div>test string</div>`);
	});

	test('it should pass with unescaped incomplete html string', async function (assert) {
		this.inputValue = `<script>alert('XSS')</script`;

		await render(hbs`{{html-safe this.inputValue}}`);

		assert.equal(this.element.textContent.trim(), `alert('XSS')</script`);
	});

	/*
		==================
		The following testcases are added
			- as a gatecheck in case of `ember-intl` add-on version upgrades.
			- to check the values in en.json that contain html tags and attributes are properly escaped
		==================
	*/

	test('it should check strings with wrongly escaped html tags from en.json', async function (assert) {
		// Adding wrongly escaped dummy value as part of current locale intl translations
		this.intl.addTranslations('en', {
			__test_dummy:
				`Click the button <a class='link' href='https://www.freshworks.com/freshservice/'>here</a> to enable the feature.`,
		});

		const expectedText = this.intl.t('__test_dummy');
		this.inputValue = expectedText;

		await render(hbs`{{html-safe this.inputValue}}`);

		const actualText = getHTMLContent(this.element);
		assert.notEqual(expectedText, actualText);
		assert.equal(actualText, "Click the button");
	});

});

// Test values with html strings from all locale json files
// Checks for all values present in the LOCALE_VALUES_WITH_HTML_CONTENT constant
ALL_SUPPORTED_LOCALES.forEach((locale) => {
	module(`Integration | Helper | html-safe-test (${locale}.json)`, function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks, undefined, locale);

		hooks.beforeEach(function () {
			stubCurrentAccount(TEST_ACCOUNT);
		});

		test(`it should check strings with html tags from ${locale}.json`, async function (assert) {
			const contentCount = LOCALE_VALUES_WITH_HTML_CONTENT.length;
			assert.expect(contentCount);

			await testAllHTMLContentValues.call(this, assert);
		});
	});
});
