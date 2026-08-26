const TAB_SETTINGS = [
	{
		name: 'template-pane',
		route: 'admin.post-incident-reports.manage.templates',
		title: 'fs.post_incident_report.manage.pir_templates',
	},
	{
		name: 'settings-pane',
		route: 'admin.post-incident-reports.manage.settings',
		title: 'fs.post_incident_report.manage.pir_settings',
	},
];

const SIDE_BAR = [
	{
		title: 'fs.post_incident_report.manage.title',
		description: [
			{
				text: 'fs.post_incident_report.manage.description',
			},
		],
		link: {
			name: 'fs.common.learn_more',
			url: 'https://support.freshservice.com/support/solutions/articles/50000011497-approvals-for-post-incident-reports',
		},
	},
];

export { TAB_SETTINGS, SIDE_BAR };
