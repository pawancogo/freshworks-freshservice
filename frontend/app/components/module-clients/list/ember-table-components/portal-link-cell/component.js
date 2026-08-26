import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { getDomain } from 'freshservice/utils/common';

export default class ModuleClientsListEmberTableComponentsPortalLinkComponent extends Component {
	@reads('args.row.metadata.support_portal') portal;

	get domain() {
		return getDomain(this.portal.portal_url);
	}
}
