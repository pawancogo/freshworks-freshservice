import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { VA_FEATURE_LIST, VA_OVERVIEW_VIDEO_URL } from 'freshservice/constants/admin/servicebot/common';
import WorkspaceUtils from 'freshservice/utils/modules/servicebot/workspaces.utils';
import SettingsPageUtils from 'freshservice/utils/modules/servicebot/settings-page.utils';

export default class AdminServicebotConfigCardFeatureUpgradeComponent extends Component {
	@service intl;
	@service currentAccount;
	@service fetch;
	@service flashMessages;
	downgradeDate = 'Jan, 2025.';

	isLegacyVACustomer = this.args.workspaceId
		? WorkspaceUtils.hasLegacyVAFlag(this.args.model, this.args.workspaceId)
		: SettingsPageUtils.hasLegacyVAFlag(this.args.model);
	videoUrl = VA_OVERVIEW_VIDEO_URL;
	api = this.args.apiMapping.api;
    hasLegacyVAMigrated = this.currentAccount.hasTempFeature('mee_legacy_va_migrate')

	vaFeatureList = VA_FEATURE_LIST(this.intl);

	@tracked optForAdvancedVA = this.args.workspaceId
		? WorkspaceUtils.hasAdvancedVAFlag(this.args.model, this.args.workspaceId)
		: SettingsPageUtils.hasAdvancedVAFlag(this.args.model);
	@tracked showUpgradeSuccessModal = false;
    @tracked showDowngradeConfirmationModal = false;

    get upgradeSuccessDesc() {     
        return this.hasIntegratedChannels ?
            this.intl.t('fs.servicebot.advanced_va.success_desc'):
            this.intl.t('fs.servicebot.advanced_va.add_channels_desc');
            
    }

    get hasIntegratedChannels() {
        const whitelistedGroups = this.args.workspaceId
            ? WorkspaceUtils.getVAWhitelistedGroups(
                    this.args.model,
                    this.args.workspaceId
                )
            : SettingsPageUtils.getVAWhitelistedGroups(this.args.model);

        return whitelistedGroups?.length > 0;
    }

    get canShowAdvancedVA() {
        return (this.isLegacyVACustomer &&  !this.optForAdvancedVA && this.hasLegacyVAMigrated);
    }

    get canShowDowngradeVAOption() {
        return (this.isLegacyVACustomer && this.hasLegacyVAMigrated);
    }

    @(task(function*(state) {
        const requestOptions = {
            method: 'PUT',
            body: {
                opt_for_advance_va: state
            }
        }

        yield this.fetch.request(this.api, requestOptions)
            .then(() => {
                this.optForAdvancedVA = state;
                const VAConfigElement = document.querySelector('[data-test-id="virtual_agent-config-card"]');
                const updateAddChannelsButton = new CustomEvent('updateChannelsButton', { detail: { state } });
                if(VAConfigElement) {
                    VAConfigElement.dispatchEvent(updateAddChannelsButton);
                }
                if(state) {
                    this.showUpgradeSuccessModal=true;
                } else {
                    this.showDowngradeConfirmationModal=false;
                    this.flashMessages.success(this.intl.t('fs.servicebot.advanced_va.downgrade.confirmation_popup.success_msg'));
                }
            }).catch(() => {
                this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
            })
    }).restartable()) updateVersion;

    @action
    upgradeNow(state) {
        state ?
            this.updateVersion.perform(state) :
            (this.showDowngradeConfirmationModal=true);

    }

    @action
    closeUpgradeModal() {
        this.showUpgradeSuccessModal = false;
        this.args.showAddChannelsModal?.();
    }
}
