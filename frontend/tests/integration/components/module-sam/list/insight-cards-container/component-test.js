import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import insightCardsContainer
	from 'freshservice/tests/pages/components/module-sam/new-insights-cards-container';
import { DISCOVERED } from 'freshservice/constants/sam/sam-constants';
import { jsonStringify } from 'freshservice/utils/common';
import { DEFAULT_CARD_FILTER } from 'freshservice/constants/sam/list-filter';

module('Integration | Component | module-sam/list/insight-cards-container',
		function(hooks) {
			setupRenderingTest(hooks);
			setupMirage(hooks);
			setupTranslations(hooks);

			test('it renders container component that exposes insight data',
					async function(assert) {
						const toggleInsightModal = sinon.spy();
						const dashboardCardFilter = sinon.spy();
						this.setProperties({
							toggleInsightModal,
							dashboardCardFilter,
							viewContractPermission: true,
							hasProductDirectoryIntegration: true,
							isSaasManagementDisabled: true,
							meta: {
								discovered: 1,
								managed: 1,
								in_review: 1,
								current_spend: 100,
								potential_savings: 10,
							},
						});

						await render(hbs`<ModuleSam::List::InsightCardsContainer
				@toggleInsightModal={{this.toggleInsightModal}}
				@dashboardCardFilter={{this.dashboardCardFilter}}
				@viewContractPermission={{this.viewContractPermission}}
				@hasProductDirectoryIntegration={{this.hasProductDirectoryIntegration}}
				@meta={{this.meta}}
				as |icc|
			>
			<UiComponents::SimpleCarousel
				@carouselSize={{icc.cardsMeta.carouselSize.discoveryStatus}}
				@carouselTimeInS={{30}}
				as |sc|
			>
				<AppComponents::OverviewListDisplayWidget
					@iconKey="software"
					@customClass="discoveryStatus"
					@isDisabled={{false}}
					@heading={{t "fs.applications.new_insights.discovery_overview"}}
					@handleCardTabButtonClicked={{sc.setCurrentTab}}
					@currentSelected={{sc.currentTab}}
					@carouselSize={{icc.cardsMeta.carouselSize.discoveryStatus}}
					@linkText={{t "fs.applications.new_insights.classify_software"}}
					@handleFooterButtonClicked={{action (fn icc.handleFooterButtonClicked "discoveryStatus")}}
					@isLoading={{icc.getDiscoverStatusInfo.isRunning}}
				>
					{{#each icc.discoveryStatus as |status|}}
						<ModuleSam::List::InsightCardsContainer::DiscoveryStatus
						@key={{status.key}}
						@value={{status.value}}
						@tooltipText={{status.tooltipText}}
						/>
					{{/each}}
				</AppComponents::OverviewListDisplayWidget>
      </UiComponents::SimpleCarousel>
      <UiComponents::SimpleCarousel
				@carouselSize={{icc.cardsMeta.carouselSize.syncOverview}}
				@carouselTimeInS={{30}}
				as |sc|
			>
				<AppComponents::OverviewListDisplayWidget
							@heading={{t "fs.applications.new_insights.sync_status"}}
							@iconKey="software-sync"
							@handleCardTabButtonClicked={{sc.setCurrentTab}}
							@currentSelected={{sc.currentTab}}
							@isDisabled={{this.isSaasManagementDisabled}}
							@hoverMessage={{t "fs.applications.new_insights.hover_element_message"}}
							@carouselSize={{icc.cardsMeta.carouselSize.syncOverview}}
							@linkText={{t "fs.applications.new_insights.view_detailed_status"}}
							@isLoading={{icc.getSyncOverview.isRunning}}
							@handleFooterButtonClicked={{action (fn icc.handleFooterButtonClicked "syncOverview")}}
							>
								{{#each (slice icc.syncOverviewResults
									(get icc.cardsMeta.showMapping.syncOverview sc.currentTab)) as |tab|}}
										<ModuleSam::List::InsightCardsContainer::SyncOverviewBody
										@iconKey={{tab.icon}}
										@status={{tab.status}}
										@totalIntegrations={{tab.totalIntegrations}}
										@images={{tab.images}}
										/>
								{{/each}}
				</AppComponents::OverviewListDisplayWidget>
			</UiComponents::SimpleCarousel>
      <UiComponents::SimpleCarousel
				@carouselSize={{icc.cardsMeta.carouselSize.savingsTab}}
				@carouselTimeInS={{30}}
				as |sc|
			>
				<AppComponents::OverviewListDisplayWidget
						@iconKey="dollar"
						@heading={{t
						(if (eq sc.currentTab 0) "fs.applications.list.potential_savings" "fs.applications.list.current_spend")}}
						@handleCardTabButtonClicked={{sc.setCurrentTab}}
						@currentSelected={{sc.currentTab}}
						@carouselSize={{icc.cardsMeta.carouselSize.savingsTab}}
						@isDisabled={{false}}
						@linkText={{t "fs.applications.new_insights.optimise_spend"}}
						@isLoading={{icc.getSpendsInfo.isRunning}}
						@handleFooterButtonClicked={{action (fn icc.handleFooterButtonClicked "savingsTab")}}
						>
						{{#each icc.savingsTabResults as |tab|}}
							<ModuleSam::List::InsightCardsContainer::SavingsBody
								@spendingDelta={{tab.spendingDelta}}
								@isNegative={{tab.isNegative}}
								@percentChanged={{tab.inPercent}}
								@againstSpend={{tab.againstSpendOf}}
								@showPercentDelta={{tab.showPercentDelta}}
							/>
						{{/each}}
				</AppComponents::OverviewListDisplayWidget>
      </UiComponents::SimpleCarousel>
			</ModuleSam::List::InsightCardsContainer>`);

						assert.equal(insightCardsContainer.cards.objectAt(0).heading,
								this.intl.t('fs.applications.new_insights.discovery_overview'));
						assert.equal(insightCardsContainer.cards.objectAt(0).footerText,
								this.intl.t('fs.applications.new_insights.classify_software'));
						assert.true(insightCardsContainer.cards.objectAt(0).
								carouselCollection.
								objectAt(0).hasSelected);
						await insightCardsContainer.cards.objectAt(0).
								carouselCollection.
								objectAt(1).
								click();
						assert.true(insightCardsContainer.cards.objectAt(0).
								carouselCollection.
								objectAt(1).hasSelected);

						await insightCardsContainer.cards.objectAt(0).footerClick();
						assert.true(this.dashboardCardFilter.calledWith(
								jsonStringify([DEFAULT_CARD_FILTER]), DISCOVERED));

						assert.equal(insightCardsContainer.cards.objectAt(2).heading,
								this.intl.t('fs.applications.list.potential_savings'));
						assert.equal(insightCardsContainer.cards.objectAt(2).footerText,
								this.intl.t('fs.applications.new_insights.optimise_spend'));
						assert.true(insightCardsContainer.cards.objectAt(2).
								carouselCollection.
								objectAt(0).hasSelected);

						await insightCardsContainer.cards.objectAt(2).
								carouselCollection.
								objectAt(1).
								click();
						assert.equal(insightCardsContainer.cards.objectAt(2).heading,
								this.intl.t('fs.applications.list.current_spend'));
						assert.true(insightCardsContainer.cards.objectAt(2).
								carouselCollection.
								objectAt(1).hasSelected);

						await insightCardsContainer.cards.objectAt(2).footerClick();
						assert.true(this.toggleInsightModal.calledOnce);

						assert.equal(insightCardsContainer.cards.objectAt(1).heading,
								this.intl.t('fs.applications.new_insights.sync_status'));
						assert.equal(insightCardsContainer.cards.objectAt(1).footerText,
								this.intl.t(
										'fs.applications.new_insights.view_detailed_status'));
						assert.true(insightCardsContainer.cards.objectAt(1).
								carouselCollection.
								objectAt(0).hasSelected);
						assert.equal(insightCardsContainer.syncOverview.label,
								this.intl.t('fs.common.in-progress'));
						assert.equal(insightCardsContainer.syncOverview.leftOver,
								't:fs.applications.new_insights.remaining_integrations:("remaining":91)');
						assert.equal(insightCardsContainer.syncOverview.images.length, 3);

						await insightCardsContainer.cards.objectAt(1).
								carouselCollection.
								objectAt(1).
								click();
						assert.equal(insightCardsContainer.syncOverview.label,
								`Warning_Icon15x-2 ${this.intl.t('fs.common.unsuccessful')}`);
						assert.equal(insightCardsContainer.syncOverview.leftOver,
								't:fs.applications.new_insights.remaining_integrations:("remaining":29)');
						assert.equal(insightCardsContainer.syncOverview.images.length, 3);
					});
		});
