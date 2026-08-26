import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class Details extends Component {

	@service fetch;
	@service router;
	@service intl;

	@tracked compliancesCount = 0;
	@tracked operationalCount = 0;
	@tracked usageCount = 0;

	@action
	updateInsightCount(countArray){
		this.compliancesCount = countArray.compliances_count;
		this.operationalCount = countArray.operational_count;
		this.usageCount = countArray.usage_count;
	}

	@action
	decrementInsightCount(insightType) {
		this[`${insightType}Count`] --;
	}
}
