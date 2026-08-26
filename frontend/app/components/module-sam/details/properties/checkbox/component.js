
import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class Checkbox extends Component {
    @service intl;

	get displayText() {
        return this.args.fieldValue
            ? this.intl.t('fs.common.yes')
            : this.intl.t('fs.common.no');
	}
}
