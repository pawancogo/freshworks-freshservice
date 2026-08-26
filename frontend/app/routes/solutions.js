import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import RSVP from 'rsvp';
import { get, setProperties, set } from '@ember/object';
import { setModuleTab } from 'freshservice/utils/set-module-tab';

const PER_PAGE = 300;

export default class SolutionsRoute extends Route {
	@service solutions;
	@service currentUser;
	@service intl;
	@service currentAccount;

	queryParams = {
		language: {
			replace: true,
			refreshModel: true
		}
	};

	beforeModel(transition) {
		if (!this.currentUser.hasAbility('view_solutions')) {
			// as page reload happens, flashmessage is not working
			((typeof toastr === 'object') && toastr.error(this.intl.t('fs.errors.generic_error')));
			window.location.href = '/helpdesk/dashboard';
		}
		if(transition?.from) {
			setModuleTab(transition.targetName);
		}
	}

	model(queryParams) {
		let { language } = queryParams;
		this.solutions.setCurrentRelationship(this.paramsFor.bind(this));
		this._validateLanguage(language);
		let category_params = {per_page: PER_PAGE};
		if (this.solutions.hasMultiLingual && this.solutions.currentLang !== this.solutions.defaultLang) {
			category_params['language'] = this.solutions.currentLang;
		}
		return RSVP.hash({
			categories: this.store.query('category', category_params),
			articles: this.store.query('article', {})
		});
	}

	afterModel(model, transition) {
		const { targetName } = transition;

		if (targetName === "solutions.index.index") {
			this.transitionTo('solutions.index.all_articles', (this.solutions.isDefaultLanguage)? 'all_articles' : 'untranslated');
		}

		let { queryParams } = transition.to;

		const isMultilingual = this.solutions.hasMultiLingual;
		const willTransition =  (isMultilingual && !queryParams.language);

		if (willTransition) {
			this._setQueryParams(targetName, isMultilingual, queryParams);
		}

		if (!isMultilingual && queryParams.language) {
			queryParams.language = undefined;
			return this.replaceWith(targetName, {
				queryParams
			});
		}
	}

	_validateLanguage(language) {
		const defaultLang = get(this, 'currentAccount.language');
		const supportedLang = get(this, 'currentAccount.secondaryLanguages');

		const accountLanguages = [...supportedLang, defaultLang];

		let validateLang = (language) => (language && accountLanguages.includes(language)) ? language : null;

		const currentLang = validateLang(language) || defaultLang;

		setProperties(get(this, 'solutions'), {
			defaultLang,
			currentLang,
			supportedLang
		});

		if (this.solutions.hasMultiLingual && language && currentLang !== language) {
			this.transitionTo({ queryParams: { language: currentLang } });
		}
	}

	_setQueryParams(targetName, isMultilingual, queryParams) {
		if (!queryParams.language) {
			const languageParam = get(this, 'currentAccount.language');
			queryParams.language = isMultilingual ? languageParam : undefined;
			set(this, 'solutions.currentLang', languageParam);
			return this.replaceWith(targetName, {
				queryParams
			});
		}
	}
}
