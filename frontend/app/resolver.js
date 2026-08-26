import Resolver from 'ember-resolver';

// It is necessary to define the mapping of the models, adapters, and serializers etc. that are specific to the msp mode.
// The modules in the map will only be resolved using the MspResolver remaining will follow the default Resolver.
const MSP_MAP = {
	serializer: [
		'requester',
		'location',
		'department',
		'department-form-field',
		'requester-field',
		'dashboard',
	],
	component: [
		'app-components/tcpr-common/summary/status',
		'module-itil-common/add-new-requester',
		'module-tickets/details/related-tickets',
		'module-tickets/details/requested-items',
		'module-tickets/execute-scenario',
		'module-solutions/category-form',
		'module-solutions/article-show/article-properties',
		'module-solutions/article-table',
		'module-solutions/article-table/table-header/folder-meta',
		'module-solutions/folder-form/folder-fields',
		'module-solutions/folder-list',
		'module-solutions/category-list',
		'module-solutions/category-list/category-header',
		'module-solutions/article-table/applicable-to-filter',
		'module-dashboard/announcement-widget',
		'module-dashboard/announcement-widget/form/audience',
		'module-dashboard/announcement-widget/form/channel',
		'module-dashboard/announcement-widget/form/basics',
		'module-dashboard/announcement-widget/form/audience/contacts',
		'module-dashboard/sample-dashboard/preview-image',
		'ui-components/dropdown/contact-group-autocomplete',
		'ui-components/dropdown/contact-group-autocomplete/selected-option',
		'ui-components/common-module/new-form',
		'ui-components/common-module/entity-templates',
		'ui-components/workspace/logo',
		'ui-components/common-module/merge-entities',
		'ui-components/common-module/move-workspace',
		'ui-components/common-module/advanced-view-query-form',
		'ui-components/common-module/view-query-form',
		'ui-components/common-module/advanced-view-query-form/entity-fields-filter-section',
		'module-tickets/details',
		'module-tickets/details/quick-actions',
		'module-tickets/details/edit-form',
		'module-tickets/details/sidebar',
		'module-tickets/list',
		'module-tasks/list',
		'ui-components/common-module/tabs/tasks',
		'ui-components/common-module/tabs/tasks/form',
		'ui-components/common-module/tabs/tasks/show',
		'ui-components/common-module/tabs/approvals/approval-group-create/approvers-dropdown',
		'ui-components/common-module/tabs/approvals/approval-group-create',
		'ui-components/assign-to',
		'ui-components/bulk-actions/form',
		'module-itil-common/ember-table-components/workspace-cell',
		'admin/portals/list',
		'admin/portals/list/list-item',
		'module-tickets/common/canned-response',
		'admin/servicebot/slack/additional-configs/notifications/notifications-content',
		'module-dashboard/widget-library',
		'module-dashboard/widget-library/form',
		'module-itil-common/ember-table-components/requester-cell',
		'app-components/requester-info',
		'app-components/requester-hover-card',
		'app-components/tcpr-common/property-form',
		'module-kanban-board/ticket-card',
		'module-tickets/ticket-summary-modal/quick-actions',
		'module-onboarding/personalisation',
		'module-onboarding/support-email',
		'module-onboarding/basic-steps-container',
		'module-service-request/list',
		'module-service-request/detail',
		'module-service-request/detail/workspace-field',
		'module-service-request/detail/additional-items',
		'admin/servicebot/slack/overview',
		'admin/servicebot/msteams/overview',
		'admin/servicebot/msteams/notifications-modal',
		'admin/servicebot/install-page',
		'admin/servicebot/settings-page',
		'admin/module-surveys/triggers/form/channels'
	],
	template: [
		'components/app-components/requester-info',
		'components/ui-components/common-module/move-workspace',
		'components/module-solutions/article-table/applicable-to-filter',
		'components/module-solutions/article-table/table-header/folder-meta',
		'components/module-dashboard/announcement-widget/show',
		'components/module-dashboard/announcement-widget/form/audience/contacts',
		'components/ui-components/common-module/advanced-view-query-form/workspace-dropdown',
		'components/ui-components/dropdown/contact-group-autocomplete',
		'components/ui-components/dropdown/contact-group-autocomplete/selected-option',
		'components/module-onboarding/basic-steps-container',
		'components/module-onboarding/support-email',
		'components/module-onboarding/explore-portal',
		'components/module-service-request/detail/workspace-field',
		'components/admin/servicebot/msteams/how-to-install'
	],
	service: [
		'conversation',
		'current-account',
		'current-user',
		'freshid-user-info',
		'empty-state',
		'solutions',
		'sr-form',
		'marketplace-data-api',
		'agents-groups',
		'dashboard',
		'url-factory',
	],
	controller: ['tickets/view/show', 'catalog/request-items/index', 'catalog/request-items/show'],
	model: [
		'workspace',
		'department',
		'location',
		'department-form-field',
		'requester',
		'requester-field',
		'announcement',
		'group',
		'fragments/announcement/additional-config',
		'category',
		'folder',
		'service-item',
		'fragments/announcement/additional-config',
		'fragments/department/custom-field',
		'requested-item',
		'custom-field'
	],
	route: [
		'admin/workspaces/index',
		'admin/data-archival',
		'admin/slack',
		'admin/msteams/install',
		'admin/msteams/settings',
		'admin/slack/install',
		'admin/msteams',
		'admin/business-objects/index',
		'admin/business-objects/show',
		'admin/collaborate/index',
		'admin/collaborate/show',
		'admin/catalog-items/manage-translation',
		'not-an-msp-route',
		'application',
		'catalog/request-items/show',
	],
	adapter: [
		'location',
		'department',
		'department-form-field',
		'requester',
		'requester-field',
	],
};

const MspResolver = Resolver.extend({
	resolveOther(parsedName) {
		const RESOLVER_TYPE = MSP_MAP[parsedName.type] || [];
		if (RESOLVER_TYPE.includes(parsedName.name)) {
			// adding this prefix to the path to resolve the msp models/adapters/serializers
			// for example, if the msp mode is enabled, the path will be frontend/app/msp/models/department
			// otherwise the path will be frontend/app/models/department as usual
			parsedName.prefix = `${parsedName.prefix}/msp`;
		}
		return this._super(parsedName);
	},

	podBasedComponentsInSubdir(parsedName) {
		let podPrefix =
			this.namespace.podModulePrefix || this.namespace.modulePrefix;
		const RESOLVER_TYPE = MSP_MAP[parsedName.type] || [];
		const resolveFromMSP = RESOLVER_TYPE.includes(parsedName.name);

		podPrefix = podPrefix + (resolveFromMSP ? '/msp' : '') + '/components';

		if (
			parsedName.type === 'component' ||
			/^components/.test(parsedName.fullNameWithoutType)
		) {
			return this.podBasedLookupWithPrefix(podPrefix, parsedName);
		}
	},
});

export default MspResolver;
