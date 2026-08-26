import Component from '@glimmer/component';

export default class AppComponentsAssociationsDetachModal extends Component {
	get model() {
		return this.args.model;
	}

	get targetUrl() {
		return `${this.args.config.urlBasePath}/${this.model.id}`;
	}

	get statusText() {
		return this.model.statusNameText || this.model.statusName || this.model.poStatus;
	}
}