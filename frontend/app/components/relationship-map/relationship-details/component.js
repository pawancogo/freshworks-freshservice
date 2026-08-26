import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { ENTITY_TYPE } from 'freshservice/constants/relationship-map';

export default class RelationshipDetails extends Component {

	@service intl;
	@service currentAccount;
	@service fetch;
	@service store;
	@service flashMessages;
	@tracked nodeDetails = {};

	constructor() {
		super(...arguments);
		this.fetchDetailsData();
	}

	get componentName(){
		return this.args.currentNodeData.type === ENTITY_TYPE.AGENT ? ENTITY_TYPE.REQUESTER : this.args.currentNodeData.type;
	}

	get isMSPEnabled(){
		return this.currentAccount.hasFeature('msp_plugin');
	}

	get detailsTitle(){
		let nodeType,nodevalue,currentNode;
		currentNode=this.args.currentNodeData;
		nodevalue = currentNode.type;
		if (currentNode.type === ENTITY_TYPE.REQUESTER && this.isMSPEnabled)
			nodeType =  this.intl.t('fs.modules.Contact');
		else if (currentNode.type === ENTITY_TYPE.SOFTWARE)
			nodeType = this.intl.t('fs.applications.list.software');
		else {
			if (currentNode.type === ENTITY_TYPE.DEPARTMENT && this.isMSPEnabled)
				nodevalue =  'department_msp';
			nodeType = this.intl.t(`fs.common.${nodevalue}`);
		}
		return this.intl.t('fs.assets.relationship_map.details_modal.node_details_title', {node_type: nodeType});
	}

	get nodeDetailsFetchUrl(){
		return `relationships/${this.args.currentNodeData.type}s/${this.args.currentNodeData.id}`;
	}

	get haveNodeDetails() {
		return Object.keys(this.nodeDetails).length > 0;
	}

	fetchDetailsData(){
		if ( this.args.currentNodeData.type === ENTITY_TYPE.SOFTWARE ) {
			return this.store.findRecord('sam', this.args.currentNodeData.id).then( (data) => {
				this.nodeDetails = data;
			});
		}
		return this.fetch.request(this.nodeDetailsFetchUrl)
		.then((data) => {
			this.nodeDetails = data;
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.assets.relationship_map.details_modal.error'), { timeout: 5 * 1000 });
		});
	}

}
