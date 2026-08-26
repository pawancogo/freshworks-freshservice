import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { storageFor } from 'ember-local-storage';

export default class BulkActionsCloneComponent extends Component {

	@service currentAccount;
	@service currentUser;
	@service router;
	@storageFor('solutions/preferences') preferences;

	@tracked showCloneConfirmationModal = false;
	@tracked showCloneLocationModal = false;
	@tracked includeTranslatedArticles = false;

	get selectedArticles() {
		return this.args.selectedArticles;
	}

	get canCloneArticles() {
		return this.currentAccount.hasTempFeature('mee_article_clone') && this.currentAccount.hasTempFeature('mee_bulk_article_clone');
	}

	get haveTranslatedArticles() {
		return this.selectedArticles?.some(article => article?.childArticlesCount);
	}

	get isTranslatedArticle() {
		return Boolean(this.selectedArticles.length && this.selectedArticles[0]?.parentId);
	}

	get isPrimaryArticle(){
		return !this.isTranslatedArticle;
	}

	get showConfirmationForTranslatedArticles() {
		const skipCloneConfirmation = this.preferences.get(`skipCloneConfirmation.${this.currentUser.userId}`);

		return this.isTranslatedArticle && !skipCloneConfirmation;
	}

	get showConfirmationForPrimaryArticle() {
		return this.isPrimaryArticle && this.haveTranslatedArticles;
	}

	@action
	onCloneClick() {
		//For translated articles, includeTranslatedArticles will be true by default
		this.includeTranslatedArticles = this.isTranslatedArticle;

		if(this.showConfirmationForPrimaryArticle || this.showConfirmationForTranslatedArticles){
			this.showCloneConfirmationModal = true;
		}
		else{
			this.showCloneLocationModal = true;
		}
	}

	@action
	toggleCloneLocationModal(){
		this.showCloneLocationModal = !this.showCloneLocationModal;
	}

	@action
	onCloneConfirm(cloneTranslatedArticles){
		this.showCloneConfirmationModal = false;

		//For primary articles, includeTranslatedArticles will set based on user's choice (cloneTranslatedArticles)
		if(this.isPrimaryArticle){
			this.includeTranslatedArticles = cloneTranslatedArticles;
		}

			this.showCloneLocationModal = true;
	}
}
