import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { INSIGHT_STATUS_BADGE_TYPE_MAP, INSIGHT_COUNT_TEXT, SAVINGS_TEXT, INSIGHT_CARD_QUERY_PARAMS, INSIGHT_CARD_END_POINT } from 'freshservice/constants/sam/sam-constants';

export default class Cards extends Component {

	@service intl;
	@service router;
	@service currentUser;
	@service currentAccount;

	@tracked insightType = this.args.insight.insight_type;
	@tracked potentialSavings = this.args.insight.potential_savings;
	@tracked isOperational = this.args.tabType === 'operational';
	@tracked isUsage = this.args.tabType === 'usage';

	get badgeClass() {
		return INSIGHT_STATUS_BADGE_TYPE_MAP[this.insightType];
	}

	get badgeText() {
		const insightType = this.insightType === 'no_license' ? 'no_contract' : this.insightType;
		return this.intl.t(`fs.applications.detail.visuals.badge.${insightType}`);
	}

	get manageAssetPermission() {
		return this.currentUser.hasAbility('manage_ci');
	}
    
	get hasContractFeature() {
		return this.currentAccount.hasFeature('contract');
	}

	get viewContractPermission() {
		return this.hasContractFeature && this.currentUser.hasAbility('view_contracts');
	}

	get countText() {
		return this.isOperational? '' : `${this.intl.t(INSIGHT_COUNT_TEXT[this.insightType])} : `;
	}

	get savingsInfo() {
		let savingsInfo = '';

		if(this.isOperational) {
			savingsInfo = this.intl.t('fs.applications.list.operational_info_contract');
		}

		if(this.potentialSavings) {
			savingsInfo = this.intl.t(SAVINGS_TEXT[this.args.insight.billing_cycle], {savings: this.args.currencySymbol + this.potentialSavings});
			!this.viewContractPermission && (savingsInfo = '');
		}

		return savingsInfo;
	}

	@action
	redirectToApplicationWithFilter() {
		let queryParams = INSIGHT_CARD_QUERY_PARAMS[this.insightType];
		let insightType = INSIGHT_CARD_END_POINT[this.insightType];
		if ( this.insightType === 'no_license' && !this.viewContractPermission ) {
		    insightType = INSIGHT_CARD_END_POINT['overview'];
		}
		this.router.transitionTo(insightType, this.args.insight.application_id, { queryParams });
	}
}
