import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';

export default class AgentGroupsComponent extends Component {
	@service currentAccount;
	@service agentsGroups;
	@service store;

	@tracked groupOptions = this.agentsGroups.groups.filterBy('workspaceId', Number(this.args.workspaceModel.id));
	@tracked isMemberOf = true;
	@tracked memberGroups = this.args.memberGroups || [];
	@tracked observerGroups = this.args.observerGroups || [];
	@tracked selectedGroups = [...this.memberGroups, ...this.observerGroups];

	isMemberGroupRemoved;
	@tracked removedGroup;

	get isOcsEnabled() {
		return this.currentAccount.hasFeature('oncall_scheduling');
	}

	get disableAddBtn() {
		return this.args.showAsDisabled || this.selectedGroups.length === 0;
	}

	@action
	onGroupSelect(model, property, values) {
		this.selectedGroups = values;
	}

	@action
	setGroupsValue() {
		this.resetGroupOptions(this.selectedGroups);
	}

	resetGroupOptions(neglectGroups) {
		if(neglectGroups.length > 0) {
			this.groupOptions = this.groupOptions.filter(group => {
				return !neglectGroups.find(neglectGroup => group.id === neglectGroup.id);
			});
			this.selectedGroups = [];
		}
	}

	@action
	addGroups() {
		if(this.isMemberOf) {
			this.memberGroups = this.memberGroups.concat(this.selectedGroups);
		} else {
			this.observerGroups = this.observerGroups.concat(this.selectedGroups);
		}
		this.args.onGroupsAddOrChange(this.memberGroups, this.observerGroups);
		this.resetGroupOptions(this.selectedGroups);
	}

	@action
	onGroupRemove(isMemberGroup, removedGroup) {
		this.isMemberGroupRemoved = isMemberGroup;
		this.removedGroup = removedGroup;
		if(this.args.showGroupRemovalConfirmation) {
			this.args.showGroupRemovalConfirmation(true);
		} else {
			this.removeGroupFromWS();
		}
	}

	@action
	removeGroupFromWS() {
		if(this.isMemberGroupRemoved) {
			this.memberGroups = this.memberGroups.filter(group => group.id != this.removedGroup.id);
		} else {
			this.observerGroups = this.observerGroups.filter(group => group.id != this.removedGroup.id);
		}
		this.groupOptions = this.groupOptions.concat(this.removedGroup);
		this.args.onGroupsAddOrChange(this.memberGroups, this.observerGroups);
		this.args.showGroupRemovalConfirmation?.(false);
	}

	@action
	onMemberGroupConvert(convertedGroup) {
		this.memberGroups = this.memberGroups.filter(group => group.id != convertedGroup.id);
		this.observerGroups = this.observerGroups.concat(convertedGroup);
		this.args.onGroupsAddOrChange(this.memberGroups, this.observerGroups);
	}

	@action
	onObserverGroupConvert(convertedGroup) {
		this.observerGroups = this.observerGroups.filter(group => group.id != convertedGroup.id);
		this.memberGroups = this.memberGroups.concat(convertedGroup);
		this.args.onGroupsAddOrChange(this.memberGroups, this.observerGroups);
	}
}
