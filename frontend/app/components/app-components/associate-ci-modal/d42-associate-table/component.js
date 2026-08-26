import Component from '@glimmer/component';
import { action } from '@ember/object';
import { pluralize } from 'ember-inflector';
import { inject as service } from '@ember/service';

export default class AppComponentsAssociateAssetsModalComponent extends Component {
    @service currentAccount;
    @service currentUser;

    getLocalStorageKey() {
        return `fs-d42-saved-columns-${this.currentAccount.id}`;
    }

    get d42TableProps() {
        
        const baseProps = {
            selectedRecords: this.args.associatedCisAndServicesIds,
            includeRequesterTab: true,
            accountId: this.currentAccount.id,
            isRenderingAsIframe: this.args.isRenderingAsIframe || false
        };

        // If called from Purchase Order, send isFromPO and selectedItem
        if (this.args.isFromPO) {
            return {
                includeRequesterTab: false,
                accountId: this.currentAccount.id,
                isFromPO: true,
                selectedItem: this.args.selectedItem,
                hideTabs: true,
                hideDropdown: true,
            };
        }

        // If called from Contracts, send contract-specific props
        if (this.args.isFromContracts) {
            const contractProps = {
                includeRequesterTab: false,
                accountId: this.currentAccount.id,
                hideTabs: true,
                hideDropdown: false,
                isRenderingAsIframe: this.args.isRenderingAsIframe || false
            };
            
            // Add sendSelectedAsRecord prop if it's from create/edit contract page
            if (this.args.sendSelectedAsRecord) {
                contractProps.sendSelectedAsRecord = true;
            }
            
            return contractProps;
        }

        // Default behavior for tickets - send requester details if available
        const props = { ...baseProps };
        
        if (this.args.requester && this.args.requester.id) {
            let isCurrentUser = this.currentUser.userId === this.args.requester.id;
            props.requesterDetails = {
                id: this.args.requester.id,
                name: this.args.requester.name,
                isCurrentUser
            };
        } else {
            props.includeRequesterTab = false;
        }
        
        return props;
    }

    @action
    individualMessageCallBack(eventData) {
        switch(eventData.action) {
            case 'closeAssociationView': {
                this.args.closeAssetModal?.();
                break;
            }
            case 'selectedRecords': {
                this.args.updateSelectedIds?.(eventData.payload.ids, eventData.payload.entity);
                break;
            }
            case 'columnCustomized': {
                let localConfig = {};
                let localKey = this.getLocalStorageKey();
                let localSaveColumnsConfig = localStorage.getItem(localKey);
                if(localSaveColumnsConfig) {
                    localConfig = JSON.parse(localSaveColumnsConfig);
                }
                localConfig[pluralize(eventData.payload.entity)] = eventData.payload.columns;
                
                localStorage.setItem(localKey, JSON.stringify(localConfig));
                break;
            }
            // eslint-disable-next-line default-case
        }
    }
}
