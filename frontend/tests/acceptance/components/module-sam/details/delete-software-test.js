import { module, test } from 'qunit';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import sams from 'freshservice/mirage/fixtures/sams';

import samDetails from 'freshservice/tests/pages/components/module-sam/sam-details';
import samList from 'freshservice/tests/pages/components/module-sam/sam-list';

import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

const ADRESS_BOOK_MANAGER = sams.find((app) => app.id === 1);

module('Acceptance | Component | module-sam | details | delete', function(hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function() {
		stubCurrentUser(PLAY_GOD_USER);
		stubCurrentAccount({
			subscription: {
				subscription_plan: "Enterprise"
			},
			isSingleWsMode: false,
			currentWorkspaceId: 1
		});
		this.server.create('sam', ADRESS_BOOK_MANAGER);
	});

	test('deleting a software should remove the entry and show success toaster', async function(assert) {
		// Arrange
		let successFlashSpy = spyFlashMessage();

		// Act
		await samDetails.visit({ id: 1 })
			.delete()
			.confirmDelete();

		// Assert
		assert.ok(await successFlashSpy.calledOnce);
		assert.ok(samList.isTableEmpty);
	});

	test('deleting a software with licenses should throw toaster error', async function(assert) {
		// Arrange
		let errorFlashSpy = spyFlashMessage('danger');

		// Mocking the api to throw error
		this.server.delete('/api/_/applications/:id', () => {
			return {
				errors: [{
					message: 'Contract present',
					detail: {
						code: 'invalid_value'
					}
				}]
			};

		}, 500);

		// Act
		await samDetails.visit({ id: 1 })
			.delete()
			.confirmDelete();

		// Assert
		assert.ok(await errorFlashSpy.calledOnce);
	});

});
