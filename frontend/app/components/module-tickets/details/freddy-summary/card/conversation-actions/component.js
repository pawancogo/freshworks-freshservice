import Component from "@glimmer/component";
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

// constants
import { FREDDY_SUMMARY_CONVO_TYPE } from 'freshservice/constants/tickets/conversation';

export default class ModuleTicketsDetailsFreddySummaryConversationActionsComponent extends Component {
	@service currentUser;

	get isRTL() {
		return this.currentUser.isRtl;
	}

	get ticketModel() {
		return this.args.ticketModel;
	}

	get showConvActions() {
		return this.filteredActionsList.length > 0;
	}

	get filteredActionsList() {
		return (this.args.actionsList ?? []).filter(action => action.privilege);
	}

	@action
	quickAccessMenuActions(action, dropdownElement) {
		switch (action) {
			case 'forward':
			case 'note':
				this.openConversationEditor(action);
				break;

			case 'edit':
				this.args.editAction();
				break;

			case 'delete':
				this.args.deleteAction();
				break;

			case 'regenerate':
				this.args.openEditorAndFetchSummary(true, false);
				break;
		}

		dropdownElement.actions.close();
	}

	@action
	openConversationEditor(editorType) {
		let params = {
			editorType,
			replaceOpenedEditor: true,
			dataHash: { 
				data: this.ticketModel.summary
			},
			parentType: FREDDY_SUMMARY_CONVO_TYPE
		}
		this.args.showConversationEditor(params);
	}
}
