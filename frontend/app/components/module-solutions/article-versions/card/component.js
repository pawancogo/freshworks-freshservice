import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { next } from '@ember/runloop'

const INTL_STATUS_KEYS_MAP = {
	draft: {
		current: 'fs.solutions.versions.card.status.current_draft',
		default: 'fs.common.draft'
	},
	published: {
		current: 'fs.solutions.versions.card.status.current_published',
		default: 'fs.solutions.versions.card.status.default_published'
	}
};

export default class ArticleVersionsListComponent extends Component {
	@service store;
	@service flashMessages;
	@service intl;
	@service router;

	@tracked toggleChildVersion = false;

	get version() {
		return this.args.version;
	}

	get toggleRestoreModal() {
		return this.args.toggleRestoreModal;
	}

	get domainUrl() {
		return this.version.versionUrl;
	}

	get inputId() {
		return `inp-version-name-${this.version.id}`;
	}

	get statusName() {
		const status = INTL_STATUS_KEYS_MAP[this.version.status];
		return this.intl.t(status[this.version.isActive ? 'current' : 'default']);
	}

	get isRestoreEnabled() {
		return !this.version.isActive;
	}

	get activeCardClass() {
		return this.router.currentRoute.queryParams.version_id === this.version.id ? 'active' : '';
	}

	get activeArticleContentClass() {
		return this.version.isActive ? 'active-article-content' : '';
	}

	get userInfo() {
		return this.version.createdBy;
	}

	get toggleBtnVisiblityClass() {
		const hasChildVersions = this.version.childVersions?.length;
		const isDraftVersion = this.version.status === 'draft';
		return (!hasChildVersions || isDraftVersion) ? 'hide-toggle-btn' : '';
	}

	get isHighlighted() {
		return this.version.isActive ? '-is-highlighted' : '';
	}

	get showChildVersions() {
		return this.toggleChildVersion ? 'hide-child-versions' : '';
	}

	get hasNameValidationError() {
		return this.version.hasDirtyAttributes && !this.version.validations.attrs.name.isValid;
	}

	@action
	async updateVersionName() {
		const canUpdate = this.version.validations.attrs.name.isValid && this.version.hasDirtyAttributes;
		if (!canUpdate) return;

		try {
			await this.version.save();
			this.flashMessages.success(this.intl.t('fs.solutions.versions.card.name_updated'));
		}
		catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@action
	async restoreVersion(dropdown) {
		dropdown.actions.close();
		this.toggleRestoreModal();
	}

	@action
	focusNameInput(dropdown) {
		dropdown.actions.close();
		document.getElementById(this.inputId).focus();
	}

	@action
	onCopy(dropdown) {
		next(() => dropdown.actions.close());
	}

	/*
		Only replacing the route with version_id query param for better ux
		No need to reload the page as the version is already loaded and these are micro interactions
		Updating the url for the ease of sharing the link directly to the version page
	*/
	@action
	updateRoute() {
		this.router.replaceWith({ queryParams: { version_id: this.version.id } });
		this.args.setCurrentVersion(this.version);
	}

	@action
	delayedUpdateRoute() {
		next(() => this.updateRoute());
	}

	@action
	toggleCard() {
		this.toggleChildVersion = !this.toggleChildVersion;
	}
}
