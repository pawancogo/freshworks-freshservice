import Component from '@glimmer/component';

import { reads } from 'macro-decorators';

export default class ModuleClientsListEmberTableComponentsPortalNameComponent extends Component {
	@reads('args.row.metadata.support_portal') portal;
}
