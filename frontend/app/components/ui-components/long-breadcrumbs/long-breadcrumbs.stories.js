import { hbs } from 'ember-cli-htmlbars';

export default {
	title: "ui-components/long-breadcrumbs",
	component: 'UiComponentsLongBreadcrumbs',
	parameters: {
		docs: {
			description: {
				component: 'Long Breadcrumbs component for displaying a series of breadcrumbs with support for long titles and tooltips. It includes a dropdown for previous breadcrumbs when the screen width is limited.'
			}
		}
	}
}

const breadcrumbData = [
	{
		title: "Manage workspace",
		testId: "go-to-workspaces",
		linkToPjax: {
			transitionTo: {
				name: "admin.workspaces.index",
			},
		}
	},
	{
		title: "Work schedule",
		testId: "work-schedule",
		linkTo: {
			route: "admin.work-schedules",
			models: []
		}
	},
	{
		title: "Email configs",
		testId: 'email-configs',
		href: "/email-settings"
	},
	{
		title: "Workspace page"
	},
	{
		title: "breadcrumb last level"
	}
]

export const Default = {
	render: (args) => {
		return {
			template: hbs`
			<UiComponents::LongBreadcrumbs
				@breadcrumbs={{this.breadcrumbs}}
				@forceShow={{this.forceShow}}
				@isAdminPage={{this.isAdminPage}}
				@showFirstBreadcrumb={{this.showFirstBreadcrumb}}
				@allPathsLoaded={{this.allPathsLoaded}}/>
			`,
			context: {
				...args
			}
		};
	},

	name: 'Default',

	argTypes: {
		breadcrumbs: {
			description: 'Array of breadcrumb objects `{ name, href }`',
		},
		isAdminPage: {
			control: 'boolean',
			description: 'Whether the page is an admin page (adds workspace breadcrumb)',
		},
		forceShow: {
			control: 'boolean',
			description: 'Forces dropdown view even on classic UI',
		},
		showFirstBreadcrumb: {
			control: 'boolean',
			description: 'Whether to always show the first breadcrumb (used in dropdown logic)',
		},
		allPathsLoaded: {
			control: 'boolean',
			description: 'If true, all breadcrumb paths are loaded',
		},
	},

	args: {
		breadcrumbs: breadcrumbData,
		isAdminPage: false,
		forceShow: true,
		allPathsLoaded: true,
		showFirstBreadcrumb: false
	}
};

