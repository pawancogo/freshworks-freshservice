import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class AdminModuleWorkspacesMigrateMapAgentGroups extends Component {
	@service store;
	@service flashMessages;
	@service intl;

	@tracked sourceWorkspaces = this.args.sourceWorkspaces;
	@tracked targetWorkspaces = this.args.targetWorkspaces;
	@tracked sourceWorkspace;
	@tracked targetWorkspace;
	@tracked remainingTargetWorkspaces;
	@tracked model;
	@tracked sourceGroups;
	@tracked targetGroups;
	@tracked mappedGroups;
	@tracked isEditMappingMode;
	@tracked errors = {};

	@task(function* () {
		const agentMappings = yield this.store.findAll('migrate-agent-workspace-mapping');
		this.mappedGroups = agentMappings;
		this.remainingTargetWorkspaces = this.getRemainingWorkspaces();
		return yield agentMappings;
	}).drop()
	fetchWorkspaceGroups;

	constructor() {
		super(...arguments);
		this.store.peekAll('migrate-agent-workspace-mapping');
		this.sourceWorkspace = this.sourceWorkspaces[0];
		this.fetchWorkspaceGroups.perform();
	}

	getRemainingWorkspaces() {
		const existingWS = this.mappedGroups.reduce((acc, curr) => {
			if(!curr.id) {
				return [...acc];
			}
			return [...acc, curr.targetWorkspace.get('id')];
		} , []);
		const remainingWS = this.targetWorkspaces.filter((tw) => !existingWS.includes(tw.id));
		return remainingWS;
	}

	get remainingSourceGroups() {
		const existingSourceGroups = this.model.groupMappings.map((mapping) => mapping.sourceGroup.get('id'));
		return this.sourceGroups.filter((group) => !existingSourceGroups.includes(group.id));
	}

	get remainingTargetGroups() {
		return this.targetGroups.map((group) => group);
	}

	@action
	async onClickAddNewRelation() {

		const newMapping = this.store.createRecord('migrate-agent-group-mapping',
				{});

		const groupMappings = await this.model.groupMappings;

		groupMappings.pushObject(newMapping);
	}

	@action
	setTargetGroup(index, group, newGroup) {
		group.targetGroup = newGroup;
		const newErrors = {
			...this.errors
		}
		newErrors['group_mappings'] = [...(newErrors['group_mappings'] || [])];
		delete newErrors['group_mappings']?.[index]?.target_group_field;
		this.errors = { ...newErrors };
	}

	@action
	setSourceGroup(index, group, newGroup) {
		group.sourceGroup = newGroup;
		const newErrors = {
			...this.errors
		}
		newErrors['group_mappings'] = [...(newErrors['group_mappings'] || [])];
		delete newErrors['group_mappings']?.[index]?.source_group_field;
		this.errors = newErrors;
	}

	@action
	setTargetWorkspace(newWorkspace) {
		this.targetWorkspace = newWorkspace;
		this.model.targetWorkspace = newWorkspace;
		const groups = this.store.peekAll('group');

		this.sourceGroups = groups.filter(
				(group) => group.workspaceId == this.sourceWorkspace.id);
		this.targetGroups = groups.filter(
				g => g.workspaceId == this.targetWorkspace.id);

		const newErrors = {
			...this.errors
		}
		delete newErrors['target_workspace_field'];
		this.errors = newErrors;
	}

	@action
	removeGroupMapping(groupMapping) {
		groupMapping.deleteRecord();
	}

	@action
	openAGMappingModal() {
		this.isEditMappingMode = false;
		// IT by default for now
		this.model = this.store.createRecord('migrate-agent-workspace-mapping', {});
		this.sourceWorkspace = this.sourceWorkspaces[0];
		this.model.sourceWorkspace = this.sourceWorkspace;
		this.targetWorkspace = null;
		this.sourceGroups = [];
		this.targetGroups = [];
		this.args.openAGMappingModal();
	}

	get targetWorkspaceError() {
		return this.errors['target_workspace_field'];
	}

	get groupMappingErrorObj() {
		return this.errors?.['group_mappings'];
	}

	validateAGMappingForm() {
		this.errors = {};
		if(this.model.targetWorkspace.get('isEmpty') !== false) {
			this.errors['target_workspace_field'] = 'fs.validation.required';
			return;
		}
		const currentMappings = this.model.groupMappings.filter(
				(mapping) => !mapping.isDeleted);

		if (currentMappings.length === 0) {
			this.errors['group_mappings'] = 'fs.workspaces.migrate.atleast_one_mapping';
			// 0 groups assigned
			this.errors['is_null_group_mapping'] = true;
			return;
		}

		currentMappings.forEach((mapping, index) => {
			const sourceId = mapping.sourceGroup.get('id');
			const targetId = mapping.targetGroup.get('id');

			if ((!sourceId || !targetId)) {
				if (!this.errors.group_mappings) {
					this.errors.group_mappings = [];
				}
				this.errors['group_mappings'][index] = {};
			}

			if (!sourceId) {
				this.errors['group_mappings'][index].source_group_field = 'fs.validation.required';
			}
			if (!targetId) {
				this.errors['group_mappings'][index].target_group_field = 'fs.validation.required';
			}
		});
	}

	@action
	onClickSaveMapping() {
		this.validateAGMappingForm();
		if(this.errors['target_workspace_field'] || this.errors['group_mappings']) {
			if(this.errors['is_null_group_mapping']) {
				this.flashMessages.warning(this.intl.t(this.errors['group_mappings']));
				return;
			}
			this.flashMessages.warning(this.intl.t('collab_widget.email.mandatory_fields_cannot_be_blank'))
			return;
		}
		this.model.save().then(() => {
			this.model.groupMappings.toArray().forEach((mapping) => {
				mapping?.unloadRecord();
			});
			this.model.rollbackAttributes();
			this.fetchWorkspaceGroups.perform();
			this.closeAddMappingModal();
			this.errors = {};
		});
	}

	@action
	editMapping(value) {
		this.model = value;
		this.isEditMappingMode = true;
		const groups = this.store.peekAll('group');
		this.sourceGroups = groups.filter(
				(group) => group.workspaceId == value.sourceWorkspace.get('id'));
		this.targetGroups = groups.filter(
				g => g.workspaceId == value.targetWorkspace.get('id'));
		this.args.openAGMappingModal();
	}

	@action
	deleteMapping(value) {
		const agMappingToDelete = value;
		agMappingToDelete?.groupMappings?.forEach((mapping) => mapping?.unloadRecord());
		agMappingToDelete.deleteRecord();
		agMappingToDelete.save().then(async () => {
			this.mappedGroups = await this.store.peekAll('migrate-agent-workspace-mapping');
			this.remainingTargetWorkspaces = this.getRemainingWorkspaces();
		});
	}

	@action
	closeAddMappingModal(e) {
		this.isEditMappingMode = false;
		this.args.closeAddMappingModal(e);
	}

	@action
	onClickCancelModal(model, e) {
		if (!this.isEditMappingMode) {
			model.unloadRecord();
		} else {
			model.rollbackAttributes();
			// rollback relationships.
			model.groupMappings.toArray().forEach((a) => a.rollbackAttributes());
		}
		this.remainingTargetWorkspaces = this.getRemainingWorkspaces();
		this.closeAddMappingModal(e);
		this.isEditMappingMode = false;
	}
}
