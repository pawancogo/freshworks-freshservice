import { module, test } from 'qunit';
import { A } from '@ember/array';
import { set } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { render, fillIn, triggerKeyEvent, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { t } from 'ember-intl/test-support';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import emailDomainsPage from 'freshservice/tests/pages/components/admin/status-page/security-settings/email-domains';
import {
	MAX_EMAIL_DOMAINS,
	EMAIL_DOMAIN_ERRORS
} from 'freshservice/constants/admin/status-page/security-settings';

const STUB_ACCOUNT = {
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8,
	temp_features: A(['itom_sp_asm'])
};

const STUB_CURRENT_USER = { userId: '999999' };

const PRIVATE_STATUS_PAGE_SETTINGS = {
	settings: {
		login_policy: {
			entrypoint_id: null,
			name: 'default login policy',
			url: 'https://default-policy-ss.com'
		},
		ip_ranges: [],
		reply_email: { verified_type: 'default', verified_email: 'noreply@freshservice.com' }
	},
	private: true
};

const EMAIL_DOMAINS_INPUT = '#inp-field-email-domains-multiselect';
const VALID_DOMAINS = ['acme.com', 'example.com', 'domain3.com'];
const INVALID_DOMAINS = ['domain/com', '@@@', '!!!', 'domain..com'];

module('Integration | Component | admin/status-page/security-settings/email-domains', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentUser(STUB_CURRENT_USER);
		stubCurrentAccount(STUB_ACCOUNT);
		this.showErrorMessage = false;
		await this.store.findAll('workspace');
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
	});

	const createStatusPage = async function (customValues) {
		if (customValues) {
			this.server.create('status-page', customValues);
		} else {
			this.server.create('status-page', 'withSettings');
		}
		const statusPages = await this.store.findAll('status-page');
		set(this, 'statusPage', statusPages.firstObject);
	};

	const renderEmailDomains = async function (customValues) {
		await createStatusPage.call(this, customValues);
		return render(hbs`
			<Admin::StatusPage::SecuritySettings::EmailDomains
				@statusPage={{this.statusPage}}
				@showErrorMessage={{this.showErrorMessage}}
			/>
		`);
	};

	// --- Rendering ---

	module('Rendering', function () {
		test('[test-id: 61809348, 61809350] should render section and multiselect for public status page (no toggle)', async function (assert) {
			await renderEmailDomains.call(this);
			const emailDomains = emailDomainsPage;

			assert.ok(emailDomains.isVisible, 'email domains section is displayed');
			assert.equal(emailDomains.title.text, t('fs.status_page.security_settings.email_domains.title'), 'title is displayed');
			assert.ok(emailDomains.description.text.includes(t('fs.status_page.security_settings.email_domains.subtitle')), 'subtitle is rendered');
			assert.ok(emailDomains.multiselect.isVisible, 'multi-select input field is displayed');
			assert.equal(emailDomains.multiselect.input.placeholder, t('fs.status_page.security_settings.email_domains.placeholder'), 'placeholder is rendered');
			assert.notOk(emailDomains.restrictionToggle.isVisible, 'restrict toggle is not displayed for public status page');
		});

		test('[test-id: 61809349, 61809350, 61809355, 61809356, 61809389] should render section with restrict toggle for private status page', async function (assert) {
			this.server.create('freshid/authentication');
			await renderEmailDomains.call(this, { ...PRIVATE_STATUS_PAGE_SETTINGS });
			const emailDomains = emailDomainsPage;

			assert.ok(emailDomains.isVisible, 'email domains section is displayed');
			assert.equal(emailDomains.title.text, t('fs.status_page.security_settings.email_domains.title'), 'title is displayed');
			assert.ok(emailDomains.description.text.includes(t('fs.status_page.security_settings.email_domains.subtitle')), 'subtitle is rendered');
			assert.ok(emailDomains.multiselect.isVisible, 'multi-select input field is displayed');
			assert.ok(emailDomains.restrictionToggle.isVisible, 'restrict toggle is displayed for private status page');
			assert.notOk(emailDomains.restrictionToggle.toggle.enabled, 'restrict toggle is OFF by default');
			assert.equal(emailDomains.restrictionToggle.title.text, t('fs.status_page.security_settings.email_domains.access_restriction.title'), 'toggle title is rendered');
			assert.equal(emailDomains.restrictionToggle.description.text, t('fs.status_page.security_settings.email_domains.access_restriction.subtitle'), 'description is displayed below toggle label');
		});

		test('[test-id: 61809354] should render pre-existing domains as chips on load', async function (assert) {
			this.server.create('freshid/authentication');
			await renderEmailDomains.call(this, {
				...PRIVATE_STATUS_PAGE_SETTINGS,
				settings: { ...PRIVATE_STATUS_PAGE_SETTINGS.settings, internal_email_domains: [VALID_DOMAINS[0], VALID_DOMAINS[1]] }
			});
			const emailDomains = emailDomainsPage;

			assert.equal(emailDomains.multiselect.pills.length, 2, 'pre-existing domains are rendered as chips');
			assert.equal(emailDomains.multiselect.pills[0].text, VALID_DOMAINS[0], 'first domain chip is rendered');
			assert.equal(emailDomains.multiselect.pills[1].text, VALID_DOMAINS[1], 'second domain chip is rendered');
		});
	});

	// --- Pills: add, remove ---

	module('Pills: add and remove', function () {
		test('[test-id: 61809351] should add valid domain as chip and clear input on Enter', async function (assert) {
			await renderEmailDomains.call(this);
			const emailDomains = emailDomainsPage;

			assert.equal(emailDomains.multiselect.pills.length, 0, 'no chips exist initially');
			await fillIn(EMAIL_DOMAINS_INPUT, VALID_DOMAINS[0]);
			await triggerKeyEvent(EMAIL_DOMAINS_INPUT, 'keydown', 'Enter');

			assert.equal(emailDomains.multiselect.pills.length, 1, 'domain is converted into a chip');
			assert.equal(emailDomains.multiselect.pills[0].text, VALID_DOMAINS[0], 'chip displays the correct domain');
			assert.dom(EMAIL_DOMAINS_INPUT).hasValue('', 'input area is cleared for the next entry');
		});

		test('[test-id: 61809352, 61809353] should add multiple domains and remove individual chips', async function (assert) {
			await renderEmailDomains.call(this);
			const emailDomains = emailDomainsPage;

			for (const domain of VALID_DOMAINS) {
				await fillIn(EMAIL_DOMAINS_INPUT, domain);
				await triggerKeyEvent(EMAIL_DOMAINS_INPUT, 'keydown', 'Enter');
			}
			assert.equal(emailDomains.multiselect.pills.length, VALID_DOMAINS.length, 'all domains are added as chips');
			assert.equal(emailDomains.multiselect.pills[0].text, VALID_DOMAINS[0], 'chip 1 displays correctly');
			assert.equal(emailDomains.multiselect.pills[1].text, VALID_DOMAINS[1], 'chip 2 displays correctly');
			assert.equal(emailDomains.multiselect.pills[2].text, VALID_DOMAINS[2], 'chip 3 displays correctly');

			await emailDomains.multiselect.removeBtns[0].click();
			assert.equal(emailDomains.multiselect.pills.length, VALID_DOMAINS.length - 1, 'one chip is removed');
			assert.equal(emailDomains.multiselect.pills[0].text, VALID_DOMAINS[1], 'remaining chips are unaffected');
		});

		test('[test-id: 61809377, 61809378] should reject duplicate, empty and whitespace-only inputs', async function (assert) {
			await renderEmailDomains.call(this);
			const emailDomains = emailDomainsPage;

			await fillIn(EMAIL_DOMAINS_INPUT, VALID_DOMAINS[0]);
			await triggerKeyEvent(EMAIL_DOMAINS_INPUT, 'keydown', 'Enter');
			assert.equal(emailDomains.multiselect.pills.length, 1, 'first domain is added');

			await fillIn(EMAIL_DOMAINS_INPUT, VALID_DOMAINS[0]);
			await triggerKeyEvent(EMAIL_DOMAINS_INPUT, 'keydown', 'Enter');
			assert.equal(emailDomains.multiselect.pills.length, 1, 'duplicate is rejected');

			await triggerKeyEvent(EMAIL_DOMAINS_INPUT, 'keydown', 'Enter');
			assert.equal(emailDomains.multiselect.pills.length, 1, 'empty input is rejected');

			await fillIn(EMAIL_DOMAINS_INPUT, '   ');
			await triggerKeyEvent(EMAIL_DOMAINS_INPUT, 'keydown', 'Enter');
			assert.equal(emailDomains.multiselect.pills.length, 1, 'whitespace-only input is rejected');
		});
	});

	// --- Domain removal warning ---
	module('Domain removal warning', function () {
		test('[test-id: 61809383] should display inline warning when a pre-existing domain chip is removed', async function (assert) {
			this.server.create('freshid/authentication');
			await renderEmailDomains.call(this, {
				...PRIVATE_STATUS_PAGE_SETTINGS,
				settings: {
					...PRIVATE_STATUS_PAGE_SETTINGS.settings,
					internal_email_domains: [VALID_DOMAINS[0], VALID_DOMAINS[1]]
				}
			});
			const emailDomains = emailDomainsPage;

			assert.equal(emailDomains.multiselect.pills.length, 2, 'two pre-existing domain chips are rendered');
			assert.dom('.inline-messages-warning').doesNotExist('no removal warning shown initially');

			await emailDomains.multiselect.removeBtns[0].click();

			assert.dom('.inline-messages-warning').exists('domain removal warning is shown after removing a pre-existing chip');
		});
	});

	// --- Toggle ---

	module('Restrict toggle', function () {
		test('[test-id: 61809356] should toggle restrict to internal users on private status page', async function (assert) {
			this.server.create('freshid/authentication');
			await renderEmailDomains.call(this, { ...PRIVATE_STATUS_PAGE_SETTINGS });
			const emailDomains = emailDomainsPage;

			assert.notOk(emailDomains.restrictionToggle.toggle.enabled, 'restrict toggle is OFF initially');
			await emailDomains.restrictionToggle.toggle.click();
			assert.ok(emailDomains.restrictionToggle.toggle.enabled, 'restrict toggle is ON after click');
		});
	});

	// --- Validation ---

	module('Validation', function () {
		test('should show required error when restrict is ON with no domains and showErrorMessage is true', async function (assert) {
			this.server.create('freshid/authentication');
			await renderEmailDomains.call(this, { ...PRIVATE_STATUS_PAGE_SETTINGS });
			const emailDomains = emailDomainsPage;

			await emailDomains.restrictionToggle.toggle.click();
			set(this, 'showErrorMessage', true);
			await settled();

			assert.ok(emailDomains.error.isVisible, 'required error is displayed');
			assert.equal(emailDomains.error.text, t(EMAIL_DOMAIN_ERRORS.MIN_LIMIT), 'correct required error message is shown');
		});

		test('[test-id: 61809374, 61809375, 61809376] should display validation error for invalid domain formats when showErrorMessage is true', async function (assert) {
			await renderEmailDomains.call(this);
			const emailDomains = emailDomainsPage;

			for (const domain of INVALID_DOMAINS) {
				await fillIn(EMAIL_DOMAINS_INPUT, domain);
				await triggerKeyEvent(EMAIL_DOMAINS_INPUT, 'keydown', 'Enter');
			}
			assert.equal(emailDomains.multiselect.pills.length, INVALID_DOMAINS.length, 'invalid entries are added as chips with error styling');

			set(this, 'showErrorMessage', true);
			await settled();
			assert.ok(emailDomains.error.isVisible, 'validation error is displayed');
			assert.equal(emailDomains.error.text, t(EMAIL_DOMAIN_ERRORS.INVALID_FORMAT), 'correct error message is shown');
		});

		test('[test-id: 61809352] should show max limit error and clear after removing excess domain', async function (assert) {
			await renderEmailDomains.call(this);
			const emailDomains = emailDomainsPage;

			for (let i = 1; i <= MAX_EMAIL_DOMAINS + 1; i++) {
				await fillIn(EMAIL_DOMAINS_INPUT, `domain${i}.com`);
				await triggerKeyEvent(EMAIL_DOMAINS_INPUT, 'keydown', 'Enter');
			}
			assert.equal(emailDomains.multiselect.pills.length, MAX_EMAIL_DOMAINS + 1, `${MAX_EMAIL_DOMAINS + 1} domains are added`);

			set(this, 'showErrorMessage', true);
			await settled();
			assert.ok(emailDomains.error.isVisible, 'max limit error is displayed');
			assert.equal(emailDomains.error.text, t(EMAIL_DOMAIN_ERRORS.MAX_LIMIT), 'correct error message is shown');

			await emailDomains.multiselect.removeBtns[0].click();
			assert.equal(emailDomains.multiselect.pills.length, MAX_EMAIL_DOMAINS, `${MAX_EMAIL_DOMAINS} domains remain`);
			assert.notOk(emailDomains.error.isVisible, 'error is cleared after removing excess domain');
		});
	});
});
