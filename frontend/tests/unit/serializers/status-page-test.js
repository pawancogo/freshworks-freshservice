import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { set } from '@ember/object';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { getDomainName } from 'freshservice/utils/status-page/create';
import {
	DEFAULT_THEME,
	PREVIOUS_DEFAULT_INACCESSIBLE_THEME,
} from 'freshservice/constants/admin/status-page/common';

const STUB_ACCOUNT = {
	accountName: 'acemic',
	full_domain: 'acemic-domain.status.freshservice.com',
};

module('Unit | Serializer | status-page', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(async function () {
		set(this, 'store', this.owner.lookup('service:store'));
		stubCurrentAccount(STUB_ACCOUNT);
	});

	test('should serialize records', function (assert) {
		let record = this.store.createRecord('status-page', {
			name: STUB_ACCOUNT.accountName,
			domain: getDomainName(STUB_ACCOUNT.full_domain),
		});

		let serializedRecord = record.serialize();

		assert.ok(serializedRecord);
		assert.equal(serializedRecord.domain, STUB_ACCOUNT.full_domain); // serialized domain
	});

	test('Check `normalizeFindAllResponse`', function (assert) {
		let model = this.store.modelFor('status-page');
		let serializer = this.store.serializerFor('status-page');

		const payload = {
			'status-pages': [
				{
					name: 'test',
					domain: 'localhost.freshservice.com',
				},
			],
		};

		let json = serializer.normalizeResponse(
			this.store,
			model,
			payload,
			null,
			'findAll'
		);

		assert.equal(json.data.length, 1);
		assert.equal(json.data[0].attributes.domain, 'localhost');
	});

	test('status page - serializer: should remove login policy', function (assert) {
		// when status page settings has login policy
		let record = this.store.createRecord('status-page', {
			name: STUB_ACCOUNT.accountName,
			domain: getDomainName(STUB_ACCOUNT.full_domain),
			private: true,
			settings: {
				login_policy: {
					entrypoint_id: '123',
					name: 'custom',
					url: 'https://custom.com',
				},
				ip_ranges: [{ start: '123.2.2.1', end: '124.2.2.1' }],
			},
		});

		let serializedRecord = record.serialize();
		let settingAttributes = Object.keys(serializedRecord.settings);
		let isLoginPolicyKeyExist = settingAttributes.some(
			(attr) => attr === 'login_policy'
		);
		assert.notOk(
			isLoginPolicyKeyExist,
			'login policy is removed from status page settings'
		);

		// when status page settings does not contain login policy
		record = this.store.createRecord('status-page', {
			name: STUB_ACCOUNT.accountName,
			domain: getDomainName(STUB_ACCOUNT.full_domain),
			private: true,
			settings: {
				ip_ranges: [{ start: '123.2.2.1', end: '124.2.2.1' }],
			},
		});

		serializedRecord = record.serialize();
		settingAttributes = Object.keys(serializedRecord.settings);
		isLoginPolicyKeyExist = settingAttributes.some(
			(attr) => attr === 'login_policy'
		);
		assert.notOk(
			isLoginPolicyKeyExist,
			'login policy is removed from status page settings'
		);
	});

	test('should handle reply_email when flag is enabled', function (assert) {
		let record = this.store.createRecord('status-page', {
			name: STUB_ACCOUNT.accountName,
			domain: getDomainName(STUB_ACCOUNT.full_domain),
			private: true,
			settings: {
				reply_email: {
					verified_email: 'abc1@test.com',
					verified_type: 'custom',
				},
			},
		});
		const serializedRecord = record.serialize();
		const replyEmailAttributes = Object.keys(
			serializedRecord.settings.reply_email
		);
		const isDraftEmailPresent = replyEmailAttributes.some(
			(attr) => attr === 'draft_email'
		);
		const isVerifiedEmailPresent = replyEmailAttributes.some(
			(attr) => attr === 'verified_email'
		);
		const isVerifiedTypePresent = replyEmailAttributes.some(
			(attr) => attr === 'verified_type'
		);
		assert.ok(isDraftEmailPresent, 'Draft email is present');
		assert.notOk(isVerifiedEmailPresent, 'Verified email is not present');
		assert.notOk(isVerifiedTypePresent, 'Verified type is not present');
	});

	test('status page - serializer: should send only custom_domain data when adapterOptions.updateCustomDomain is true', function (assert) {
		let record = this.store.createRecord('status-page', {
			name: STUB_ACCOUNT.accountName,
			domain: getDomainName(STUB_ACCOUNT.full_domain),
			customDomain: 'custom.com',
		});
		// create snapshot with adapterOptions.updateCustomDomain as true
		const snapshot = record._createSnapshot();
		snapshot.adapterOptions = { updateCustomDomain: true };

		const serializer = this.store.serializerFor('status-page');
		const serializedRecord = serializer.serialize(snapshot);

		assert.deepEqual(
			serializedRecord,
			{
				custom_domain: 'custom.com',
			},
			'custom_domain data is sent'
		);
	});

	test('status page - serializer: should send only private attribute when adapterOptions.onlyPrivate is true', function (assert) {
		let record = this.store.createRecord('status-page', {
			name: STUB_ACCOUNT.accountName,
			domain: getDomainName(STUB_ACCOUNT.full_domain),
			private: true,
		});

		//create snapshot with adapterOptions.onlyPrivate as true
		const snapshot = record._createSnapshot();
		snapshot.adapterOptions = { onlyPrivate: true };

		const serializer = this.store.serializerFor('status-page');
		const serializedRecord = serializer.serialize(snapshot);

		assert.deepEqual(
			serializedRecord,
			{
				private: true,
			},
			'private attribute is sent'
		);
	});

	test('normalizeBrandIdentity: old status page theme with no color or font changes -> migrates to DEFAULT_THEME', function (assert) {
		const serializer = this.store.serializerFor('status-page');
		const input = { ...PREVIOUS_DEFAULT_INACCESSIBLE_THEME };
		const output = serializer.normalizeBrandIdentity(input);

		assert.deepEqual(
			output,
			{
				...DEFAULT_THEME,
			},
			'Old theme migrates to DEFAULT_THEME'
		);
	});

	test('normalizeBrandIdentity: old status page with fonts changed but not colors -> colors are migrated to DEFAULT_THEME', function (assert) {
		const serializer = this.store.serializerFor('status-page');
		const updatedFonts = {
			base_font: 'Roboto',
			heading_font: 'Roboto',
			secondary_font: 'Roboto',
		};
		const input = { ...PREVIOUS_DEFAULT_INACCESSIBLE_THEME, ...updatedFonts };

		const output = serializer.normalizeBrandIdentity(input);
		assert.deepEqual(
			output,
			{
				...DEFAULT_THEME,
				...updatedFonts,
			},
			'Colors are migrated to DEFAULT_THEME'
		);
	});

	test('normalizeBrandIdentity: old status page with colors and fonts changed -> returns input unchanged', function (assert) {
		const serializer = this.store.serializerFor('status-page');
		const input = {
			...PREVIOUS_DEFAULT_INACCESSIBLE_THEME,
			base_color: '#000001',
			base_font: 'Roboto',
		};
		const output = serializer.normalizeBrandIdentity(input);
		assert.deepEqual(
			output,
			input,
			'When theme is modified from old defaults, object is returned as-is'
		);
	});

	test('normalizeBrandIdentity: new status page (DEFAULT_THEME) -> returns input unchanged', function (assert) {
		const serializer = this.store.serializerFor('status-page');
		const input = { ...DEFAULT_THEME };
		const output = serializer.normalizeBrandIdentity(input);
		assert.deepEqual(
			output,
			input,
			'New default theme passes through unchanged'
		);
	});
});
