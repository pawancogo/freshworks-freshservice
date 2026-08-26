import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { PARA_MAX_CHAR } from 'freshservice/constants/admin/discovery-hub';

export default class AdminDiscoveryHubGetInTouch extends Component {
    @tracked message;
    @service flashMessages;
    @service intl;
    @service fetch;
    paraMaxChar = PARA_MAX_CHAR;
    @tracked isSubmitBtnEnabled = true;

    @action
    reachOutToD42() {
        this.isSubmitBtnEnabled = false;
        let content = this.message?.trim();
        content = content || this.intl.t('fs.discovery_hub.get_in_touch.placeholder');
        this.fetch.request('cmdb/device42/proxy/get-in-touch', { method: 'POST', body: { content } })
        .then(() => this.flashMessages.success(this.intl.t('fs.discovery_hub.thanks_for_reaching_out')))
        .catch(() => this.flashMessages.danger(this.intl.t('fs.discovery_hub.unable_to_reach')))
        .finally(() => {
            this.args.onClose();
            this.isSubmitBtnEnabled = true;
        });
    }
}

