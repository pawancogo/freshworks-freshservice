import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { workspaceIdFromUrl, getStorageAppAdditionalInfo } from 'freshservice/utils/document-template';
import { STORAGE_PROVIDER_NAMES } from 'freshservice/constants/admin/document-templates/storage-configuration';
import ENV from 'freshservice/config/environment';
import window from 'ember-window-mock';

const ACCOUNT_URL_INFO_KEY = 'fs.module_admin.document_templates.storage_configuration.account_url_info';

module('Unit | Utility | document-template', function(hooks) {
	setupTest(hooks);
	setupTranslations(hooks);

	let originalEnvironment;

	hooks.beforeEach(function() {
		originalEnvironment = ENV.environment;
	});

	hooks.afterEach(function() {
		ENV.environment = originalEnvironment;
	});

	function mockPathname(pathname) {
		window.location.pathname = pathname;
	}

	test('should extract workspace ID from URL in non-test environment', function(assert) {
		assert.expect(1);

		ENV.environment = 'development';
		mockPathname('/ws/123/admin/document-templates');

		const result = workspaceIdFromUrl();
		assert.strictEqual(result, '123', 'Extracts workspace ID from URL');
	});

	test('should return empty string in test environment', function(assert) {
		assert.expect(1);

		mockPathname('/ws/123/admin/document_templates');

		const result = workspaceIdFromUrl();
		assert.strictEqual(result, '', 'Returns empty string in test environment');
	});

	module('getStorageAppAdditionalInfo', function(hooks) {
		hooks.beforeEach(function() {
			this.intl = this.owner.lookup('service:intl');
		});

		test('returns default config when storageApp is null', function(assert) {
			assert.expect(2);
			const result = getStorageAppAdditionalInfo(null, this.intl, '');

			assert.strictEqual(result.prefix, '', 'Prefix is empty');
			assert.strictEqual(result.prefixTooltip, this.intl.t(ACCOUNT_URL_INFO_KEY), 'Prefix tooltip uses default key');
		});

		test('returns default config for SharePoint app with siteUrl', function(assert) {
			assert.expect(2);
			const storageApp = {
				storageProviderName: STORAGE_PROVIDER_NAMES.SHAREPOINT,
				siteUrl: 'https://contoso.sharepoint.com/'
			};
			const result = getStorageAppAdditionalInfo(storageApp, this.intl, '');

			assert.strictEqual(result.prefix, 'https://contoso.sharepoint.com/', 'Prefix is app siteUrl');
			assert.strictEqual(result.prefixTooltip, this.intl.t(ACCOUNT_URL_INFO_KEY), 'Prefix tooltip is account URL info');
		});

		test('returns default config when storageApp has unknown provider', function(assert) {
			assert.expect(2);
			const storageApp = { storageProviderName: 'unknown_provider', siteUrl: 'https://example.com/' };
			const result = getStorageAppAdditionalInfo(storageApp, this.intl, '');

			assert.strictEqual(result.prefix, 'https://example.com/', 'Prefix falls back to siteUrl');
			assert.strictEqual(result.prefixTooltip, this.intl.t(ACCOUNT_URL_INFO_KEY), 'Prefix tooltip falls back to default');
		});

		test('returns Google Drive config with empty prefix when no root folder selected', function(assert) {
			assert.expect(2);
			const storageApp = { storageProviderName: STORAGE_PROVIDER_NAMES.GOOGLE_DRIVE };
			const result = getStorageAppAdditionalInfo(storageApp, this.intl, '');

			assert.strictEqual(result.prefix, '', 'Prefix is empty when no root folder');
			assert.ok(result.prefixTooltip.toString().length > 0, 'Prefix tooltip has content');
		});

		test('returns Google Drive config with my-drive prefix when My Drive selected', function(assert) {
			assert.expect(3);
			const storageApp = { storageProviderName: STORAGE_PROVIDER_NAMES.GOOGLE_DRIVE };
			const result = getStorageAppAdditionalInfo(storageApp, this.intl, 'my-drive');

			assert.strictEqual(result.prefix, 'my-drive/', 'Prefix is root folder with trailing slash');
			assert.ok(result.prefixTooltip, 'Prefix tooltip is set');
			assert.ok(result.prefixTooltip.toString().includes('my-drive'), 'Prefix tooltip includes selected root folder');
		});

		test('returns Google Drive config with shared-drives prefix when Shared Drives selected', function(assert) {
			assert.expect(3);
			const storageApp = { storageProviderName: STORAGE_PROVIDER_NAMES.GOOGLE_DRIVE };
			const result = getStorageAppAdditionalInfo(storageApp, this.intl, 'shared-drives');

			assert.strictEqual(result.prefix, 'shared-drives/', 'Prefix is shared-drives with trailing slash');
			assert.ok(result.prefixTooltip, 'Prefix tooltip is set');
			assert.ok(result.prefixTooltip.toString().includes('shared-drives'), 'Prefix tooltip includes selected root folder');
		});
	});
});
