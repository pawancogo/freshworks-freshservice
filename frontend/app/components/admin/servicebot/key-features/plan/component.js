import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { capitalize } from '@ember/string';

export default class KeyFeaturesPlanComponent extends Component {
	@service currentAccount;
	@service intl;

	virtualAgent = capitalize(this.intl.t(`fs.servicebot.${this.currentAccount.hasTempFeature('mee_legacy_va_migrate') ? 'freddy_ai_agent' :'virtual_agent'}`));
	featureInfoPrefix;

	get plan(){
		return this.args.plan;
	}

	get isSubscribedPlan(){
		return this.plan === this.args.subscribedPlan;
	}

	get featuresListClass(){
		return this.isSubscribedPlan ? 'features-list subscribed-plan-features' : 'features-list'
	}

	get planFeatures(){
		const features =  this.isSubscribedPlan ? [...this.planCumulativeFeatureMapping[this.plan]] :
		this.planDistinctFeatureMapping[this.plan];

		if(this.currentAccount.hasTempFeature('mee_legacy_va_migrate')) {
			const index = features.indexOf('virtual_agent');
			features[index] = 'freddy_ai_agent';
		}

		//remove survey feature if csat_survey_serv flag is not enabled
		if (!this.currentAccount?.hasTempFeature?.('csat_survey_serv')) {
			const index = features.indexOf('surveys');
			// earlier it is index && features.splice(index, 1). If index is -1, it still removes the features
			index > -1 && features.splice(index, 1);
		}

		return features;
	}

	get appConstants(){
		return this.args.appConstants;
	}

	constructor(){
		super(...arguments);
		/**
		 * As the layout and most of the ui are similar for apps like slack or msteams we are using @appConstants argument to generalize it.
		 * On building for slack or any similar app, set the below variables based on the @appConstants argument.
		 */
		this.planCumulativeFeatureMapping = this.appConstants.planCumulativeFeatureMapping;
		this.planDistinctFeatureMapping = this.appConstants.planDistinctFeatureMapping;
		this.modulePrefix = this.appConstants.modulePrefix;
	}
}
