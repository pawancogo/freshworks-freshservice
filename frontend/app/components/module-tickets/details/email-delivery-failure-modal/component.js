import Component from '@glimmer/component';
import { computed } from '@ember/object';
export default class ModuleTicketsDetailsEmailDeliveryFailureModalComponent extends Component {

	emailRecipientsType = ['to', 'cc', 'bcc'];

	@computed('args.errorListTask.last.value')
	get hasNoFailures() {
		return this.args.errorListTask?.last?.value && !this.args.errorListTask.last.value.length;
	}

	/**
	 * Iterates through list of objects and generates an array of values for the specified key
	 * @param {Array} list - List of failures
	 * @param {string} key - Values of a specific key
	 * @return {Array} - Values of specific key from error list
	*/
	getValuesFromList(list, key) {
		//Using Set as we need to show only unique email id's in the reciepients list
		return [...new Set(list.map(item => item[key]))];
	}

}
