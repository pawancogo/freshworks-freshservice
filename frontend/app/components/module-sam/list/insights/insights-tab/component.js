import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { htmlSafe } from '@ember/template';
import { INSIGHT_EMPTY_STATE } from 'freshservice/constants/sam/sam-constants';


export default class InsightsTab extends Component {
    @service fetch;
    @service intl;

    @tracked insightData = null;
    @tracked tabType = this.args.tabType;
    @tracked currencySymbol = null;

    constructor(){
        super(...arguments);
        this.fetch.request('application_insights?type='+this.tabType)
			.then((data) => {
                this.insightData = data.insights;
                this.currencySymbol = data.meta.currency_symbol;
                if(this.args.updateInsightCount) this.args.updateInsightCount(data.meta);
			});
    }

    get emptyStateImage() {
        return INSIGHT_EMPTY_STATE[this.tabType];
    }
    
    get emptyStateText(){
        return htmlSafe(this.intl.t(`fs.applications.list.insights_empty_state.${this.tabType}`));
    }

    @(task(function* (insight) {

		let payload = {
            application_insight: {
                reviewed: true,
                usage_type: insight.insight_type
            }
        }
      
        let options = {
            method: 'put',
            body: payload
        };
    
        let url = `application_insights/${insight.application_id}`;

        yield this.fetch.request(url, options)
            .then(() => {
    
                this.insightData = this.insightData.filter(function(value){ 
                    return value !== insight;
                });
        
                this.args.decrementInsightCount(this.tabType);
            })

	}).drop()) dismissInsightTask;

    @action
	dismissInsight(insight, event) {
        event.stopPropagation();

        this.dismissInsightTask.perform(insight);
	}
}