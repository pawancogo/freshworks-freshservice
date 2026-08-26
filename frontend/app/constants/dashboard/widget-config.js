const WIDGET_CONFIG = {
	'scorecard': {
		fields: [
			{
				type: 'power-select-field',
				name: 'moduleType',
				options: 'moduleTypeData',
				label: 'fs.dashboard.edit.module',
				required: false,
				optionValuePath: 'id',
				optionLabelPath: 'name',
				searchEnabled: false,
				isActive: true,
				fieldName: 'moduleType'
			},
			{
				type: 'power-select-field',
				name: 'configData.filterId',
				options: 'widgetDropdownValues.filters',
				label: 'fs.dashboard.edit.filter_label.es_widget',
				required: false,
				optionValuePath: 'id',
				optionLabelPath: 'name',
				searchEnabled: true,
				isActive: true,
				fieldName: 'filterId'
			},
			{
				type: 'power-select-field',
				name: 'configData.subFilterId',
				options: 'widgetDropdownValues.sub_filters',
				label: 'fs.dashboard.edit.scorecard.sub_filter_label',
				required: true,
				optionValuePath: 'id',
				optionLabelPath: 'name',
				searchEnabled: true,
				isActive: false,
				fieldName: 'subFilter'
			},
			{
				type: 'text-field',
				name: 'configData.label',
				label: 'fs.dashboard.edit.widget_label',
				required: true,
				isActive: true,
				fieldName: 'label'
			}
		]
	},
	'barchart': {
		fields: [
			{
				type: 'power-select-field',
				name: 'moduleType',
				options: 'moduleTypeData',
				label: 'fs.dashboard.edit.module',
				required: false,
				optionValuePath: 'id',
				optionLabelPath: 'name',
				searchEnabled: false,
				isActive: true,
				fieldName: 'moduleType'
			},
			{
				type: 'power-select-field',
				name: 'configData.filterId',
				options: 'widgetDropdownValues.filters',
				label: 'fs.dashboard.edit.filter_label.barchart',
				required: false,
				optionValuePath: 'id',
				optionLabelPath: 'name',
				searchEnabled: true,
				isActive: true,
				fieldName: 'filterId'
			},
			{
				type: 'power-select-field',
				name: 'configData.category',
				options: 'widgetDropdownValues.category',
				label: 'fs.dashboard.edit.barchart.category_label',
				required: false,
				optionValuePath: 'value',
				optionLabelPath: 'name',
				searchEnabled: true,
				isActive: true,
				fieldName: 'category'
			},
			{
				type: 'text-field',
				name: 'configData.label',
				label: 'fs.dashboard.edit.widget_label',
				required: true,
				isActive: true,
				fieldName: 'label'
			}
		]
	},
	'piechart': {
		fields: [
			{
				type: 'power-select-field',
				name: 'moduleType',
				options: 'moduleTypeData',
				label: 'fs.dashboard.edit.module',
				required: false,
				optionValuePath: 'id',
				optionLabelPath: 'name',
				searchEnabled: false,
				isActive: true,
				fieldName: 'moduleType'
			},
			{
				type: 'power-select-field',
				name: 'configData.filterId',
				options: 'widgetDropdownValues.filters',
				label: 'fs.dashboard.edit.filter_label.es_widget',
				required: false,
				optionValuePath: 'id',
				optionLabelPath: 'name',
				searchEnabled: true,
				isActive: true,
				fieldName: 'filterId'
			},
			{
				type: 'power-select-field',
				name: 'configData.category',
				options: 'widgetDropdownValues.category',
				label: 'fs.dashboard.edit.piechart.category_label',
				required: false,
				optionValuePath: 'value',
				optionLabelPath: 'name',
				searchEnabled: true,
				isActive: true,
				fieldName: 'category'
			},
			{
				type: 'text-field',
				name: 'configData.label',
				label: 'fs.dashboard.edit.widget_label',
				required: true,
				isActive: true,
				fieldName: 'label'
			}
		]
	},
	'leaderboard': {
		fields: [
			{
				type: 'power-select-field',
				name: 'configData.workspaceId',
				options: 'widgetDropdownValues.workspaces',
				label: 'fs.common.workspace',
				required: false,
				optionValuePath: 'id',
				optionLabelPath: 'name',
				optionsComponent: 'ui-components/dropdown/workspace/select-option',
				selectedItemComponent: 'ui-components/dropdown/workspace/selected-option',
				searchEnabled: true,
				isActive: true,
				fieldName: 'workspaceId',
				isMultiWSModeSpecific: true
			},
			{
				type: 'text-field',
				name: 'configData.label',
				label: 'fs.dashboard.edit.widget_label',
				required: true,
				isActive: true,
				fieldName: 'label'
			}
		]
	},
	'achievement': {
		fields: [
			{
				type: 'power-select-field',
				name: 'configData.workspaceId',
				options: 'widgetDropdownValues.workspaces',
				label: 'fs.common.workspace',
				required: false,
				optionValuePath: 'id',
				optionLabelPath: 'name',
				optionsComponent: 'ui-components/dropdown/workspace/select-option',
				selectedItemComponent: 'ui-components/dropdown/workspace/selected-option',
				searchEnabled: true,
				isActive: true,
				fieldName: 'workspaceId',
				isMultiWSModeSpecific: true
			},
			{
				type: 'text-field',
				name: 'configData.label',
				label: 'fs.dashboard.edit.widget_label',
				required: true,
				isActive: true,
				fieldName: 'label'
			}
		]
	},
	'avg_first_response': {
		fields: [
			{
				type: 'power-select-field',
				name: 'configData.group',
				options: 'widgetDropdownValues.groups',
				label: 'fs.common.filter',
				required: false,
				optionValuePath: 'value',
				optionLabelPath: 'name',
				searchEnabled: true,
				isActive: true,
				fieldName: 'group'
			},
			{
				type: 'text-field',
				name: 'configData.label',
				label: 'fs.dashboard.edit.widget_label',
				required: true,
				isActive: true,
				fieldName: 'label'
			}
		]
	},
	'sla': {
		fields: [
			{
				type: 'power-select-field',
				name: 'configData.group',
				options: 'widgetDropdownValues.groups',
				label: 'fs.common.filter',
				required: false,
				optionValuePath: 'value',
				optionLabelPath: 'name',
				searchEnabled: true,
				isActive: true,
				fieldName: 'group'
			},
			{
				type: 'text-field',
				name: 'configData.label',
				label: 'fs.dashboard.edit.widget_label',
				required: true,
				isActive: true,
				fieldName: 'label'
			}
		]
	},
	'avg_resolution': {
		fields: [
			{
				type: 'power-select-field',
				name: 'configData.group',
				options: 'widgetDropdownValues.groups',
				label: 'fs.common.filter',
				required: false,
				optionValuePath: 'value',
				optionLabelPath: 'name',
				searchEnabled: true,
				isActive: true,
				fieldName: 'group'
			},
			{
				type: 'text-field',
				name: 'configData.label',
				label: 'fs.dashboard.edit.widget_label',
				required: true,
				isActive: true,
				fieldName: 'label'
			}
		]
	},
	'agent-availability': {
		fields: [
			{
				type: 'power-select-field',
				name: 'configData.group',
				options: 'widgetDropdownValues.groups',
				label: 'fs.dashboard.edit.agent-availability.filter_label',
				required: false,
				optionValuePath: 'value',
				optionLabelPath: 'name',
				searchEnabled: true,
				isActive: true,
				fieldName: 'group'
			},
			{
				type: 'text-field',
				name: 'configData.label',
				label: 'fs.dashboard.edit.widget_label',
				required: true,
				isActive: true,
				fieldName: 'label'
			}
		]
	},
	'approval': {
		fields: [
			{
				type: 'text-field',
				name: 'configData.label',
				label: 'fs.dashboard.edit.widget_label',
				required: true,
				isActive: true,
				fieldName: 'label'
			}
		]
	}
}

export { WIDGET_CONFIG };
