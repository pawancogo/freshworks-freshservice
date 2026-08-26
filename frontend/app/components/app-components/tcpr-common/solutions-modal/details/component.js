import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { action } from '@ember/object';

export default class AppComponentsTcprCommonSolutionsModalDetailsComponent extends Component {
	@service flashMessages;
	@service intl;
	@service store;

	@tracked solutionData;
	@tracked attachments = A([]);
	@tracked cloudFiles = A([]);

	constructor() {
		super(...arguments);
		this.fetchSolutionDetails.perform();
	}

	get solutionId() {
		return this.args.selectedSolution.id;
	}

	get selectedSolution() {
		return this.args.selectedSolution;
	}

	get isMLSuggestedSolution() {
		return this.selectedSolution.isMLSuggested;
	}

	@task(function * () {
		yield this.store.findRecord('article', this.solutionId, {
			adapterOptions: {
				entityId: this.args.entityId,
				module: this.args.moduleName
			}
		}).then((response) => {
					this.solutionData = response;
					this.attachments = this.solutionData.attachments.toArray();
					this.cloudFiles = this.solutionData.cloudFiles.toArray();
			})
			.catch(() => {
					this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"))
			})
	}).drop() fetchSolutionDetails;

	@action
	handleBack() {
		this.args.handleBack();
	}

	@action
	insertURL(solution) {
		this.args.insertURL(solution, this.isMLSuggestedSolution);
	}

	@action
	insertContent(solution) {
		this.args.insertContent(solution, this.isMLSuggestedSolution);
	}
}
