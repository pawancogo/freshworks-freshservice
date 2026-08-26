/* eslint-disable no-console */
import Component from '@glimmer/component';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { next } from '@ember/runloop';
import { marked } from 'marked';
import { uuid } from 'freshservice/helpers/uuid';

const GPT_ARTICLE_CONTENT_SPLITTER = ['<article start>', '<article_start>'];
const GPT_ERRORS = ['ood', 'too_many_requests', 'bad_gateway', 'no_response_found'];
import { ENTER_KEY_EVENT_OBJECT, FREDDY_GENERATED_SOURCE, MIN_PROMPT_LENGTH, GENERATE_END_POINT, MAX_RETRY_SUBSCRIPTION, RTS_MSG_END_POINT } from 'freshservice/constants/solutions/article-generation';

export default class ModuleSolutionsArticleGeneratorComponent extends Component {
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service fetch;
	@service intl;
	@service router;
	@service solutions;
	@service('sockets.solution-article-rts') solutionArticleRTS;

	@tracked errorMessage;
	@tracked articleGenerated   					= false;
	@tracked showOverwriteModal 					= false;
	@tracked isFreddyGeneratingTheArticle = false;
	@tracked zeroOpacityPrompt 						= false;
	@tracked isGeneratedOnce    					= false;

	promptValue              = null;
	rtsChannelName           = null;
	rtsTraceIndex            = null;
	beforeUnloadListener     = null;
	beforePjaxUnloadListener = null;
	multilineId              = `multiline-text-${uuid()}`;
	intlKey                  = 'fs.solutions.article.freddy_article_generator';
	minLength								 = MIN_PROMPT_LENGTH;
	activeLater							 = null;
	retrySubscriptionCount	 = 0;

	get autoFocus() {
		return !this.args.isEditArticle;
	}

	get articleModel() {
		return this.args.articleModel;
	}

	get userId() {
		return this.currentUser.userId;
	}

	get containerClass() {
		const className = 'solution-article-generator';
		return this.solutions.isFreddyGeneratingTheArticle ? `${className} loading-article` : className
	}

	get loaderClass() {
		const className = 'article-generation-loader';
		return this.solutions.isFreddyGeneratingTheArticle ? className : `${className} hide`
	}

	get promptWithTextClass() {
		const className = 'prompt-with-subtext';

		if(this.zeroOpacityPrompt){
			return `${className} zero-opacity`;
		}

		return this.solutions.isFreddyGeneratingTheArticle ? `${className} hide` : className
	}

	get btnIcon() {
		return this.isGeneratedOnce && 'refresh';
	}

	get currentLang(){
		return this.solutions.hasMultiLingual ? this.solutions.currentLang : this.solutions.defaultLang;
	}

	constructor() {
		super(...arguments);

		this.solutions.isFreddyGeneratingTheArticle = false;
		if(this.args.promptFromQuery){
			this.zeroOpacityPrompt = true;
			next(()=>this.triggerPromptProgramatically())
		}
	}

	setErrorMessage(err) {
		this.errorMessage = err;
		if(this.errorMessage.length) {
			next(() => document.querySelector(`.${this.containerClass}`)?.focus());
		}
	}

	beforeUnload(ev) {
		if(this.solutions.isFreddyGeneratingTheArticle) {
			ev.preventDefault();
			ev.returnValue = '';
		}

		return true;
	}

	/**
	 * NOTE: This is a hack to prevent the user from leaving the page while the article is being generated.
	 * This is needed because we don't have a way to cancel it in pjax yet
	 *
	 * TODO: Introduce cancelling pjax event via native events too
	*/
	beforePjaxUnload(ev) {
		if(this.solutions.isFreddyGeneratingTheArticle) {
			if(!confirm(this.intl.t(`${this.intlKey}.leave_page_confirmation`))) {
				ev.preventDefault();
				ev.stopPropagation();
			}
		}
	}

	triggerPromptProgramatically() {
		const multilineText = document.getElementById(this.multilineId);

		//Setting query prompt as value to multiline
		multilineText.value = this.args.promptFromQuery;

		//Triggering "input" event so the prompt value is updated in the component
		const inputEvent = new Event('input');
		multilineText.dispatchEvent(inputEvent);

		//Triggering "Go" button click programatically using "Enter" key event
		const enterEvent = new KeyboardEvent('keydown', ENTER_KEY_EVENT_OBJECT);

		multilineText.dispatchEvent(enterEvent);
	}

