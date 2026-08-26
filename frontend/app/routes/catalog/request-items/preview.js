import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';
import { RTL_LANGUAGES } from 'freshservice/constants/admin/itom/oncall-schedules';

export default class CatalogRequestItemsPreview extends Route {
    @service intl;
    @service store;
    @service flashMessages;
    @service currentAccount;
    @service currentUser;
    @service router;

    direction;

    beforeModel(transition) {
        let hasAccess = this.currentAccount.hasFeature('service_catalog')
            && this.currentUser.hasAbility('edit_service_catalog', this.currentAccount.currentWorkspaceId);

        if (!hasAccess) {
            transition.abort();
            openUrl('admin_home');
        }

        let langParam = this.router.location.getURL().split('lang=')[1];
        if(langParam) {
            this.direction = RTL_LANGUAGES.indexOf(langParam) > -1 ? 'rtl' : 'ltr';
        }
    }

    async model(params) {
        let item = await this.store.findRecord('service-item', params.item_id, {
            reload: true,
            adapterOptions: { preview: params.preview, lang: params.lang }
        }).catch(() => {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        });
        return { item, dir: this.direction }
    }
}