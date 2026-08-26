import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import devops from 'freshservice/tests/pages/components/module-changes/details/tabs/devops';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

module('Integration | Component | Module Change | Devops | View More', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function(assert) {
		const STUB_ACCOUNT = {
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			temp_features: ['devops_platform']
		};
		stubCurrentAccount(STUB_ACCOUNT);
		stubCurrentUser(PLAY_GOD_USER);
		
		/* eslint-disable */
		let router = this.owner.lookup("router:main");
		router.currentRoute = {
			queryParams: {
				changeId: '1',
				iframe: 'true'
			}
		}
		this.setProperties({
			entityType: 'work-item',
			showToasterMsg: function() {
				assert.ok("cb is called");
			},
			closeModal: function() {
				assert.ok('Close cb is called')
			}
		})
		this.server.createList('work-item', 1);
	})

	test('Should show the confirm popup on click dissociate btn and dissociate on click of proceed', async function(assert) {
		assert.expect(5);
		this.setProperties({
			showToasterMsg: (msg, type) => {
				assert.equal(msg, this.intl.t('fs.devops.dissociate_msg'));
				assert.equal(type, 'success')
			}
		})

		await render(
			hbs`
					<ModuleChanges::Details::Tabs::Devops::ViewMoreList
							@entityType={{this.entityType}}
							@showToasterMsg={{this.showToasterMsg}}
							@showModal={{true}}
							@closeModal={{this.closeModal}}
		/>
			`);

			await devops.clickDissociate();
			assert.true(devops.isdissciationPopupVisible, "Dissociate confirmation popup is visible");

			await devops.clickCancelInDissociatePopup();
			assert.false(devops.isdissciationPopupVisible, "Dissociate confirmation popup is not visible")

			await devops.clickDissociate();
			await devops.clickConfirmInDissociatePopup();
	});

	test('Should throw Something went wrong error while loading work item list in case of error response', async function (assert) {
		assert.expect(2);
		this.server.post('/api/_/changes/:id/work-items/disassociate', {}, 500);

		this.setProperties({
			showToasterMsg: (msg, type) => {
				assert.equal(msg, this.intl.t('fs.errors.something_went_wrong'));
				assert.equal(type, 'error')
			}
		})

		await render(
			hbs`
					<ModuleChanges::Details::Tabs::Devops::ViewMoreList
							@entityType={{this.entityType}}
							@showToasterMsg={{this.showToasterMsg}}
							@showModal={{true}}
							@closeModal={{this.closeModal}}
					/>
			`);

			await devops.clickDissociate();
			await devops.clickConfirmInDissociatePopup();
	});
});
