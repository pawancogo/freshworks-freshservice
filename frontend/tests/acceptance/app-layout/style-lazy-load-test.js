import { module, skip } from 'qunit';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import samList from 'freshservice/tests/pages/components/module-sam/sam-list';
import solutions from 'freshservice/tests/pages/components/module-solutions/common';
import lazyLoad from 'freshservice/tests/pages/components/app-layout/style-lazy-load';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

const RTL_USER = {
	language: "ar",
	privileges: ['view_solutions']
}

module('Acceptance | app-layout | style-lazy-load', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(PLAY_GOD_USER);
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false,
			subscription: {
				non_asset_plan: false
			}
		});
	});

	skip('Style sheet for a particular module should be loaded only after we visit that module', async function (assert) {
		await solutions.allArticles.visitPage();

		assert.ok(lazyLoad.solutionsLtrLoaded, 'soluitons style sheet loaded');
		assert.notOk(lazyLoad.samLtrLoaded, 'sam style sheet not loaded yet');

		await samList.visit();

		assert.ok(lazyLoad.samLtrLoaded, 'sam style sheet loaded');
	});

	skip('Style sheet should be loaded depending on LTR/RTL considerations', async function (assert) {
		stubCurrentUser(RTL_USER);

		await solutions.allArticles.visitPage();

		assert.ok(lazyLoad.solutionsRtlLoaded, 'RTL style sheet loaded');
		assert.notOk(lazyLoad.solutionsLtrLoaded, 'LTR style sheet removed');

		// clearing out rtl css from header
		lazyLoad.clearRtlStyles();
	});

	skip('Style sheet should not be duplicated on visiting a page twice', async function (assert) {

		await solutions.allArticles.visitPage();

		await samList.visit();

		await solutions.allArticles.visitPage();

		assert.equal(lazyLoad.solutionsLtrStyles.length, 1, 'No duplicate style sheets');
	});

});
