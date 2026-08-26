import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import {NON_PIR_SEARCH_QUERY, NON_PIR_QUERY_HASH} from 'freshservice/constants/post-incident-reports/list';

export default class ModulePostIncidentReportsCreate extends Component {
	nonPirSearchQuery = NON_PIR_SEARCH_QUERY;
	nonPirQueryHash = NON_PIR_QUERY_HASH;
	
	@tracked selectedMI = null;

	@service router;

	get disableProceed() {
		return !this.selectedMI;
	}

	@action
	createPostIncidentRecord() {
		if(this.selectedMI) {
			this.router.transitionTo('tickets.show.post-incident-report.new', this.selectedMI.display_id);
		}
	}
}
