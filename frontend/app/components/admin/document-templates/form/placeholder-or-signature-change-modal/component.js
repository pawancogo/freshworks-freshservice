import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class AdminDocumentTemplatesFormPlaceholderOrSignatureChangeModalComponent extends Component {

	@service documentTemplates;

	@tracked markServiceItemAsDraft = true;

	@action
	onToggleChange(isEnabled) {
		this.markServiceItemAsDraft = isEnabled;
	}
}
