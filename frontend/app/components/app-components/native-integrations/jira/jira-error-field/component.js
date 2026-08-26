import Component from '@glimmer/component';
export default class JiraErrorField extends Component {
	get errorModel() {
		return this.args.errorModel;
	}

	 get fieldName() {
		return this.args.fieldName;
	}
}