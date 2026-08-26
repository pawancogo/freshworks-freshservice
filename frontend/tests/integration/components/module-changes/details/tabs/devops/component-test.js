import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import devops from 'freshservice/tests/pages/components/module-changes/details/tabs/devops';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';


module('Integration | Component | ModuleChange | Tabs | Devops', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function(assert) {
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
			parentModel: { deleted: false },
			showToasterMsg: function() {
				assert.ok('Error msg shown in toaster')
			},
			sinon: getSinonContext()
		})
		this.server.createList('work-item', 1);
	})

	test('Should show the specific list on select of value in filter dropdown', async function(assert) {
		await render(
			hbs`
			<ModuleChanges::Details::Tabs::Devops
				@showToasterMsg={{this.showToasterMsg}}
				@showActionBtn={{true}}
				@parentModel={{this.parentModel}}
			/>
			`
		);

		assert.true(devops.isWorkItemSectionVisible);
		assert.true(devops.isPullREquestSectionVisible);

		await devops.clickFilterTriggerBtn();
		await devops.clickFilterSecondChoice();
		assert.equal(devops.selectedFilterText, this.intl.t("fs.devops.work_items"));
		assert.true(devops.isWorkItemSectionVisible);
		assert.false(devops.isPullREquestSectionVisible);
	})

	//TODO: remove this test case once iframe implementation is removed
	test('Should invoke the cb function to open the sidemodal in iframe on click of add item btn', async function(assert) {
		this.setProperties({
			openModalInIframe: function() {
				assert.ok('cb function called to show the side modal');
			}
		})

		await render(
			hbs`
			<ModuleChanges::Details::Tabs::Devops
				@openModalInIframe={{this.openModalInIframe}}
				@showToasterMsg={{this.showToasterMsg}}
				@showActionBtn={{true}}
				@parentModel={{this.parentModel}}
			/>
			`
		);
		await devops.clickAddNewTriggerBtn();
		await devops.clickAddNewFirstOption();
		assert.expect(1);
	})

	test('Should Dissociate the item on click of dissociate btn on the entity card',  async function(assert) {
		this.sinon.stub(window, 'confirm').returns(true);
		this.setProperties({
			showToasterMsg: (msg, type) => {
				assert.equal(msg, this.intl.t('fs.devops.dissociate_msg'));
				assert.equal(type, 'success')
			}
		})
		await render(
			hbs`
			<ModuleChanges::Details::Tabs::Devops
				@showToasterMsg={{this.showToasterMsg}}
				@showActionBtn={{true}}
				@parentModel={{this.parentModel}}
			/>
			`);

			await devops.clickDissociate();
			assert.expect(2);

			// restores the testem implementation
			window.confirm.restore();
	});

	test('Should throw Something went wrong error while loading work item list in case of error response', async function (assert) {
		this.server.get('/api/_/changes/:id/work-items', {}, 500);

		await render(
			hbs`
			<ModuleChanges::Details::Tabs::Devops
				@showToasterMsg={{this.showToasterMsg}}
				@showActionBtn={{true}}
				@parentModel={{this.parentModel}}
			/>
			`);

			assert.expect(1);

	});

	test('Should throw Something went wrong error while dissociating in case of error response', async function (assert) {
		this.sinon.stub(window, 'confirm').returns(true);
		this.server.post('/api/_/changes/:id/work-items/disassociate', {}, 500);

		await render(
			hbs`
			<ModuleChanges::Details::Tabs::Devops
				@showToasterMsg={{this.showToasterMsg}}
				@showActionBtn={{true}}
				@parentModel={{this.parentModel}}
			/>
			`);

			await devops.clickDissociate();
			assert.expect(1);

			// restores the testem implementation
			window.confirm.restore();
	});
});
