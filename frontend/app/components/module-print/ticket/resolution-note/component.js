import Component from '@glimmer/component';

import { inject as service } from '@ember/service';

export default class ModulePrintResolutionNote extends Component {

	@service('tickets') ticketsService;

	get brHidesResolutionNote() {
		return this.ticketsService.dynamicNFSFields?.fields['resolution_notes_data']?.fieldState.hidden;
	}
}