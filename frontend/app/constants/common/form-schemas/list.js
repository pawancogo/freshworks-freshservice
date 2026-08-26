const viewNameField = {
	name: 'name',
	label: 'fs.common.view_name',
	inputType: 'text-field',
	editable: true,
	required: true,
	placeholder: 'fs.common.placeholders.view_name',
	autocomplete: 'off'
}

const LIST_VIEW_ACTIONS_FORM_SCHEMA = (currentUserService, groups, workspaceData, config) => {
	let visibilityField = {
		label: 'fs.solutions.folder.form.visibility_label',
		name: 'visibility',
		optionValuePath: 'id',
		optionLabelPath: 'label',
		inputType: 'radio-dependent-field',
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
				getChoices: groups,
				optionValuePath: 'id',
				optionLabelPath: 'name',
				optionTargetPath: 'groups',
				placeholder: 'fs.form.dropdown.select',
				inputType: 'power-select-dependent-field',
				editable: true,
				renderInPlace: true,
				required: true
			}
		]
	};

	if(config?.permissions?.visibleToOptions) {
		visibilityField.getChoices = visibilityField.getChoices.filter((level) => config.permissions.visibleToOptions.includes(+level.id))
	}

	let formSchema = {
		fields: [viewNameField]
	};

	if(config?.permissions?.canShareView || currentUserService.hasAbility('manage_agents')) {
		if(workspaceData?.type === 'global'){ // all agents in the account
			visibilityField.getChoices[1] = { id: '1', label: workspaceData.label, translated: true };
		}
		else if(workspaceData?.type === 'local'){ // all agents in selected workspace
			visibilityField.getChoices[1] = { id: '4', label: workspaceData.label, translated: true };
		}
		else if(workspaceData?.type === 'multi_local'){ // all agents in selected workspace
			visibilityField.getChoices[1] = { id: '5', label: workspaceData.label, translated: true };
		}

		formSchema.fields.push(visibilityField);
	}

	return formSchema;
};

const LIST_VIEW_ACTIONS_WITHOUT_AGENT_IN_GROUPS = (currentUserService) => {
	let visibilityField = {
		label: 'fs.solutions.folder.form.visibility_label',
		name: 'visibility',
		optionValuePath: 'id',
		optionLabelPath: 'label',
		inputType: 'radio-dependent-field',
		editable: true,
		getChoices: [
			{ id: '3', label: 'fs.common.myself' },
			{ id: '1', label: 'fs.common.all_agents' }
		]
	};

	let formSchema = {
		fields: [viewNameField]
	};

	if(currentUserService.hasAbility('manage_agents')) {
		formSchema.fields.push(visibilityField);
	}

	return formSchema;
}

export { LIST_VIEW_ACTIONS_FORM_SCHEMA, LIST_VIEW_ACTIONS_WITHOUT_AGENT_IN_GROUPS }
