import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import RSVP from 'rsvp';
import { action } from '@ember/object';
import { CUE_TICKETS_TABLE_API } from 'freshservice/constants/solutions/knowledge-cue';

export default class NewRoute extends Route {
	@service currentUser;
	@service flashMessages;
	@service intl;
	@service currentAccount;
	@service solutions;
	@service fetch;
	@service('sockets.solution-article-rts') solutionArticleRTS;

	queryParams = {
		parentId: {
			refreshModel: true
		},
		cloneFrom: {
			refreshModel: true
		}
	};
	beforeModel() {
		if (!this.currentUser.hasAbility('publish_solution')) {
			this.transitionTo('solutions.index.all_articles', 'all_articles');
			this.flashMessages.info(this.intl.t('fs.errors.not_allowed'));
		}

		this.initRTS();
	}

	initRTS(){
		this.solutionArticleRTS.initializeRTSConnection();
	}

	async model(params, transition) {
		const defaultParameters = {
			articleType: '1',
			status: '1',
		};

		const prefill = this.solutions.consumeNewArticlePrefill();
		if (prefill) {
			Object.assign(defaultParameters, prefill);
		}

		const isArticleCloneEnabled = this.currentAccount.hasTempFeature('mee_article_clone');

		// Handle article cloning via URL
		if (isArticleCloneEnabled && params.cloneFrom) {
			const clonedArticle = await this.cloneArticle(params.cloneFrom)

			if(clonedArticle){
				return RSVP.hash({
					article: clonedArticle,
					channelName: this.channelName,
					isClone: true,
					originalArticleId: params.cloneFrom
				});
			}
		}

		if(this.solutions.hasMultiLingual) {
			defaultParameters.language = this.solutions.isDefaultLanguage ? null : transition.to.queryParams.language;
			if(params.parentId && defaultParameters.language){
				return this.newChildArticle(defaultParameters, params);
			}
			else if(!this.solutions.isDefaultLanguage){
				this.transitionTo('solutions.articles.new', {
					queryParams:{
						language: this.solutions.defaultLang,
					}
				});
			}
		}
		if(transition.to.queryParams.cue){
			const CUE_API = `${CUE_TICKETS_TABLE_API}/${transition.to.queryParams.cue}?assigned=true&only_keywords=true`;
			return this.fetch.request(CUE_API,{
				method: 'GET'
			}).then(response => {
				let keywordsArr = [];
				response.knowledge_cue.keywords.forEach((keyword) => {
					keywordsArr.push({value:keyword});
				})
				return {
					article: this.store.createRecord('article', defaultParameters),
					keywords: keywordsArr,
					channelName: this.channelName
				}
			}).catch(() => {
				return RSVP.hash({
					article: this.store.createRecord('article', defaultParameters),
					channelName: this.channelName
				});
			})
		}else{
			return RSVP.hash({
				article: this.store.createRecord('article', defaultParameters),
				channelName: this.channelName
			});
		}
	}
	newChildArticle(defaultParameters, params) {
		defaultParameters.parentId = params.parentId;
		defaultParameters.outdated = false;
		let article = this.store.createRecord('article', defaultParameters);
		let parentArticle = this.store.findRecord('article', params.parentId, { reload: true }).catch(e => {

			if (e.errors && e.errors[0].status === '500') {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			} else {
				this.transitionTo('solutions.index.all_articles', 'all_articles');
				this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			}
		});

		return RSVP.hashSettled({ article, parentArticle }).then((res) => {
			return RSVP.hash({
				article: res.article.value,
				parentArticle: res.parentArticle.value
			});
		})
	}

	cloneArticle(articleId) {
		let originalArticle;
		try {
			originalArticle = this.store.peekRecord('article', articleId);
		} catch(error){  
			console.log(error, 'error');
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			return this.redirectToNewRoute() 
		}

		// Ensure the article is loaded with necessary details (e.g. description)
		// If description is undefined, it's likely a partial record from a list view
		if (originalArticle && originalArticle.description) {
			return this.solutions.cloneArticle(originalArticle);
		}
		return this.redirectToNewRoute();
	}

	redirectToNewRoute() {
		return this.replaceWith({ queryParams: { cloneFrom: null } });
	}

	afterModel(model) {
		if(this.solutions.hasMultiLingual && model.parentArticle && model.parentArticle.get("url") !== null)
			this.transitionTo('solutions.index.all_articles', (this.solutions.isDefaultLanguage)? 'all_articles' : 'untranslated');
	}

	@action
	willTransition(transition) {

		if (this.solutions.isFreddyGeneratingTheArticle) {
			if(!confirm(this.intl.t('fs.solutions.article.freddy_article_generator.leave_page_confirmation'))) {
				transition.abort();
				return;
			}
		}

		if (this.currentModel.article.hasDirtyAttributes) {
			this.currentModel.article.rollbackAttributes();
		}
		this.solutionArticleRTS.closeRTSConnection();

		return true;
	}
}
