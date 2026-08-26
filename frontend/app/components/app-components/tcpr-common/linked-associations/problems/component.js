import { inject as service } from '@ember/service';
import LinkedModuleComponent from 'freshservice/Class/components/tcpr/module-linked-associations';

/**
 * This component is used to list all the associated problems for the passed TCPR model
 */
export default class AppComponentsLinkedProblemsComponent extends LinkedModuleComponent {
	@service currentUser;

	get restrictLink() {
		return !this.currentUser.hasAbility('view_problems');
	}

	constructor() {
		const options = {
			associatedModuleAction: 'fetchProblems',
			moduleName: 'problem'
		};
		super(options, ...arguments);
		this.fetchAssociatedItems.perform();
	}
}
