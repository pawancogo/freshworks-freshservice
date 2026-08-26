import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { ENTITY_TYPES } from 'freshservice/constants/devops'
import entityList from 'freshservice/tests/pages/components/module-changes/details/tabs/view-more-list/entity-list';


module('Integration | Component | Module Change | Devops | View More | Entity List', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function(assert) {
		let router = this.owner.lookup("router:main");
		router.currentRoute = {
			queryParams: {
				changeId: '1',
				iframe: 'true'
			}
		}
		this.setProperties({
			entity: ENTITY_TYPES[0],
			showToasterMsg: function() {
				assert.ok("cb is called");
			},
			onDissociateBtnClick: function() {}
		})
		this.server.createList('work-item', 35);
	})

	test('Should show another set of data on click of next page', async function(assert) {
		const perPage = 30;
		const workItems = this.server.db.workItems;

		this.setProperties({
			perPage
		})

		await render(
			hbs`
			<ModuleChanges::Details::Tabs::Devops::ViewMoreList::EntityList
					@entity={{this.entity}}
					@showToasterMsg={{this.showToasterMsg}}
					@perPage={{this.perPage}}
					@onDissociateBtnClick={{this.onDissociateBtnClick}}
			 />
			`);
			assert.equal(entityList.listCardCount, 30, "Showing 30 items in 1st page");

			await entityList.clickNextBtn();

			assert.equal(entityList.listCardCount, 5, "Showing remaining 5 items in next page");

	})

	test('Show call cb function to show the error toaster msg when API fails', async function(assert) {
		this.server.get('/api/_/changes/:id/work-items', {}, 500);
		await render(
			hbs`
			<ModuleChanges::Details::Tabs::Devops::ViewMoreList::EntityList
					@entity={{this.entity}}
					@showToasterMsg={{this.showToasterMsg}}
					@onDissociateBtnClick={{this.onDissociateBtnClick}}
			 />
			`);

			assert.expect(1, "toaster msg cb function assertion expected");
	})
});
