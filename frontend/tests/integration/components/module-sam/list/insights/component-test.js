import { module, test } from 'qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import sinon from 'sinon';

import samList from 'freshservice/tests/pages/components/module-sam/sam-list';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

// below constants corresponds to the hardcoded response from api
const COMPLIANCE_CARD = {
	insights: [
		{
			application_id: 1,
			application_name: "Google G Suite",
			application_category: "Office Suites Software",
			insight_type: "user_deactivated"
		}
	],
	meta: {
		compliances_count : 1
	}
}

module('Integration | Component | module-sam | list | insights', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		let curUser = {
			privileges: ['manage_ci', 'view_ci']
		};
		stubCurrentUser(curUser);
		stubCurrentAccount({
			features: ['contract'],
			isMultiWorkspaceMode: false,
			subscription: {
				non_asset_plan: false
			}
		});
		const toggleInsightModalSpy = sinon.spy(() => {
			this.set('showInsightModal', true);
		});
		this.setProperties({
			iconClass: "",
			buttonTextKey: "fs.applications.insights",
			toggleInsightModalSpy,
			showInsightModal: false,
		});
	});

	test('it renders the three tabs under insights and operational tab is active by default', async function (assert) {
		// Act
		await render(hbs `<ModuleSam::List::Insights
		@showInsightModal={{this.showInsightModal}}
		@toggleInsightModal={{this.toggleInsightModalSpy}}
		 @iconClass={{this.iconClass}} @buttonTextKey={{this.buttonTextKey}} />`);

		await samList.triggerInsights();

		assert.true(this.toggleInsightModalSpy.calledOnce);

		assert.equal(samList.tabs.length, 3, "Three tabs are present as expected");
		assert.ok(samList.isOperationalTabActive, "Operational tab is active as expected");
	});

	test('it renders the clicked tab', async function (assert) {
		await render(hbs `<ModuleSam::List::Insights
			@showInsightModal={{this.showInsightModal}}
		@toggleInsightModal={{this.toggleInsightModalSpy}}
		 @iconClass={{this.iconClass}} @buttonTextKey={{this.buttonTextKey}}
		/>`);

		await samList.triggerInsights();
		await samList.clickCompliancesTab();
		assert.ok(samList.isCompliancesTabActive, "Compliances tab is active as expected");

		await samList.clickUsageTab();
		assert.ok(samList.isUsageTabActive, "Usage tab is active as expected");
	});

	test('it renders proper provided data in the cards', async function (assert) {
		await render(hbs `<ModuleSam::List::Insights
		@showInsightModal={{this.showInsightModal}}
		@toggleInsightModal={{this.toggleInsightModalSpy}}
		 @iconClass={{this.iconClass}} @buttonTextKey={{this.buttonTextKey}}
		/>`);
		await samList.triggerInsights();

		this.server.get('/api/_/application_insights', () => {
			return COMPLIANCE_CARD;
		})
		await samList.clickCompliancesTab();
		assert.equal(samList.insightTabCard.softwareName, COMPLIANCE_CARD.insights[0].application_name);
		assert.equal(samList.insightTabCard.softwareCategory, COMPLIANCE_CARD.insights[0].application_category)
	});

	test('it should render empty state when no insights is present for the tabs', async function (assert) {
		await render(hbs `<ModuleSam::List::Insights
		@showInsightModal={{this.showInsightModal}}
		@toggleInsightModal={{this.toggleInsightModalSpy}}
		 @iconClass={{this.iconClass}} @buttonTextKey={{this.buttonTextKey}}
		/>`);

		// mocking insights tab api to return zero insights
		this.server.get('/api/_/application_insights', () => {
			return {
				insights: [],
				meta: {
					operational_count: 0,
					compliances_count: 0,
					usage_count: 0
				}
			}
		})

		await samList.triggerInsights();
		assert.ok(samList.isOperationalInsightEmptyStateVisible);

		await samList.clickCompliancesTab();
		assert.ok(samList.isCompliancesInsightEmptyStateVisible);

		await samList.clickUsageTab();
		assert.ok(samList.isUsageInsightEmptyStateVisible);

	});

	test('it should show dismiss button only for insights in usage tab', async function (assert) {
		await render(hbs `<ModuleSam::List::Insights
		@showInsightModal={{this.showInsightModal}}
		@toggleInsightModal={{this.toggleInsightModalSpy}}
		 @iconClass={{this.iconClass}} @buttonTextKey={{this.buttonTextKey}}
		/>`);

		await samList.triggerInsights();
		await samList.clickCompliancesTab();
		assert.notOk(samList.isDismissPresent, "No dismiss button for compliance insights as expected");

		await samList.clickUsageTab();
		assert.ok(samList.isDismissPresent, "Dismiss button present for usage insights as expected");
	});

	test('it should hide the insight and update the tab count on click of dismiss buton', async function (assert) {
		await render(hbs `<ModuleSam::List::Insights
		@showInsightModal={{this.showInsightModal}}
		@toggleInsightModal={{this.toggleInsightModalSpy}}
		 @iconClass={{this.iconClass}} @buttonTextKey={{this.buttonTextKey}}
		/>`);

		await samList.triggerInsights();
		await samList.clickUsageTab();

		assert.ok(samList.isCardPresent, "Card present before clicking dismiss");
		assert.equal(samList.activeTabCount, '1', "Count on the header to show 1 before clicking dismiss");

		await samList.dismissInsight();
		assert.notOk(samList.isCardPresent, "Card hidden after clicking dismiss");
		assert.equal(samList.activeTabCount, '0', "Count on the header to decrement by 1 after clicking dismiss");
	});

});
