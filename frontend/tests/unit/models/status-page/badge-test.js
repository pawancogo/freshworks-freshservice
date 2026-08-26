import { module, skip, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';

import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { BADGE_STYLES } from 'freshservice/constants/admin/status-page/embeds/badge';

const STUB_ACCOUNT = {
	full_domain: 'test/domain'
};

module('Unit | Model | status page/badge', function(hooks) {
  setupTest(hooks);

	hooks.beforeEach(function () {
		const store = this.owner.lookup('service:store');
		stubCurrentAccount(STUB_ACCOUNT);
		const mockModel = {
			name: 'badge',
			style: BADGE_STYLES.HIGHLIGHTED,
			createdAt: '2024-06-27T06:34:52Z',
			updatedAt: '2024-06-28T06:34:52Z',
			settings: {
				text: 'Text Demo',
				text_color: '#234355',
				text_bg_color: '#aabbcc',
				timestamp_color: '#232321',
				rounded: true,
				display_timestamp: false,
			},
		};
		const model = store.createRecord('status-page/badge', mockModel);
		setProperties(this, {
			mockModel,
			model,
			store
		});
	});

	test('it exists', function (assert) {
		assert.equal(
			this.mockModel.title,
			this.model.title,
			'Badge model title should be matched'
		);
		assert.equal(
			this.mockModel.style,
			this.model.style,
			'Badge model style should be matched'
		);
		assert.equal(
			this.mockModel.createdAt,
			this.model.createdAt,
			'Badge model createdAt should be matched'
		);
	});

	test('it returns updatedAtDate correctly', function (assert) {
		const expectedUpdatedAtDate = '27 Jun, 2024';
		this.model.updatedAt = '2024-06-27T06:34:52Z';
		const updatedAtDate = this.model.updatedAtDate;

		assert.equal(updatedAtDate,expectedUpdatedAtDate,'returns the correct updatedAtDate');
	});

	test('it returns isUpdated correctly', function (assert) {
		assert.true(this.model.isUpdated, 'returns isUpdated correctly');

		this.model.updatedAt = '2024-06-26T06:34:52Z';
		assert.false(this.model.isUpdated, 'returns isUpdated correctly');
	});

	skip('it returns embedCode correctly', function (assert) {
		const domain = 'https://localhost.com';
		let expectedEmbedCode =
`<fs-status-badge badge-id="${this.model.id}" domain="localhost.com"></fs-status-badge>
<script type="module" src="https://assets.freshservice.com/status/embeds/badges.js"></script>`;

		assert.equal(this.model.embedCode(domain), expectedEmbedCode,'returns the correct embedCode');

		window.APP_ENV = 'staging';
		expectedEmbedCode =
`<fs-status-badge badge-id="${this.model.id}" domain="localhost.com"></fs-status-badge>
<script type="module" src="https://assets.freshgenie.com/status/embeds/badges.js"></script>`;

	assert.equal(this.model.embedCode(domain), expectedEmbedCode,'returns the correct embedCode');
	window.APP_ENV = undefined;
	});
});
