import Component from '@glimmer/component';
import { action, set } from '@ember/object';

export default class RadioFieldWithDescriptionComponent extends Component {

	@action
	update(model, property, value) {
		if(this.args.schema.fieldOptions.update) {
			this.args.schema.fieldOptions.update?.(model, property, value);
			return;
		}
		
		set(model, property, value);
	}

}
