const projectConfig = ({ baseConfig, parentModel, permissions, intl, moment, projectService }) => {
	return {
		...baseConfig,
		subModuleName: 'project',
		subModuleType: null,
		testId: 'project-form',
		isLink: false,
		linkConfig: {},
		multiple: true,
		subModuleConfig: null,
		projectConfig: {
			defaultSelectedOptions: {
				'name': parentModel.subject,
				'projectCategory': '1',
				'publicWorkspace': '1',
				'startDate': moment.moment(),
				'endDate': moment.moment().add(10, 'days').format('YYYY-MM-DD')
			}
		},
		urlBasePath: '',
		// translations
		cardTitle: null,
		label: projectService.isFrV2IntegrationEnabled ? intl.t('freshrelease.v2.freshrelease_project'): intl.t('freshrelease.project'),
		modalTitle: projectService.isFrV2IntegrationEnabled ? intl.t('freshrelease.v2.associate_project') : intl.t('freshrelease.associate_project_v3'),
		newFormLabel: intl.t('freshrelease.new_project'),
		existingModuleLabel: intl.t('freshrelease.existing_project'),
		// permissions
		canShowInDropdown: permissions.hasProject,
		canCreate: permissions.createProject,
		canLinkExisting: true,
		showDeleteBtn: permissions.deleteProject,
		renderAsCard: false,
		hasModule: true
	}
}

const projectTaskConfig = ({ baseConfig, parentModel, permissions, intl, moment, projectService }) => {
	return {
		...baseConfig,
		subModuleName: 'project-task',
		subModuleType: null,
		testId: 'project-task-form',
		isLink: false,
		linkConfig: {},
		multiple: true,
		subModuleConfig: null,
		projectTaskConfig: {
			defaultSelectedOptions: {
				'title': parentModel.subject,
				'startDate':moment.moment(),
				'dueBy': moment.moment().add(2, 'days').format('YYYY-MM-DD')
			}
		},
		urlBasePath: '',
		// translations
		label: projectService.isFrV2IntegrationEnabled ? intl.t('freshrelease.v2.freshrelease_task'): intl.t('freshrelease.task_v3'),
		newFormLabel: intl.t('freshrelease.new_task'),
		existingModuleLabel: intl.t('freshrelease.existing_task'),
		modalTitle: projectService.isFrV2IntegrationEnabled ? intl.t('freshrelease.v2.associate_task') : intl.t('freshrelease.associate_task_v3'),
		cardTitle: null,
		// permissions
		canShowInDropdown: permissions.hasProject,
		canCreate: true,
		canLinkExisting: true,
		showDeleteBtn: permissions.deleteProject,
		renderAsCard: false,
		hasModule: true
	}
}

export {
	projectConfig,
	projectTaskConfig
}
