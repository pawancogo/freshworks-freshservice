import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { DEFAULT_CARD_FILTER, SAM_DASHBOARD_CARDS} from 'freshservice/constants/sam/list-filter';
import { jsonStringify } from 'freshservice/utils/common';
import { DISCOVERED, IN_REVIEW, POTENTIAL_SAVINGS, CURRENT_SPEND } from 'freshservice/constants/sam/sam-constants';
import { camelize } from '@ember/string';
import { computed } from '@ember/object';

export default class DashboardCards extends Component {

	@service intl;
	@service router;
	@service fetch;
	@service flashMessages;
	@service currentUser;
	@service currentAccount;

	samDashboardCardsConstant = SAM_DASHBOARD_CARDS;

	//Setting active tab to discovered
	@tracked activeTab= DISCOVERED;
  @tracked showBanner= true;

	constructor() {
		super(...arguments);
		let filter = this.router.currentRoute.queryParams.filter || '';
		if (filter.includes('value') && this.args.isDiscoveredView){
			this.activeTab = JSON.parse(filter)[0].value;
		}else{
			this.activeTab =  DISCOVERED;
		}
  }

	@computed('args.meta')
	get meta (){
		let meta = {};
		if (this.args.meta) {
			// eslint-disable-next-line
			for (const key in this.args.meta) {
				meta[camelize(key)] = this.args.meta[key];
			}
			meta.potentialSavings = this.args.meta.potential_savings ? `${this.currentAccount.currencySymbol}${this.args.meta.potential_savings}` : 0;
			meta.currentSpend = this.args.meta.current_spend ? `${this.currentAccount.currencySymbol}${this.args.meta.current_spend}` : 0;
		}
		return meta;
	}

	get samDashboardCards(){
		if(this.args.isDiscoveredView){
			return this.samDashboardCardsConstant.filter(card => !card.showInList);
		}else{
			let currentSpend = this.meta.currentSpend;
			if(currentSpend && this.args.isShowSpendCards && this.hasProductDirectoryIntegration){
				return this.samDashboardCardsConstant.filter(card => !card.showInDiscovered);
			}else {
				//If current spend is 0 we are filtering out current spend card and potential savings card from list view.
				return this.samDashboardCardsConstant.filter(card => (!card.showInDiscovered && (card.name!= CURRENT_SPEND && card.name!= POTENTIAL_SAVINGS)));
			}
		}
	}

	get hasProductDirectoryIntegration() {
		return this.currentAccount.hasAnyFeature('saas_app_management', 'saas_app_management_trial');
	}

	get showRecognizedBanner(){
		return this.args.meta && this.meta.count && this.meta.discoveredWithPublisher && this.showBanner;
	}
	@action
	applyCardFilter(type) {
		let tempFilter= DEFAULT_CARD_FILTER, filter;
		this.activeTab = type;
		tempFilter.value = type;
		filter = jsonStringify([tempFilter]);
		this.args.dashboardCardFilter(filter, this.activeTab);
	}

	@action
	moveToReivew() {
		let errorMsg = '';
		let options = {
			method: 'POST',
			body: {
				'discovered_with_publisher': this.meta.discoveredWithPublisher
			}
		};
		let url = `applications/move-discovered-apps-to-in-review`;
		this.fetch.request(url, options)
			.then(() => {
				this.flashMessages.success(this.intl.t('fs.applications.list.move_to_review_msg',{'count':this.meta.discoveredWithPublisher}));
				this.applyCardFilter(IN_REVIEW);
				this.showBanner = false;
			}).catch(() => {
				errorMsg = this.intl.t('fs.errors.something_went_wrong');
				this.flashMessages.danger(errorMsg);
			});
	}

	@action
	allowClick(cardStatus){
		return (!this.args.isDiscoveredView && cardStatus == DISCOVERED) || (this.args.isDiscoveredView);
	}
}
