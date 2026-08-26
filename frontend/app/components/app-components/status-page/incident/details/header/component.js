import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { getActualDisruptionId } from 'freshservice/utils/status-page';

export default class AppComponentsStatusPageIncidentDetailsHeaderComponent extends Component {

	@reads('args.statusPage') statusPage;
	@reads('args.statusIncident') statusIncident;

	get statusPagePublicURL() {
		const disruptionId = getActualDisruptionId(this.statusIncident?.id);
		return `${this.statusPage?.publicURL}/incidents/${disruptionId}`;
	}
	
	get humanDisplayText() {
		return `${this.statusIncident.humanDisplayId} | ${this.statusPage?.name}`;
	}
}
