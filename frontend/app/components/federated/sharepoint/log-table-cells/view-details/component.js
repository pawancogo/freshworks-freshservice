import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';


export default class FederatedSharepointLogTableCellsViewDetailsComponent extends Component {

	@tracked showSyncDetailsModal = false;
	@tracked messagePort;

	get reactWidgetComponentMap() {
		return REACT_COMPONENTS_MAP['viewSharepointSyncDetails'];
	}

	get shouldDisableViewDetails(){
		// If the sync is failed or succeeded and there are no failed, added, modified or deleted documents, then disable the view details button
		let { docsFailed, docsAdded, docsModified, docsDeleted, status } = this.args.row;
		return (status === 'FAILED' || status === 'SUCCEEDED') && docsFailed <= 0 && docsAdded <= 0 && docsModified <= 0 && docsDeleted <= 0;
	}

	@action
	openSyncDetails() {
		this.showSyncDetailsModal = true;
	}

	@action
	eventLifecycleCallback() {
	}
}
