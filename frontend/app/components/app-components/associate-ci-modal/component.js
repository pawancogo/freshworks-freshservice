import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { ENTITY_TYPE_MAP } from 'freshservice/constants/d42';

export default class AppComponentsAssociateCiModalComponent extends Component {
    @service intl;

    get modalTitle() {
        return this.args.modalTitle;
    }

    @action updateSelectedIds(ids, entityType) {
        let associationToSend = {}
        if(this.args.isFromPO) {
            this.args.onCIAssociate?.(ids, entityType);
             return;
        }
        const entityKey = ENTITY_TYPE_MAP[entityType];
        
        // For create/edit contract page, send rich objects with names
        if (this.args.sendSelectedAsRecord) {
            // Transform simple IDs to rich objects for temporary display
            associationToSend[entityKey] = ids.map(el => ({
                ...el,
                type: entityKey
            }));

        } else {
            // For inventory tab, send simple IDs for immediate API call
            associationToSend[entityKey] = ids;
        }
        this.args.onCIAssociate?.(associationToSend, ids.length, entityType);
    }

    @action
    closeAssetModal() {
        this.args?.closeAssetModal?.();
    }
}