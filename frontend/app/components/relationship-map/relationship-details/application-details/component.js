import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';

export default class RelationshipDetails extends Component {
	@service currentAccount;
	@service store;
	@tracked descriptionLimit = 100;
	@tracked descriptionElipsis = true;

	constructor() {
		super(...arguments);
		this.loadSoftwareDirectoryDetails();
	}
	
	@action
	viewMoreDescription(){
		this.descriptionLimit = this.descriptionLimit == 100 ? 2500 : 100;
		this.descriptionElipsis = this.descriptionElipsis ? false : true;
	}

	get productDirectoryIntegration() {
		return this.currentAccount.hasAnyFeature('saas_app_management', 'saas_app_management_trial');
	}

	loadSoftwareDirectoryDetails() {
		const sam = this.args.nodeDetails;
		let loadedSoftwareIds = sam.store
			.peekAll('software')
			.map(a => parseInt(a.id));
		if (!this.productDirectoryIntegration || !sam.directoryRefId) {
			return;
		}
		if( sam.directoryRefId && loadedSoftwareIds.indexOf(sam.directoryRefId) == -1) {
			this.store.queryRecord('software', {
				'directory_ref_ids': [sam.directoryRefId]
			});
		}
	}

}
