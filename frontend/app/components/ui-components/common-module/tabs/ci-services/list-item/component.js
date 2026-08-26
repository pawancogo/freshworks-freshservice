import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service  } from '@ember/service';

export default class EntityDetailsCiServicesListItem extends Component {
    @service currentUser;

    constructor() {
        super(...arguments);
    }

    get assetIcon() {
        if (this.args.type === 'ci') {
            return 'd42-assets';
        } else if (this.args.type === 'software') {
            return 'd42-software';
        } else {
            return 'd42-services';
        }
    }

    get linkedAsset() {
        return this.args.linkedAsset;
    }

    get assetUrl() {
        if(this.args.type === 'service') {
            return `/itam/core/businessservice/${this.linkedAsset.item_id}`;
        }
        if(this.args.type === 'software') {
            return `/itam/core/software/${this.linkedAsset.item_id}`;
        }
        const resourceType = this.linkedAsset.category;
        let path = '/itam/core/';
        switch(resourceType) {
            case 'Device':
                path += 'device';
                break;
            case 'Asset':
                path += 'asset';
                break;
            default:
                path += 'resource';
                break;
        }
        return `${path}/${this.linkedAsset.item_id}`;
    }

    get shouldHideLocation() {
        return this.args.type === 'service' || this.linkedAsset.category === 'Resource';
    }

    get descriptionFieldsConfig() {
        return {
            software: [
                {
                    translationKey: 'fs.tickets.assets.software_type',
                    fieldName: 'software_type',
                    capitalize: true
                },
                {
                    translationKey: 'fs.common.managed_by',
                    fieldName: 'item_agent_name'
                },
                {
                    translationKey: 'fs.common.managed_by_group',
                    fieldName: 'item_group_name'
                }
            ],
            default: [
                {
                    translationKey: 'fs.d42.associations-panel.associations.category',
                    fieldName: 'category'
                },
                {
                    translationKey: 'fs.d42.associations-panel.associations.department',
                    fieldName: 'item_department_name'
                },
                {
                    translationKey: 'fs.d42.associations-panel.associations.location',
                    fieldName: 'item_location_name'
                },
                {
                    translationKey: 'fs.d42.associations-panel.associations.used_by',
                    fieldName: 'item_user_name'
                }
            ]
        };
    }

    get descriptionFields() {
        const config = this.descriptionFieldsConfig;
        const fields = config[this.args.type] || config.default;
        if (this.shouldHideLocation) {
            return fields.filter(field => field.fieldName !== 'item_location_name');
        }
        return fields;
    }

    get entityModel() {
        return this.args.entityModel
    }

    get lastFieldIndex() {
        return this.descriptionFields.length - 1;
    }

    get allowAssetModification() {
        return !this.entityModel.archived;
    }

    get canFulfillSR() {
        return this.args.permissions.assets.edit && this.currentUser.hasAbility("manage_ci") && this.allowAssetModification;
     }

    @action
    onRemoveAsset() {
        this.args.onRemoveAsset(this.linkedAsset, this.args.type);
    }

    @action
    isDetachBtnDisabled() {
        const editPermission = this.args.permissions.assets.edit;
        if (this.canFulfillSR || (this.args.canViewCmdb && editPermission && this.allowAssetModification))
            return false;
        return true;
    }
}