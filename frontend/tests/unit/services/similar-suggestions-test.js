import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

module('Unit | Service | similar-suggestions', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		this.similarSuggestionsService = this.owner.lookup('service:similar-suggestions');
		this.store = this.owner.lookup('service:store');
		this.sinon = getSinonContext();
	});

	module('getSuggestionsList task', function (hooks) {
		hooks.beforeEach(function () {
			this.mockModel = {
				similarTicketsInfo: this.sinon.stub().resolves({ tickets: [1, 2, 3] }),
				similarChangesInfo: this.sinon.stub().resolves({ changes: [4, 5] }),
				similarAssetsInfo: this.sinon.stub().resolves({ assets: [6, 7, 8] })
			};

			this.freddyConfig = {
				tickets: {
					fetchContent: 'similarTicketsInfo'
				},
				changes: {
					fetchContent: 'similarChangesInfo'
				},
				assets: {
					fetchContent: 'similarAssetsInfo'
				}
			};
		});

		test('should return suggestions list', async function (assert) {
			const module = 'tickets';
			const payload = { search: 'test' };
			const expectedResponse = { tickets: [1, 2, 3] };

			const result = await this.similarSuggestionsService.getSuggestionsList.perform(
				module,
				this.freddyConfig,
				this.mockModel,
				payload
			);

			assert.deepEqual(result, expectedResponse);
			assert.ok(this.mockModel.similarTicketsInfo.calledOnceWith(payload));
		});

		test('should handle method rejection with error message', async function (assert) {
			const module = 'tickets';
			const flashSpy = spyFlashMessage('danger');

			this.mockModel.similarTicketsInfo.rejects(new Error('API Error'));

			const result = await this.similarSuggestionsService.getSuggestionsList.perform(
				module,
				this.freddyConfig,
				this.mockModel,
				{}
			);

			assert.strictEqual(result, undefined);
			assert.ok(flashSpy.calledOnce);
		});

		test('should pass payload to the fetch method', async function (assert) {
			const module = 'assets';
			const payload = { limit: 10, offset: 0, search: 'test query' };

			await this.similarSuggestionsService.getSuggestionsList.perform(
				module,
				this.freddyConfig,
				this.mockModel,
				payload
			);

			assert.ok(this.mockModel.similarAssetsInfo.calledOnceWith(payload));
		});

		test('should use empty object as default payload', async function (assert) {
			const module = 'tickets';

			await this.similarSuggestionsService.getSuggestionsList.perform(
				module,
				this.freddyConfig,
				this.mockModel
			);

			assert.ok(this.mockModel.similarTicketsInfo.calledOnceWith({}));
		});
	});
});