	checkChannelExists() {
		this.toggleLoader(true);
		if(this.zeroOpacityPrompt){
			this.zeroOpacityPrompt = false;
		}

		//*Subscribe channel for the 1st time alone
		if(!this.rtsChannelName){
			this.rtsChannelName = this.getUniqueChannelName();
			this.subscribeChannel();
		}
		else{
			this.generateArticle();
		}
	}

	async generateArticle() {
		const apiOptions = {
			target_lang: this.currentLang,
			topic   : this.promptValue,
			context : {
				account_domain : this.currentAccount.full_domain,
				channel_name   : this.rtsChannelName,
				context_type   : 'article_generator',
				ti             : this.rtsTraceIndex,
				user_id        : this.userId,
				...(this.articleModel?.id && { article_id: this.articleModel.id })
			}
		};

		const response = await this.fetch.request(GENERATE_END_POINT, {
      method: 'POST',
      body: apiOptions
    }).catch(this.onError);

		response && console.log('🤖 SA Gen: ✅ Recieved Confirmation from Freddy 🐶');
	}

	async getGeneratedArticle(messageId){

		const requestUrl = `${RTS_MSG_END_POINT}?id=${messageId}`;

		const response = await this.fetch.request(requestUrl).catch(this.onError);

		if(!response?.message){
			this.onError('No message found');
			return;
		}

		console.log('🤖 SA Gen: ✅ Recieved RTS message', response);
		this.renderGeneratedArticle(response.message);
	}

	getUniqueChannelName() {
		let prefix = this.args.isEditArticle ? `article_${this.articleModel.id}` : 'new_article';
		return `${prefix}_${this.currentAccount.id}_${this.userId}_${uuid()}`;
	}

	subscribeChannel() {
		const options = {
			opt: 0,
			messageHandler: this.handleIncomingMessage
		}
		this.solutionArticleRTS.subscribeChannel(this.rtsChannelName, this.onChannelSubscribe, options)
	}

	updateArticleSource(){
		set(this.articleModel, 'source', FREDDY_GENERATED_SOURCE)
	}

	renderGeneratedArticle(messageData){
		console.log('🤖 SA Gen: 📨 Incoming Message from Freddy 🐶', messageData);
		const message = JSON.parse(messageData);
		this.toggleLoader(false);

		if(message.error) {
			if(GPT_ERRORS.includes(message.error?.code?.toLowerCase())) {
				this.setErrorMessage(this.intl.t(`${this.intlKey}.errors.${message.error.code.toLowerCase()}`, { prompt: this.promptValue }));
			}
			else {
				const errorMessage = this.intl.lookup(`freddy_ai_common.errors.${message.error.code?.toLowerCase()}`) ?? message.error.message;
				this.setErrorMessage(errorMessage);
			}
			return;
		}

		if(GPT_ERRORS.includes(message.generated_text?.toLowerCase())) {
			this.setErrorMessage(this.intl.t(`${this.intlKey}.errors.${message.generated_text.toLowerCase()}`));
			return;
		}

		let title, dummyElement;

		// NOTE: Since the content is from ChatGPT, we are binding the content manipulation under try catch
		try {
			// TODO: This should be ideally handled by DataSciene team.
			// Filtering here until we get the response filtered properly from Freddy end
			const articleStartContext = message.generated_text?.indexOf(GPT_ARTICLE_CONTENT_SPLITTER[0]) >= 0 ? GPT_ARTICLE_CONTENT_SPLITTER[0] : GPT_ARTICLE_CONTENT_SPLITTER[1];
			message.generated_text = message.generated_text?.split(articleStartContext).pop();

			const htmlOutput = marked.parse(message.generated_text.replaceAll('\t',''));

			// The current supported tags from Chat GPT response
			const HEADING_TAGS = ['H1','H2','H3','H4','H5','H6'];
			const CONTENT_TAGS = ['P', 'TABLE'];
			const LIST_TAGS = ['UL', 'OL'];

			const STYLES = {
				HEADING : 'padding: 12px 0;',
				CONTENT : 'padding: 8px 0;',
				LIST    : 'padding-top: 8px; padding-bottom: 8px'
			};

			let paddingMap = (elem) => {
				if(HEADING_TAGS.includes(elem.tagName))
					return STYLES.HEADING;

				if(CONTENT_TAGS.includes(elem.tagName))
					return STYLES.CONTENT;

				if(LIST_TAGS.includes(elem.tagName))
					return STYLES.LIST;

				return STYLES.CONTENT;
			}

			dummyElement = document.createElement('section');
			dummyElement.innerHTML = `<section class='gpt_content'>${htmlOutput}</section>`;
			dummyElement.querySelectorAll('section.gpt_content > *').forEach((elem) => {
				elem.style = paddingMap(elem);
			});

			//*Using user's prompt input as title if title is not found in the generated text
			title = dummyElement.querySelector('h1')?.innerText || this.promptValue;
			dummyElement.querySelector('h1')?.remove();

			this.articleGenerated = !this.articleGenerated;
		}
		catch(err) {
			console.error(err);
			this.setErrorMessage(this.intl.t(`${this.intlKey}.errors.parse_issue`));
			return;
		}

		//*Update Article source - as generated by Freddy
		this.updateArticleSource();

		this.isGeneratedOnce = true;
		this.args.updateFreddyGeneratedArticle({
			title,
			descriptionHtml: dummyElement.innerHTML
		});
	}

