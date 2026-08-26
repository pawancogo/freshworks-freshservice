import { action } from '@ember/object';
import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';
import window from 'ember-window-mock';
import { CONFIG_API_PATH } from 'freshservice/constants/admin/freddy-configs';
export default class FreddyConfigsVirtualAgentPortalModalComponent extends Component {

    @service currentAccount;
    @service flashMessages;
    @service intl;
    @service fetch;

    get shouldShowPopup() {
        return this.currentAccount.hasTempFeature('mee_va_controlled_rollout');
    }

    @action
    redirectToPortals() {
        openUrl('/itil/portals', null, true); // true = openInNewTab
        this.args.onClose(false);
    }

    @action
    redirectToSupport() {
        const url = `/itil/portals/${this.currentAccount.portalId}/va/launch`;
        const options = {
            method: 'POST',
        };
        this.fetch.request(url, options, true) // isPublicUrl = true
            .then(() => {
                const supportUrl = `${window.location.origin}/support/home`;
                openUrl(supportUrl, null, false); // false = openInSameTab
                this.args.onClose(false);
            }).catch((error) => {
                this.flashMessages.danger(error?.error || this.intl.t('fs.errors.something_went_wrong'));
        });
}

    @action
    handleClose() {
        const requestOptions = {
            method: 'PUT',
            body: {
                virtual_agent_portal: false
            }
        };
        this.fetch.request(CONFIG_API_PATH, requestOptions)
            .then(() => {
                this.currentAccount.overrideAccountAttribute('virtual_agent_portal_enabled', false);
                window.dispatchEvent(new CustomEvent('freddyConfigRolloutToggle', {
                    detail: { configName: 'virtual_agent_portal', state: false }
                }));
            })
            .finally(() => {
                this.args.onClose(false);
            });
    }
}
