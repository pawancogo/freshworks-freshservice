import Component from '@glimmer/component';
import { cached } from '@glimmer/tracking';
import { task, timeout } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { pluralize } from 'ember-inflector';
import { openUrl } from 'freshservice/utils/common';
import { action } from '@ember/object';

import {
	ADD_MODAL_PROPERTIES, ENTITY_TYPE
} from 'freshservice/constants/relationship-map';
import { SERVICE_TYPE_REF_MAX, SERVICE_TYPE_REF_MIN } from 'freshservice/constants/services/common';

import translatePaths from 'freshservice/utils/translate-path-value';

export default class RelationshipSidePanes extends Component {
	@service intl;
	@service fetch;
	@service router;
	@service currentAccount;
	@service currentUser;
	@service flashMessages;

	constructor() {
		super(...arguments);
		translatePaths(ADD_MODAL_PROPERTIES, this.intl);
	}

	// cached getters - for api calls 
	@cached
	get nodeTypes() {
		let res;
		return this.fetch.request(ADD_MODAL_PROPERTIES.ASSET_TYPE_URL).then( (asset_resp) => {
			ADD_MODAL_PROPERTIES.ENTITY_TYPES.map(node=>{					
				if(this.isMSPEnabled &&(node.value === ENTITY_TYPE.REQUESTER || node.value === ENTITY_TYPE.DEPARTMENT) ){
					node.name=node.name_msp;
					node.namePlural=node.namePlural_msp
				}
			})
			res = {
				entityTypes: ADD_MODAL_PROPERTIES.ENTITY_TYPES.filter( entity => entity.value != ENTITY_TYPE.SOFTWARE ),
				assetTypes: [ADD_MODAL_PROPERTIES.DEFAULT_ASSET_NODE_TYPE, ...asset_resp.asset_types],
				defaultAssetType: ADD_MODAL_PROPERTIES.DEFAULT_ASSET_NODE_TYPE,
			}
			res.entityTypes.push(ADD_MODAL_PROPERTIES.ENTITY_TYPES.find(entity => entity.value == ENTITY_TYPE.SOFTWARE));
			res.softwareTypes = [ADD_MODAL_PROPERTIES.DEFAULT_SOFTWARE_NODE_TYPE, ...ADD_MODAL_PROPERTIES.SOFTWARE_STATUS_LIST];
			res.defaultSoftwareType = ADD_MODAL_PROPERTIES.DEFAULT_SOFTWARE_NODE_TYPE;
			return res;
		});
	}

	@cached
	get relationshipTypes() {
		return this.fetch.request(ADD_MODAL_PROPERTIES.RELATIONSHIP_TYPE_URL)
			.then((data) => {
				return data.relationship_types;
			})
	}
	
	get isMSPEnabled(){
		return this.currentAccount.hasFeature('msp_plugin');
	}

	get showNewRelationship() {
		return !this.args.currentNodeData.gray_out && !this.args.currentNodeData.forbidden && this.currentUser.hasAbility('manage_ci');
	}

	/*
		This method is used to check bulk save api status.
	*/
	checkAddBulkApiStatus (statusJobUrl) {
		return this.fetch.request(statusJobUrl)
			.then(response => response)
			.catch(() => {
				this.args?.toggleProgressLoader?.(false);
				this.flashMessages.danger(this.intl.t('fs.assets.relationship_map.add_modal.error_message'));
				this.args.reloadRelationshipMap();
				return {
					error: true
				};
			});
	}

	/*
		This method is used to check whether the asset is type of service and
		also checks for sub service types like (IT Service, Support Service, Business Service...)
	*/
	isServiceTypeAsset(assetTypeRefId) {
		return assetTypeRefId >= SERVICE_TYPE_REF_MIN && assetTypeRefId <= SERVICE_TYPE_REF_MAX;
	}

	/*
		This method is used to start polling on relationship add save.

		The method is defined here instead of add-relationships component as the polling should 
		continue even after we close the model
	*/
	@(task(function* (statusJobUrl, selectedNodeType) {
		let nodeCount, res,

			namePlural = selectedNodeType.option
				? selectedNodeType.namePlural
				: this.intl.t('fs.common.assets'),

			name = selectedNodeType.option
				? selectedNodeType.name
				: this.intl.t('fs.common.asset');

		res = yield this.checkAddBulkApiStatus(statusJobUrl)

		while(res.status === ADD_MODAL_PROPERTIES.BULK_API_STATUS.IN_PROGRESS || res.status === ADD_MODAL_PROPERTIES.BULK_API_STATUS.QUEUED) {
			yield timeout(ADD_MODAL_PROPERTIES.BULK_API_POLLING_INTERVAL);
			res = yield this.checkAddBulkApiStatus(statusJobUrl);
		}

		if (res.status === ADD_MODAL_PROPERTIES.BULK_API_STATUS.FAILED ) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'), {timeout: 5000});
			this.args?.toggleProgressLoader?.(false);
		} else if(res.status === ADD_MODAL_PROPERTIES.BULK_API_STATUS.SUCCESS || res.status === ADD_MODAL_PROPERTIES.BULK_API_STATUS.PARTIAL) {

			nodeCount = res.relationships.length;
	
			this.args.reloadRelationshipMap();
	
			this.flashMessages.success(this.intl.t('fs.assets.relationship_map.add_modal.success_message',
				{
					current_node_name: this.args.currentNodeData.name,
					node_count: nodeCount,
					to_nodes: nodeCount > 1 
						? namePlural.toLowerCase()
						: name.toLowerCase()
				}),
				{ timeout: 5000 }
			);
			this.args?.toggleProgressLoader?.(false);
		}

	})) openAddStatusPoll;

	@action
	navigateToModule(id, type, assetTypeRefId) {
		if ( type === ENTITY_TYPE.SOFTWARE ) {
			openUrl(`a/${pluralize(type)}`, id, true);
		} else if(this.isServiceTypeAsset(assetTypeRefId) && this.router.currentRoute?.name === 'services.relationship-map') {
			openUrl(`a/${pluralize(ENTITY_TYPE.SERVICE)}`, id, true);
		} else {
			openUrl(pluralize(type), id, true);
		}
	}
}
