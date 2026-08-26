
import Component from '@glimmer/component';

export default class Url extends Component {

	get linkUrl() {
        return this.args.field.custom
            ? this.args.fieldValue
            : `/itil/vendors/${this.args.model.publisherId}`;
	}
}
