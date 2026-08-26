import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { STATUS_TYPES } from 'freshservice/constants/solutions/article';

// This component is responsible for displaying the languages of an article and handling actions related to them.
export default class ArticleLanguages extends Component {
	@service router;
	@service solutions;
	@service store;
	@service intl;
	@service flashMessages;
	@service currentAccount;

	@tracked outdatedAvailable = false;

	statusTypes = A(STATUS_TYPES);

	get model() {
		return this.args.model;
	}

	get parentArticle() {
		return this.args.parentArticle;
	}

	get isParent() {
		return !this.model.parentId;
	}

	get languages() {
		const translations = this.model.translations;
		return this.handleTranslations(translations);
	}

	get languageName() {
		let languages = this.solutions.accountLanguages;
		return languages.find(lang => lang.code == this.model.language).name.toLowerCase();
	}

	get currentLanguage() {
		return this.languages?.[this.model.language]?.name ?? '';
	}

	get otherLangs() {
		return this.solutions.accountLanguages.filter((lang) => {
			return lang.code !== this.solutions.defaultLanguage.code;
		}).map(lang => lang.name).join(', ');
	}

	get showOutdateChildArticles() {
		return this.solutions.isDefaultLanguage && this.outdatedAvailable;
	}

	get showMarkTranslation() {
		return !this.solutions.isDefaultLanguage && this.model.outdated;
	}

	get parentId() {
		return parseInt(this.isParent ? this.model.id : this.parentArticle.id);
	}

	get parentStatus() {
		return this.isParent ? this.model.status : this.parentArticle.status;
	}

	handleError() {
		this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
	}

	@action
	viewArticle(language, info, dropdown) {
		dropdown?.actions?.close();
		if (info.available && this.solutions.currentLang !== info.code) {
			this.router.transitionTo('solutions.articles.show', info.id, {
				queryParams: {
					language: language,
				}
			});
		} else {
			this.router.transitionTo('solutions.articles.new', {
				queryParams: {
					language: language,
					parentId: this.parentId
				}
			});
		}
	}

	@action
	handleTranslations(translations) {
		const accountLanguages = this.solutions.accountLanguages;

		// Handling metadata for parent article
		translations = Object.assign(
			{ [this.solutions.defaultLanguage.code]: { "id": this.parentId, "status": this.parentStatus } },
			...translations
		);

		// Handling metadata for untranslated articles
		accountLanguages.forEach((lang) => {
			if (translations[lang.code]) {
				translations[lang.code].available = true;
			} else {
				translations[lang.code] = { "available": false };
			}

			translations[lang.code].name = lang.name;

			if (translations[lang.code].available === true && translations[lang.code].outdated === false) {
				this.outdatedAvailable = true;
			}
		});

		return translations;
	}

	@(task(function* (article) {
		try {
			const res = yield article.outdateChildArticles();
			this.store.pushPayload(res);
			this.outdatedAvailable = false;
			this.flashMessages.success(this.intl.t('fs.solutions.actions.updated.article'));
		} catch (error) {
			this.handleError();
		}
	}).drop()) outdateChildArticles;

	@(task(function* (article) {
		article.outdated = false;
		try {
			yield article.save();
			this.flashMessages.success(this.intl.t('fs.solutions.actions.updated.article'));
		} catch (error) {
			this.handleError();
		}
	}).drop()) updateChildArticle;
}
