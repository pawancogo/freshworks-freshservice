import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { JOURNEY_APPROVAL_API_URLS } from 'freshservice/constants/journeys/approval-api-urls';

module('Integration | Component | ui-components/common-module/tabs/approvals/show/content', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount({ hasTempFeature: () => false });
	});

	test('it uses apiOverrides.urls.CONTENT when provided to fetch approval content', async function (assert) {
		assert.expect(2);
		const approvalId = 361;
		let requestedUrl = null;
		this.server.get('/api/_/approvals-platform/approvals/:id/approval-content', (schema, request) => {
			requestedUrl = request.url;
			return { content: '<p>Journey approval content</p>' };
		});

		this.set('approval', { id: approvalId });
		this.set('modelType', 'changes');
		this.set('modelId', '1');
		this.set('apiOverrides', {
			urls: { CONTENT: JOURNEY_APPROVAL_API_URLS.CONTENT },
			params: {}
		});

		await render(hbs`
			<UiComponents::CommonModule::Tabs::Approvals::Show::Content
				@modelId       = {{this.modelId}}
				@modelType     = {{this.modelType}}
				@approval      = {{this.approval}}
				@apiOverrides  = {{this.apiOverrides}}
			/>
		`);

		assert.ok(requestedUrl?.includes(`approvals-platform/approvals/${approvalId}/approval-content`), 'Fetch was called with apiOverrides CONTENT URL');
		const contentEl = document.querySelector('.approval-content-container') || document.body;
		const hasContent = contentEl?.innerHTML?.includes('Journey approval content') || contentEl?.textContent?.includes('Journey approval content');
		assert.ok(hasContent, 'Approval content is displayed');
	});

	test('it uses default CONTENT URL when apiOverrides is not provided', async function (assert) {
		assert.expect(1);
		const approvalId = 362;
		let defaultUrlCalled = false;
		this.server.get('/api/_/change/1/approvals/362/approval-content', () => {
			defaultUrlCalled = true;
			return { content: 'Default content' };
		});

		this.set('approval', { id: approvalId });
		this.set('modelType', 'change');
		this.set('modelId', '1');

		await render(hbs`
			<UiComponents::CommonModule::Tabs::Approvals::Show::Content
				@modelId   = {{this.modelId}}
				@modelType = {{this.modelType}}
				@approval  = {{this.approval}}
			/>
		`);

		assert.ok(defaultUrlCalled, 'Fetch was called with default module/item_id/id CONTENT URL');
	});

	test('it uses NEW_CONTENT URL when approvals_writes_to_service feature flag is enabled', async function (assert) {
		assert.expect(1);
		const approvalId = 363;
		let newContentUrlCalled = false;
		stubCurrentAccount({ hasTempFeature: (flag) => flag === 'approvals_writes_to_service' });
		this.server.get('/api/_/approvals-platform/approvals/:id/approval-content', () => {
			newContentUrlCalled = true;
			return { content: 'New content' };
		});

		this.set('approval', { id: approvalId });
		this.set('modelType', 'change');
		this.set('modelId', '1');

		await render(hbs`
			<UiComponents::CommonModule::Tabs::Approvals::Show::Content
				@modelId   = {{this.modelId}}
				@modelType = {{this.modelType}}
				@approval  = {{this.approval}}
			/>
		`);

		assert.ok(newContentUrlCalled, 'Fetch was called with NEW_CONTENT URL when approvals_writes_to_service is enabled');
	});
});
