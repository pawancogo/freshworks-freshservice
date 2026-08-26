import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { calculateDropdownField } from 'freshservice/utils/common';

/**
 * This component is used to display impacted services field in table
 */

 const MINUS_LEFT = 20;
export default class ModulePostIncidentReportsImpactedServices extends Component {
	@reads('args.row.impactedServices') services;
	@reads('currentUser.isRtl') isRtl;

	@service currentUser;

	get firstService() {
		return this.services[0];
	}

	get hasMoreServices() {
		return this.servicesCount > 1;
	}

	get servicesCount() {
		return this.services?.length;
	}

	@action
	calculatePosition(trigger, content) {
		return calculateDropdownField(trigger, content, this.isRtl, MINUS_LEFT);
	}
}