	@action
	onPromptSubmit(promptValue) {
		this.promptValue=promptValue;

		if(!(this.promptValue.trim().length>=this.minLength)){
			this.setErrorMessage(this.intl.t(`${this.intlKey}.errors.min_length`, {minLength: this.minLength}));
			return;
		}

		this.setErrorMessage('');

		if(!this.args.isArticleEmpty && !this.isGeneratedOnce){
			this.showOverwriteModal = true;
			return;
		}

		this.checkChannelExists();
	}

	@action
	onPromptClear() {
		this.setErrorMessage('');
		this.promptValue = '';
	}

	@action
	onConfirmOverwrite() {
		this.showOverwriteModal = false;
		this.checkChannelExists();
	}

	@action
	onChannelSubscribe(errorMessage) {

		if(errorMessage){
			console.log(`🤖 SA GEN: ❌ Channel subscription failed: ${errorMessage}`);

			//retrying subscribe channel
			if(++this.retrySubscriptionCount <= MAX_RETRY_SUBSCRIPTION){
				console.log(`🤖 SA GEN: 🔄 Retrying channel subscription: ${this.retrySubscriptionCount}`);
				this.subscribeChannel();
				return;
			}

			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			this.toggleLoader(false);
			return;
		}

		console.log(`🤖 SA Gen: 🛜 Channel subscription successfull: ${this.rtsChannelName}`);

		//Setting Tracer Index
		this.rtsTraceIndex = this.solutionArticleRTS.getTracerIndex();

		// Before Unload Listener added to prevent users from switching pages while article is generating
		// Ember Route navigation is handled in router file
		this.beforeUnloadListener = this.beforeUnload.bind(this);
		this.beforePjaxUnloadListener = this.beforePjaxUnload.bind(this);

		window.addEventListener('beforeunload', this.beforeUnloadListener);

		/**
		 * NOTE: This is a hack to prevent the user from leaving the page while the article is being generated.
		 * This is needed because we don't have a way to cancel it in pjax yet
		 *
		 * TODO: Introduce cancelling pjax event via native events too
		*/
		document.querySelectorAll('[data-pjax="#body-container"]').forEach(el => {
			el.addEventListener('click', this.beforePjaxUnloadListener);
		});

		this.generateArticle();
	}

	@action
	handleIncomingMessage(response) {
		console.log('🤖 SA Gen: 📨 Incoming Message ID', response);
		const message = JSON.parse(response.msg);

		if(!message.message_id){
			this.onError('Message id not found');
			return;
		}

		this.getGeneratedArticle(message.message_id);
	}

	@action
	toggleLoader(showLoader) {
		this.solutions.isFreddyGeneratingTheArticle = showLoader;
		this.args.disableEditorActions(showLoader);
	}

	@action
	onError(error){
		this.toggleLoader(false);
		this.setErrorMessage(this.intl.t('fs.errors.something_went_wrong'));
		console.error(error);
	}

	willDestroy() {
		if(this.beforeUnloadListener || this.beforePjaxUnloadListener) {
			window.removeEventListener('beforeunload', this.beforeUnloadListener);
			document.querySelectorAll('[data-pjax="#body-container"]').forEach(el => {
				el.removeEventListener('click', this.beforePjaxUnloadListener);
			});
			this.solutions.isFreddyGeneratingTheArticle = false;
		}
	}

}
