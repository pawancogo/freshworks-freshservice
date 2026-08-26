import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';

export default class ArticleVersionsHeaderComponent extends Component {
	@service solutions;
	@service flashMessages;
	@service intl;
	@service router;

	@tracked currentUrl = window.location.href;

	constructor() {
		super(...arguments);
		this.router.on('routeDidChange', this.updateCurrentUrl.bind(this));
	}

	updateCurrentUrl() {
		this.currentUrl = `${window.location.origin}/a${this.router.currentURL}`;
	}

	get article() {
		return this.args.article;
	}

	get canShowLanguageInfo() {
		return this.solutions.hasMultiLingual;
	}

	get isRestoreDisabled() {
		const currentVersion = this.args.currentVersion;
		const modelName = currentVersion.constructor.modelName
		return modelName === 'article' || currentVersion.isActive;
	}
}
