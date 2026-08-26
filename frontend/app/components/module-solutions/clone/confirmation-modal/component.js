import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { storageFor } from 'ember-local-storage';

export default class ModuleSolutionsCloneConfirmationModalComponent extends Component {
	@service intl;
	@service currentUser;
	@storageFor('solutions/preferences') preferences;
	
	@tracked cloneAllTranslations = false;
	@tracked dontShowAgain = false;

	get modalTitle() {
		if (!this.args.isPrimaryArticle) {
			return this.intl.t('fs.solutions.clone.clone_translated_article');
		}
		
		const translationKey = `fs.solutions.clone.clone_article${this.args.isBulkClone ? 's' : ''}`;
		return this.intl.t(translationKey);
	}

	get translatedVersionsMessage() {
		if (this.args.translatedArticlesCount) {
			return this.intl.t('fs.solutions.clone.article_translated_versions', { translatedArticlesCount: this.args.translatedArticlesCount });
		}
		return this.intl.t('fs.solutions.clone.articles_have_translated_versions');
	}

	get cloneAllTranslationsLabel() {
		if (this.args.translatedArticlesCount) {
			return this.intl.t('fs.solutions.clone.clone_all_x_translated_articles', { translatedArticlesCount: this.args.translatedArticlesCount });
		}
		return this.intl.t('fs.solutions.clone.clone_translated_versions');
	}

	@action
	toggleCloneAllTranslations() {
		this.cloneAllTranslations = !this.cloneAllTranslations;
	}

	@action
	toggleDontShowAgain() {
		this.dontShowAgain = !this.dontShowAgain;
	}

	@action
	confirmClone() {
		if (this.dontShowAgain) {
			this.preferences.set(`skipCloneConfirmation.${this.currentUser.userId}`, true);
		}
		
		this.args.onCloneConfirm(this.cloneAllTranslations);
	}
}
