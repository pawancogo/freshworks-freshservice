import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class ArticleVersions extends Component {
	@service currentAccount;
	@service intl;
	@service store;
	@service fetch;
	@service router;
	@service flashMessages;

	@tracked currentVersion = null;
	@tracked showRestoreModal = false;

	get article() {
		return this.args.article;
	}

	get pageTitle() {
		return this.intl.t('fs.solutions.versions.page_title', {
			articleName: this.article.title
		});
	}

	get getRestoreModalDescription() {
		return this.intl.t('fs.solutions.versions.restore_modal.description', {
			versionTitle: this.currentVersion.name,
		});
	}

	get currentVersionId() {
		return this.args.currentVersionId;
	}

	constructor() {
		super(...arguments);
		this.router.replaceWith({
			queryParams: {
				...this.router.currentRoute.queryParams,
				language: this.article.language
			}
		});	
		this.currentVersion = this.args.version || this.article;
	}

	@task(function* (version) {
		if (this.currentVersion && (version.id === this.currentVersion.id)) {
			return;
		}
		this.currentVersion = yield this.store.findRecord('article-version', version.id, { reload: true });
	}).drop() setCurrentVersion;

	@action
	toggleRestoreModal() {
		this.showRestoreModal = !this.showRestoreModal;
	}

	@task(function* () {
		try {
			yield this.currentVersion.restore();
			this.flashMessages.success(this.intl.t('fs.solutions.versions.restored', {
				name: this.currentVersion.name,
			}));
			this.showRestoreModal = false;
			this.router.transitionTo('solutions.articles.show', this.article.id, {
				queryParams: {
					language: this.article.language
				}
			});
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop() restoreVersion;
}
