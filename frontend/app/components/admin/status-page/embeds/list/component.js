import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
import { transitionToStatusPageRoute } from 'freshservice/utils/modules/status-page/common';
import { EMBEDS_CONFIG } from 'freshservice/constants/admin/status-page/embeds';

/**
 * This component renders the list of status embeds i.e. widgets/badges
 * @param type {string} - embed type (widget/badge)
 * @param statusPage {Model} - statusPage model
 */
export default class AdminStatusPageEmbedsListItemComponent extends Component {
	@service intl;
	@service router;
	@service store;
	@service flashMessages;
	@service currentAccount;

	embedConfig;

	@reads('args.type') embedType;
	@reads('args.statusPage') statusPage;
	@reads('router.currentRoute.name') currentRouteName;

	@tracked embeds;
	@tracked deleteModalActive;
	@tracked embedToDelete;
	
	constructor() {
		super(...arguments);
		this.embedConfig = EMBEDS_CONFIG[this.embedType];
		this.loadEmbeds.perform();
	}

	/**
	 * This function returns boolean to show the empty state
	 */
	get canShowEmptyState() {
		return !this.embeds?.length;
	}

	/**
	 * This function returns the disabled state of new status embed link
	 */
	get isNewEmbedLinkDisabled() {
		return this.embeds?.length >= this.embedConfig.maxLimit;
	}

	/**
	 * This task loads list of status embeds (badges/widgets)
	 */
	@task(function* () {
		try {
			this.embeds = yield this.store.findAll(this.embedConfig.modelName, {
				adapterOptions: {
					statusPageId: this.statusPage.id
				},
				reload: true
			});
		} catch (err) {
			transitionToStatusPageRoute(this.router, STATUS_PAGES_ROUTES.MANAGE_CONFIG);
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop() loadEmbeds;

	/**
	 * This task deletes status embed (badges/widgets)
	 */
	@task(function* () {
		const deletedEmbed = this.embedToDelete;
		try {
			yield this.embedToDelete.destroyRecord({
				adapterOptions: {
					statusPageId: this.statusPage.id
				},
			})
			this.flashMessages.success(this.intl.t('fs.status_page.status_embeds.delete_success', { name: deletedEmbed.name }));
			this.deleteModalActive = false;
			this.embeds = this.embeds.filter(embed => embed.id != deletedEmbed.id);
			this.embedToDelete.unloadRecord();
			this.embedToDelete = null;
		} catch(err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop() deleteEmbed;

	@action
	showDeleteConfirmation(embed) {
		this.embedToDelete = embed;
		this.deleteModalActive = true;
	}
}
