import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import FreddyConfigState from 'freshservice/Class/freddy/config-state';
import moment from 'moment';
import { shouldHighlightStsSubConfig } from 'freshservice/utils/freddy-configs/sts-consent-checks';

export default class FreddyConfigsSubConfigComponent extends FreddyConfigState {
	@service router;
	@service('freddy-configs-data') freddyConfigsData;

	configOptions = this.args.configOptions;
	@tracked isModalConfigUpdated = false;
	@tracked isHighlighted = false;
	highlightTimer = null;

	get stsProcessingDate() {
		const processingDate = this.freddyConfigsData.apiData?.sts_enablement_time;
		if (!processingDate) {
			return '';
		}
		return moment(processingDate).format('Do MMM, YYYY');
	}
	get renderComponent(){
		if(!this.configOptions || !this.configOptions.renderComponentPath){
			return false;
		}

		return !(this.configOptions.hideWhenDeactivated && this.isDeactivated);
	}
	@action
	updateModalConfig(value){
		this.isModalConfigUpdated = value;
	}

	@action
	handleScroll(element) {
		if (shouldHighlightStsSubConfig(this.args.configName, this.router.currentRoute, this.currentAccount)) {
			element.scrollIntoView({
				behavior: 'smooth',
				block: 'center'
			});
		}
	}


	@action
	triggerHighlight() {
		if (shouldHighlightStsSubConfig(this.args.configName, this.router.currentRoute, this.currentAccount)) {
			this.isHighlighted = true;
		}
		
	}

	willDestroy() {
		super.willDestroy(...arguments);
		clearTimeout(this.highlightTimer);
	}
}