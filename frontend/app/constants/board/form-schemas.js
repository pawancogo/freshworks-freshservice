const TICKET_COLUMN_GROUP = (moduleFieldsService) => {
	return [
		{ id: '1', label: moduleFieldsService.getModuleFieldLabel('status', 'ticket')}
	]
};

//Is mostly a subset of NEW_VIEW_FORM_SCHEMA for now - in future phases there will be more fields specific to kanban
const NEW_BOARD_FORM_SCHEMA = (agentGroupService, currentUserService, moduleFieldsService, workspaceData) => {
	let hasAccessForGroups = currentUserService.groups;
	let groups = [];

	if(hasAccessForGroups.length) {
		groups = agentGroupService.groups.filter(group => {
			if(hasAccessForGroups.includes(+group.id)) {
				return group;
			}
		}).map(group => ({ id: group.id, name: group.name }));
	}

	let visibilityField = {
		label: 'fs.solutions.folder.form.visibility_label',
		name: 'visibility',
		optionValuePath: 'id',
		optionLabelPath: 'label',
		inputType: 'radio-dependent-field',
		fieldClasses: 'board-visibility',
		editable: true,
		getChoices: [
			{ id: '3', label: 'fs.common.myself' },
			{ id: '1', label: 'fs.common.all_agents' },
			{ id: '2', label: 'fs.common.agents_in_group', dependentIds: { field: ['groupId'] } }
		],
		fields: [
			{
				label: 'fs.common.groups',
				name: 'groupId',
				id: 'groupId',
				getChoices: currentUserService.isAdmin ? agentGroupService.groups.map(group => ({ id: group.id, name: group.name })) : groups,
				optionValuePath: 'id',
				optionLabelPath: 'name',
				optionTargetPath: 'groups',
				placeholder: 'fs.common.placeholders.group',
				inputType: 'power-select-dependent-field',
				fieldClasses: 'visibility-groups',
				editable: true,
				renderInPlace: true,
				required: true
			}
		]
	};

	let formSchema = {
		fields: [{
			name: 'name',
			label: 'fs.kanban_board.create_board_modal.board_name',
			inputType: 'text-field',
			editable: true,
			required: true,
			fieldClasses: 'board-name',
			placeholder: 'fs.common.placeholders.board_name',
			autocomplete: 'off'
		},
		{
			name : 'columnType',
			label : 'fs.kanban_board.create_board_modal.based_on',
			inputType : 'power-select-field',
			optionValuePath: 'id',
			optionLabelPath: 'label',
			editable       : false,
			renderInPlace  : true,
			fieldClasses: 'board-disabled-field',
			getChoices: TICKET_COLUMN_GROUP(moduleFieldsService)
		}]
	};

	if(currentUserService.hasAbility('manage_agents')) {
		if(workspaceData?.type === 'global'){ // all agents in the account
			visibilityField.getChoices[1] = { id: '1', label: workspaceData.label, translated: true };
		}
		else if(workspaceData?.type === 'local'){ // all agents in selected workspace
			visibilityField.getChoices[1] = { id: '4', label: workspaceData.label, translated: true };
		}
		else if(workspaceData?.type === 'multi_local'){ // all agents in selected workspace
			visibilityField.getChoices[1] = { id: '5', label: workspaceData.label, translated: true };
		}

		formSchema.fields.splice(1, 0, visibilityField);
	}

	return formSchema;
};

export {
	NEW_BOARD_FORM_SCHEMA
};
