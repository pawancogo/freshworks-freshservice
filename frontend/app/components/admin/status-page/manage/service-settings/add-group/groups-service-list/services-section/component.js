import Component from '@glimmer/component';
import { reads } from 'macro-decorators';

export default class StatusPageServiceSettingsAddGroupServicesList extends Component {
    @reads('args.isServiceAdded') isServiceAdded;

    get isServices() {
        return this.args.services?.length > 0;
    }

    get formScope() {
        if(this.args.formScope) return this.args.formScope;
		return { showErrorMessage: true };
	}

    get shouldAddService() {
        return !(this.isServiceAdded || this.args.isEdit);
    }

}