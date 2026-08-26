/*
sizeLimit increment rule:
  - (< 100kb) - increment by 10kb and round off to nearest multiple of 10
  - (100kb - 500kb) - increment by 25kb and round off to nearest multiple of 25
  - (500kb - 1000kb) - increment by 50kb and round off to nearest multiple of 50
  - (> 1000kb) - increment by 100kb and round off to nearest multiple of 100
  - Each change in sizeLimit should be logged in bundle-size-change.log
*/

const STYLE_CONFIG = [
	{
		name: 'freshservice.css',
		pattern: 'assets/freshservice-*.css',
		inputPath: 'app',
		outputPath: '/assets/freshservice.css',
		sizeLimit: '125kb'
	},
	{
		name: 'admin.css',
		pattern: 'assets/modules/styles/admin-*.css',
		inputPath: 'modules/admin/main',
		outputPath: '/assets/modules/styles/admin.css',
		sizeLimit: '100kb'
	},
	{
		name: 'ams.css',
		pattern: 'assets/modules/styles/ams-*.css',
		inputPath: 'modules/ams/main',
		outputPath: '/assets/modules/styles/ams.css',
		sizeLimit: '20kb'
	},
	{
		name: 'services.css',
		pattern: 'assets/modules/styles/services-*.css',
		inputPath: 'modules/services/main',
		outputPath: '/assets/modules/styles/services.css',
		sizeLimit: '30kb'
	},
	{
		name: 'assets.css',
		pattern: 'assets/modules/styles/assets-*.css',
		inputPath: 'modules/assets/main',
		outputPath: '/assets/modules/styles/assets.css',
		sizeLimit: '20kb'
	},
	{
		name: 'projects.css',
		pattern: 'assets/modules/styles/projects-*.css',
		inputPath: 'modules/projects/main',
		outputPath: '/assets/modules/styles/projects.css',
		sizeLimit: '10kb'
	},
	{
		name: 'purchase-order.css',
		pattern: 'assets/modules/styles/purchase-order-*.css',
		inputPath: 'modules/purchase-order/main',
		outputPath: '/assets/modules/styles/purchase-order.css',
		sizeLimit: '20kb'
	},
	{
		name: 'sam.css',
		pattern: 'assets/modules/styles/sam-*.css',
		inputPath: 'modules/sam/main',
		outputPath: '/assets/modules/styles/sam.css',
		sizeLimit: '20kb'
	},
	{
		name: 'solutions.css',
		pattern: 'assets/modules/styles/solutions-*.css',
		inputPath: 'modules/solutions/main',
		outputPath: '/assets/modules/styles/solutions.css',
		sizeLimit: '20kb'
	},
	{
		name: 'knowledge-insights.css',
		pattern: 'assets/modules/styles/knowledge-insights-*.css',
		inputPath: 'modules/knowledge-insights',
		outputPath: '/assets/modules/styles/knowledge-insights.css',
		sizeLimit: '10kb'
	},
	{
		name: 'dashboard.css',
		pattern: 'assets/modules/styles/dashboard-*.css',
		inputPath: 'modules/dashboard/main',
		outputPath: '/assets/modules/styles/dashboard.css',
		sizeLimit: '30kb'
	},
	{
		name: 'leaderboard.css',
		pattern: 'assets/modules/styles/leaderboard-*.css',
		inputPath: 'modules/leaderboard/main',
		outputPath: '/assets/modules/styles/leaderboard.css',
		sizeLimit: '10kb'
	},
	{
		name: 'quest.css',
		pattern: 'assets/modules/styles/quest-*.css',
		inputPath: 'modules/quest/main',
		outputPath: '/assets/modules/styles/quest.css',
		sizeLimit: '10kb'
	},
	{
		name: 'approvals.css',
		pattern: 'assets/modules/styles/approvals-*.css',
		inputPath: 'modules/approvals/main',
		outputPath: '/assets/modules/styles/approvals.css',
		sizeLimit: '10kb'
	},
	{
		name: 'tickets.css',
		pattern: 'assets/modules/styles/tickets-*.css',
		inputPath: 'modules/tickets/main',
		outputPath: '/assets/modules/styles/tickets.css',
		sizeLimit: '50kb'
	},
	{
		name: 'employee-journey.css',
		pattern: 'assets/modules/styles/employee-journey-*.css',
		inputPath: 'modules/employee-journey/main',
		outputPath: '/assets/modules/styles/employee-journey.css',
		sizeLimit: '10kb'
	},
	{
		name: 'problems.css',
		pattern: 'assets/modules/styles/problems-*.css',
		inputPath: 'modules/problems/main',
		outputPath: '/assets/modules/styles/problems.css',
		sizeLimit: '10kb'
	},
	{
		name: 'changes.css',
		pattern: 'assets/modules/styles/changes-*.css',
		inputPath: 'modules/changes/main',
		outputPath: '/assets/modules/styles/changes.css',
		sizeLimit: '20kb'
	},
	{
		name: 'releases.css',
		pattern: 'assets/modules/styles/releases-*.css',
		inputPath: 'modules/releases/main',
		outputPath: '/assets/modules/styles/releases.css',
		sizeLimit: '10kb'
	},
	{
		name: 'catalog.css',
		pattern: 'assets/modules/styles/catalog-*.css',
		inputPath: 'modules/catalog/main',
		outputPath: '/assets/modules/styles/catalog.css',
		sizeLimit: '20kb'
	},
	{
		name: 'workloads.css',
		pattern: 'assets/modules/styles/workloads-*.css',
		inputPath: 'modules/workloads/main',
		outputPath: '/assets/modules/styles/workloads.css',
		sizeLimit: '50kb'
	},
	{
		name: 'calendar.css',
		pattern: 'assets/modules/styles/calendar-*.css',
		inputPath: 'modules/calendar/main',
		outputPath: '/assets/modules/styles/calendar.css',
		sizeLimit: '20kb'
	},
	{
		name: 'portal-customise.css',
		pattern: 'assets/modules/styles/portal-customise-*.css',
		inputPath: 'modules/portal-customise/main',
		outputPath: '/assets/modules/styles/portal-customise.css',
		sizeLimit: '20kb'
	},
	{
		name: 'signup.css',
		pattern: 'assets/modules/styles/signup-*.css',
		inputPath: 'modules/signup/main',
		outputPath: '/assets/modules/styles/signup.css',
		sizeLimit: '10kb'
	},
	{
		name: 'tasks.css',
		pattern: 'assets/modules/styles/tasks-*.css',
		inputPath: 'modules/tasks/main',
		outputPath: '/assets/modules/styles/tasks.css',
		sizeLimit: '10kb'
	},
	{
		name: 'recommended.css',
		pattern: 'assets/modules/styles/recommended-*.css',
		inputPath: 'modules/recommended/main',
		outputPath: '/assets/modules/styles/recommended.css',
		sizeLimit: '10kb'
	},
	{
		name: 'freddy-ai.css',
		pattern: 'assets/modules/styles/freddy-ai-*.css',
		inputPath: 'modules/freddy-ai/main',
		outputPath: '/assets/modules/styles/freddy-ai.css',
		sizeLimit: '10kb'
	},
	{
		name: 'federated.css',
		pattern: 'assets/modules/styles/federated-*.css',
		inputPath: 'modules/federated/main',
		outputPath: '/assets/modules/styles/federated.css',
		sizeLimit: '10kb'
	},
	{
		name: 'ticket-print.css',
		pattern: 'assets/modules/styles/ticket-print-*.css',
		inputPath: 'modules/print/ticket/main',
		outputPath: '/assets/modules/styles/ticket-print.css',
		sizeLimit: '10kb'
	},
	{
		name: 'change-print.css',
		pattern: 'assets/modules/styles/change-print-*.css',
		inputPath: 'modules/print/change/main',
		outputPath: '/assets/modules/styles/change-print.css',
		sizeLimit: '10kb'
	},
	{
		name: 'change-details-devops.css',
		pattern: 'assets/modules/styles/change-details-devops-*.css',
		inputPath: 'modules/change-details-devops/main',
		outputPath: '/assets/modules/styles/change-details-devops.css',
		sizeLimit: '10kb'
	},
	{
		name: 'post-incident-reports.css',
		pattern: 'assets/modules/styles/post-incident-reports-*.css',
		inputPath: 'modules/post-incident-reports/main',
		outputPath: '/assets/modules/styles/post-incident-reports.css',
		sizeLimit: '10kb'
	},
	{
		name: 'error-pages.css',
		pattern: 'assets/modules/styles/error-pages-*.css',
		inputPath: 'modules/error-pages/main',
		outputPath: '/assets/modules/styles/error-pages.css',
		sizeLimit: '10kb'
	},
	{
		name: 'onboarding.css',
		pattern: 'assets/modules/styles/onboarding-*.css',
		inputPath: 'modules/onboarding/main',
		outputPath: '/assets/modules/styles/onboarding.css',
		sizeLimit: '10kb'
	},
	{
		name: 'clients.css',
		pattern: 'assets/modules/styles/clients-*.css',
		inputPath: 'modules/clients/main',
		outputPath: '/assets/modules/styles/clients.css',
		sizeLimit: '50kb'
	},
  {
		name: 'journeys.css',
		pattern: 'assets/modules/styles/journeys-*.css',
		inputPath: 'modules/journeys/main',
		outputPath: '/assets/modules/styles/journeys.css',
		sizeLimit: '10kb'
	},
	{
		name: 'agents-skills.css',
		pattern: 'assets/modules/styles/agents-skills-*.css',
		inputPath: 'modules/agents-skills/main',
		outputPath: '/assets/modules/styles/agents-skills.css',
		sizeLimit: '6kb'
	},
	{
		name: 'task-global-search-filter.css',
		pattern: 'assets/modules/styles/task-global-search-filter-*.css',
		inputPath: 'modules/task-global-search-filter/main',
		outputPath: '/assets/modules/styles/task-global-search-filter.css',
		sizeLimit: '5kb'
	}
];

const DEV_ENV_SPECIFIC_STYLES_BUILD_PATH = {
	'ember-standalone-specific': '/assets/ember-standalone-specific.css'
}

module.exports = {
	getBuildPath: function () {
		let buildPath = {};

		STYLE_CONFIG.forEach((config) => {
			buildPath[config.inputPath] = config.outputPath
		});

		return buildPath;
	},

	getBundleSizeConfig: function () {
		let bundleSizeConfig = {};

		STYLE_CONFIG.forEach((config) => {
			bundleSizeConfig[config.name] = {
				pattern: config.pattern,
				limit: config.sizeLimit,
				compression: 'brotli'
			}
		});

		return bundleSizeConfig;
	},

	devEnvSpecificStylesBuildPath: DEV_ENV_SPECIFIC_STYLES_BUILD_PATH
}
