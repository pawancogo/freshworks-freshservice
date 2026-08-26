import Component from '@glimmer/component';
import { STATUS_TYPES, STATUS_BADGE_CLASSES } from 'freshservice/constants/solutions/article';
import { inject as service } from '@ember/service';

export default class ArticleStatus extends Component {
	@service currentAccount;

	get value() {
		return this.args.value;
	}

	get statusClassName() {
		return STATUS_BADGE_CLASSES[this.value];
	}

	get status() {
		return STATUS_TYPES[this.value];
	}

	get isFolder() {
		return this.args.row.constructor?.modelName === 'folder';
	}

	get hasArticleLifecycleFeature() {
		return this.currentAccount.hasTempFeature('mee_article_lifecycle');
	}

	get isExpired() {
		return Boolean(this.args.row.expired) && this.hasArticleLifecycleFeature;
	}
}
