import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class SecondaryHeaderComponent extends Component {
	@service router;

	get tabs() {
		return ['agents', 'groups'];
	}

	get tabQueryParams() {
		if(this.args.workspace_id) {
			return { workspace_id: this.args.workspace_id };
		}
		return {};
	}

	get activeRoute() {
		return this.router.currentRouteName;
	}

}
