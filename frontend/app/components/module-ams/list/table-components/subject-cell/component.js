import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { didCancel } from 'ember-concurrency';

import { INTEGRATION_TOOL_LOGO_PATHS } from 'freshservice/constants/itom';
import { getAMSBadges } from 'freshservice/utils/ams-utils';

import ModuleItilCommonEmberTableComponentsSubjectCellComponent from 'freshservice/components/module-itil-common/ember-table-components/subject-cell/component'

/**
 * Extending and overriding the common component ModuleItilCommonEmberTableComponentsSubjectCellComponent
 * Reason: To load the Popup content from different model and popup content.
 * Here we are loading popup title as integration name and content as alert description.
 */
export default class ModuleAmsListTableSubjectCellComponent extends ModuleItilCommonEmberTableComponentsSubjectCellComponent {

	integrationToolLogoPaths = INTEGRATION_TOOL_LOGO_PATHS;

	@tracked integration = null;
	@tracked source = null;

	@service('alert-integration') integrationService;
	@service('services') servicesService;

	get hideFooter() {
		return true;
	}

	get subjectCellBadges() {
		const badgeConfig = [{ variant: 'suppressed', visibility: this.isSuppressed }];
		return getAMSBadges(badgeConfig);
	}

	get noDescriptionText() {
		return this.intl.t('fs.ams.no_description');
	}

	get skipLatestNoteFetch() {
		return false;
	}

	get isSuppressed() {
		return this.args.row.suppressed;
	}

	@action
	handlePopoverHide(cardAttribute) {
		this.fetchLatestNote.cancelAll();
		this.resetIndexToCell(cardAttribute);
	}
	/**
	 * @override
	 * Overriding the fetchLatestNote task
	 * Reason: To Alert description.
	 */
	@(task(function* (cardAttribute) {
		this.setTooltipAttribute(cardAttribute);
		this.addIndexToCell(cardAttribute);

		if (!this.isDataLoaded) {
			if (!this.skipLatestNoteFetch) {
				try {
					yield this.fetchIntegrationSource.perform();
					yield this.args.row.reload(); // Get latest note and render in the hover card

					if (this.currentAccount.isD42Enabled) {
						yield this.syncD42AssetsAfterReload.perform();
					}

					this.handleLatestNote();
				} catch (error) {
					if (!didCancel(error)) {
						this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
					}
				}
			}
			else {
				this.handleLatestNote(); // AddNote not supported, render only description in the hover card
			}
		}
	}).drop())
	fetchLatestNote;

	@(task(function* () {
		const businessServiceIds = this.args.row.businessServiceIdArray || [];

		if (!businessServiceIds.length) {
			this.args.row.assets.clear();
			return;
		}

		const services = yield this.servicesService.getD42BusinessServiceDetails.perform(
			businessServiceIds.join(',')
		);

		this.args.row.assets.clear();
		this.args.row.assets.pushObjects(services || []);
	}).drop())
	syncD42AssetsAfterReload;

	/**
	 * Loading integration source for logo
	 */
	@(task(function* () {
		// Due to privilege issues we are loading through ids API
		const integrations = yield this.integrationService.getIntegrationWithIds.perform( [this.args.row.integrationId], 'services');
		this.integration = integrations.firstObject
		this.source = yield this.store.peekRecord('source', this.integration.sourceId);
	}).drop())
	fetchIntegrationSource;
}
