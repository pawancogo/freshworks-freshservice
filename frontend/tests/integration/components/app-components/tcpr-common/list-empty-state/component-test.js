import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import DOM from 'freshservice/tests/pages/components/app-components/tcpr-common/list-empty-state';

module('Integration | Component | app-components/tcpr-common/list-empty-state', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	const TEST_ACCOUNT = {
		temp_features: []
	};

	hooks.beforeEach(async function() {
		stubCurrentAccount(TEST_ACCOUNT);
	});

	let renderListEmptyStateComponent = async () => {
		await render(hbs `
		<AppComponents::TcprCommon::ListEmptyState
      @moduleConfig	=	{{this.moduleConfig}}
      @selectedView	=	{{this.selectedView}}
      @goToView			= {{this.goToView}}
    />
		`)
	}

	// 1.
	test('Empty state check for when the view is "New and my open"', async function (assert) {
		
		this.setProperties({
			selectedView: { id: 'my_open' },
			goToView: () => {},
			moduleConfig: {
				module: 'problem',
				modulePlural: 'problems',
				allEntityView: 'all',
				newAndMyOpenEntityView: 'my_open',
				linkParams: { per_page: 30, page: 1 },
				viewRoute: 'problems.view.show',
			}
		});

		await renderListEmptyStateComponent();

		const expectedEmptyState = {
			emptyStateMsg: this.intl.t('fs.tcpr_common.list.default.no_results_in_view'),
			allEntitiesText: this.intl.t('fs.problems.list.all_entities'),
			allEntitiesLink: '/a/problems/view/all'
		};

		assert.equal(DOM.emptyState.msg, expectedEmptyState.emptyStateMsg, `Empty state text '(${expectedEmptyState.emptyStateMsg})' appears as expected`);
		assert.equal(DOM.emptyState.allEntitiesText, expectedEmptyState.allEntitiesText, `Empty state link text '(${expectedEmptyState.allEntitiesText})' appears as expected`);
	});

	// 2.
	test('Empty state check for when the view is "All Entities"', async function (assert) {
		
		this.setProperties({
			selectedView: { id: 'all' },
			goToView: () => {},
			moduleConfig: {
				module: 'problem',
				modulePlural: 'problems',
				allEntityView: 'all',
				newAndMyOpenEntityView: 'my_open',
				newEntityTranslationKey: "fs.problems.new_problem",
				newEntityEmberFeature: "ember_problem",
				newEntityEmberRoute: 'problems.new',
				legacyNewPageUrl: `/itil/problems/new`,
			}
		});

		await renderListEmptyStateComponent();

		const expectedEmptyState = {
			emptyStateMsg: this.intl.t('fs.problems.list.default.all_entity_empty_msg'),
			newEntityText: this.intl.t(this.moduleConfig.newEntityTranslationKey),
			newEntityLink: '/a/problems/new'
		};

		assert.equal(DOM.emptyState.msg, expectedEmptyState.emptyStateMsg, `Empty state text '(${expectedEmptyState.emptyStateMsg})' appears as expected`);
		assert.equal(DOM.emptyState.newEntityText, expectedEmptyState.newEntityText, `Empty state link text '(${expectedEmptyState.newEntityText})' appears as expected`);
	});

	// 3.
	test('Empty state check for when the view is neither "all" nor "new and my open" ', async function (assert) {
		
		this.setProperties({
			selectedView: { id: 'closed' },
			goToView: () => {},
			moduleConfig: {
				module: 'problem',
				modulePlural: 'problems',
				allEntityView: 'all',
				newAndMyOpenEntityView: 'my_open',
				linkParams: { per_page: undefined, page: undefined, order_by: undefined, order_type: undefined, query_hash: undefined, default_query: undefined },
				viewRoute: 'problems.view.show',
			}
		});

		await renderListEmptyStateComponent();

		const expectedEmptyState = {
			emptyStateMsg: this.intl.t('fs.tcpr_common.list.default.no_results_in_view'),
			allLinkText: this.intl.t('fs.problems.list.all_entities'),
			newLinkText: this.intl.t('fs.problems.list.new_open_entities'),
			allEntitiesLink: '/a/problems/view/all',
		};

		assert.equal(DOM.emptyState.msg, expectedEmptyState.emptyStateMsg, `Empty state text '(${expectedEmptyState.emptyStateMsg})' appears as expected`);
		assert.equal(DOM.emptyState.allEntitiesText, expectedEmptyState.allLinkText, `Empty state link text '(${expectedEmptyState.allLinkText})' appears as expected`);
		assert.equal(DOM.emptyState.newOpenText, expectedEmptyState.newLinkText, `Empty state link text '(${expectedEmptyState.newLinkText})' appears as expected`);
	});

});
