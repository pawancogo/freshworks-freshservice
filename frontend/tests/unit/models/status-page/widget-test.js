import { module, skip, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';

import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { WIDGET_STYLES } from 'freshservice/constants/admin/status-page/embeds/widgets';

const STUB_ACCOUNT = {
	full_domain: 'test/domain'
};

module('Unit | Model | status page/widget', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		const store = this.owner.lookup('service:store');
		stubCurrentAccount(STUB_ACCOUNT);
		const mockModel = {
			name: 'widget',
			style: WIDGET_STYLES.BANNER,
			createdAt: '2024-06-27T06:34:52Z',
			updatedAt: '2024-06-27T06:34:52Z',
			settings: {
				incident_text_color: '#234355',
				maintenance_text_color: '#aabbcc',
				incident_bg_color: '#234355',
				maintenance_bg_color: '#aabbcc',
				position: 1
			},
		};
		const model = store.createRecord('status-page/widget', mockModel);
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
			'Status widget model title should be matched'
		);
		assert.equal(
			this.mockModel.style,
			this.model.style,
			'Status widget model style should be matched'
		);
		assert.equal(
			this.mockModel.createdAt,
			this.model.createdAt,
			'Status widget model createdAt should be matched'
		);
	});

	test('it returns updatedAtDate correctly', function (assert) {
		const expectedUpdatedAtDate = '27 Jun, 2024';
		const updatedAtDate = this.model.updatedAtDate;

		assert.equal(updatedAtDate,expectedUpdatedAtDate,'returns the correct updatedAtDate');
	});

	skip('it returns embedCode correctly', function (assert) {
		const domain = 'https://localhost.com';
		let expectedEmbedCode =
`<script>
	const fsWidgetConfig = {
		domain: "localhost.com",
		id: "${this.model.id}",
	};
</script>
<script type="module" src="https://assets.freshservice.com/status/embeds/widgets.js"></script>`;

		assert.equal(this.model.embedCode(domain),expectedEmbedCode,'returns the correct embedCode');

		window.APP_ENV = 'staging';
		expectedEmbedCode =
`<script>
	const fsWidgetConfig = {
		domain: "localhost.com",
		id: "${this.model.id}",
	};
</script>
<script type="module" src="https://assets.freshgenie.com/status/embeds/widgets.js"></script>`;

	assert.equal(this.model.embedCode(domain),expectedEmbedCode,'returns the correct embedCode');
	window.APP_ENV = undefined;
	});
});
