import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { getActualDisruptionId } from 'freshservice/utils/status-page';

export default class AppComponentsStatusPageMaintenanceDetailsHeaderComponent extends Component {
	
	@service currentAccount;
	
	@reads('args.statusPage') statusPage;
	@reads('args.statusMaintenance') statusMaintenance;

	get statusPagePublicURL() {
		const disruptionId = getActualDisruptionId(this.statusMaintenance.id);
		return `${this.statusPage?.publicURL}/incidents/${disruptionId}`;
	}
	get humanDisplayText() {
		return `${this.statusMaintenance.humanDisplayId} | ${this.statusPage?.name}`;
	}
}
