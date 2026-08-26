import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { storageFor } from 'ember-local-storage';
import { jsonStringify, safeJsonParse  } from 'freshservice/utils/common';
import { KNOWLEDGE_INSIGHTS_ENDPOINT } from 'freshservice/constants/knowledge-insights';

export default class Notification extends Component {
	@service fetch;
	@service intl;
	@service flashMessages;
	@service currentAccount;
	@service currentUser
	@service router;

	@storageFor('solutions/insights-notifications') insightslocalStorage;

	@tracked insightsCount = 0;
	@tracked isVisible;

	hasKbaseAccess = (this.currentAccount.kbaseInsightsTempFlagEnabled ? this.currentAccount.kbaseInsightsPageVisible : this.currentAccount.hasFeature('kbase_insights_onboard') && this.currentAccount.hasFeature('kbase_insights'))
	hasPublishSolutionsAccess = this.currentUser.hasAbility('publish_solution');
	isAllArticlesPage = this.router.currentRouteName === 'solutions.index.all_articles'
	
	@task(function* () {
		const url = `${KNOWLEDGE_INSIGHTS_ENDPOINT}/suggested?page=1`;
		yield this.fetch
			.request(url)
			.then((response) => {
				this.insightsCount = response.meta_information.total_items;
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
				this.isVisible = false;
			});
	}).drop() fetchUnassignedCues;

	get showBanner() {
		return this.isVisible && !this.fetchUnassignedCues.isRunning && this.hasKbaseAccess && this.insightsCount && this.isAllArticlesPage;
	}

	constructor() {
		super(...arguments);
		const storedValue = this.insightslocalStorage.get('isVisible');
		this.isVisible = (!storedValue ? true : safeJsonParse(storedValue));
		if (this.hasKbaseAccess && this.hasPublishSolutionsAccess && this.isVisible && this.isAllArticlesPage) {
			this.fetchUnassignedCues.perform();
		}
	}

	@action
	close() {
		this.isVisible = false;
		this.insightslocalStorage.set('isVisible', jsonStringify(this.isVisible));
	}
}	
