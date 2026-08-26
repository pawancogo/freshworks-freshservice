import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';

export default class ModuleSolutionsCloneLocationModalComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service router;
	@service flashMessages;

	clonedArticleModel;

	constructor() {
		super(...arguments);
		this.clonedArticleModel = this.cloneModel();
	}

	get categoryList() {
    return this.store.peekAll('category');
	}

	get isBulkClone() {
		return this.args.isBulkClone;
	}

	get includeTranslated() {
		return this.args.includeTranslated;
	}

	get articleIds() {
		return this.isBulkClone
			? this.args.selectedArticles.map(article => parseInt(article.id))
			: [parseInt(this.args.model.id)];
	}

	cloneModel() {
		const { model } = this.args;

		return {
			categoryId: model?.categoryId ?? null,
			folderId: model?.folderId ?? null,
			parentId: model?.parentId ?? null,
			constructor: { modelName: 'article' }
		};
	}

	@action
	handleError(error) {
		console.log('error', error);
		const errorCode = error?.errors?.[0]?.code;
		if (errorCode === 'access_denied') {
			this.flashMessages.warning(this.intl.t('fs.solutions.folder.no_access'));
			return;
		}
		this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		return null;
	}

	@(task(function* () {
		//Make clone api and redirect to the selected location
		return yield this.fetch.request('solutions/articles/clone', {
			method: 'POST',
			body: {
				ids: this.articleIds,
				destination_folder_id: parseInt(this.clonedArticleModel.folderId),
				include_translated: this.includeTranslated
			}
		}).catch(this.handleError);

	}).drop()) cloneArticles;

	@action
	async onSubmitCloneLocation(){

		if(!this.clonedArticleModel.folderId){
			this.args.toggleCloneLocationModal();
			this.flashMessages.danger(this.intl.t('fs.solutions.folder.location_error_msg'));
			return;
		}


		//Make clone api and redirect to the selected location
		const response = await this.cloneArticles.perform();

		//checking response equal to '' as backend responds with 204 status code with empty response when clone is successful
		if(response===''){
			this.router.transitionTo('solutions.index.categories.folders',this.clonedArticleModel.categoryId, this.clonedArticleModel.folderId);
			this.flashMessages.info(this.intl.t('fs.solutions.clone.clone_success_msg'));
		}

		this.args.toggleCloneLocationModal();
	}
}
