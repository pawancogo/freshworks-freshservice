import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from "ember-concurrency";

export default class ModuleSolutionsInsightsArticlesComponent extends Component {

	@service solutions;
	@service store;
    @service router;
	@tracked model = null;
	@tracked params = {};

	constructor() {
		super(...arguments);
		this.params = {
			page: 1,
			filter: 'insights'
		};
		if(this.solutions.hasMultiLingual && this.args.modelParams.language && this.args.modelParams.language != this.solutions.defaultLang) {
			this.params.language = this.args.modelParams.language;
		}
		this.fetchModelContent.perform();
    }

    // Get articles to be reviewed
	@(task(function* () {
		yield this.store.query('article', this.params)
			.then((model) => {
				this.model = model;
			}).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			});
	}).restartable()) fetchModelContent;
    
    @action
    onPageChange(page){
		this.params = {
			page: page,
			filter: 'insights'
		};
		this.fetchModelContent.perform();

    }
	
	@action
	onLangChange(language){
		if(this.args.modelParams.language != this.solutions.defaultLang){
			this.params.language = language;
		}else{
			delete this.params.language;
		}
		this.fetchModelContent.perform();
	}
}
