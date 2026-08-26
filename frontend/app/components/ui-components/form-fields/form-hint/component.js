import Component from '@glimmer/component';
import { typeOf } from '@ember/utils';

export default class DynamicFormForFormHintComponent extends Component {
	get fieldHintClass() {
		return this.args.hintId.substring(this.args.hintId.indexOf("_") + 1);
	}

	get hint() {
		return typeOf(this.args.hint) === 'string' ? {helpText: this.args.hint} : (this.args.hint || {});
	} 

}
