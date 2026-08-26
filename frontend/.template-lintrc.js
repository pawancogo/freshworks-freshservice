'use strict';

module.exports = {
	extends: 'recommended',

	plugins: ['./plugins/ember-template-lint/custom-plugin'],

	rules: {
		'block-indentation': 'tab',
		'no-inline-styles': {
			allowDynamicStyles: true
		},
		'no-bare-strings': ['#', ':', '(', ')', '-', '/', '...', '|', '*', '×', '+', '!', '%', '>', '<', '"', '·', '.', ',', 'Cc', 'CC', 'BCC', 'cc', 'bcc', 'Twitter', 'h', 'm', 's', 'BCC :', ' bcc', '?', '—'],

		'check-interactivity-beacon': [ /* Allowed list to skip linting */
			'app/templates/catalog/request-items/index.hbs',
			'app/components/module-service-request/list/shimmer-loader/template.hbs',
			'app/components/module-service-request/detail/loader/template.hbs',
			'app/components/module-tickets/new/template.hbs',
			'app/components/module-tickets/details/template.hbs',
			'app/components/module-problems/new/template.hbs',
			'app/components/module-problems/details/template.hbs',
			'app/components/module-changes/new/template.hbs',
			'app/components/module-changes/details/template.hbs',
			'app/components/module-releases/new/template.hbs',
			'app/components/module-releases/details/template.hbs'
		]
	},

	// have to fix these eventually
	overrides: [
		{
			'files': ['**/app/components/module-solutions/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/templates/sam/index.hbs'],
			'rules': {
				'no-action': false,
				'deprecated-inline-view-helper': false
			}
		},
		{
			'files': ['**/app/templates/sam/show.hbs'],
			'rules': {
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/app-components/feedback-widget/template.hbs'],
			'rules': {
				'no-inline-styles': false,
				'style-concatenation': false,
				'no-passed-in-event-handlers': false
			}
		},
		{
			'files': ['**/app/components/app-components/search-textbox/template.hbs'],
			'rules': {
				'no-invalid-interactive': false,
				'no-action': false,
				'no-bare-strings': false
			}
		},
		{
			'files': ['**/app/components/app-layout/app-header/template.hbs'],
			'rules': {
				'link-href-attributes': false,
				'no-invalid-interactive': false,
				'no-triple-curlies': false,
				'no-action': false,
				'no-bare-strings': false
			}
		},
		{
			'files': ['**/app/components/app-layout/page-wrapper/template.hbs'],
			'rules': {
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/form-fields/address-field/template.hbs'],
			'rules': {
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/app-components/native-integrations/time-entry-apps/harvest/login-form/template.hbs'],
			'rules': {
				'no-passed-in-event-handlers': false
			}
		},
		{
			'files': ['**/app/components/form-fields/currency-field/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false,
				'no-bare-strings': false
			}
		},
		{
			'files': ['**/app/components/form-fields/vendor-field/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-business-objects/field-tiles/template.hbs'],
			'rules': {
				'no-invalid-interactive': false,
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-business-objects/fields-form/template.hbs'],
			'rules': {
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-business-objects/fields-list/template.hbs'],
			'rules': {
				'no-triple-curlies': false,
				'no-unused-block-params': false,
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-business-objects/form/template.hbs'],
			'rules': {
				'no-unused-block-params': false,
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-business-objects/list/template.hbs'],
			'rules': {
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/module-business-objects/record-form/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-business-objects/records-list/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-business-objects/tile-options/template.hbs'],
			'rules': {
				'no-triple-curlies': false,
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false,
				'no-unknown-arguments-for-builtin-components': false
			}
		},
		{
			'files': ['**/app/components/module-sam/form/template.hbs'],
			'rules': {
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-sam/list-filter/template.hbs'],
			'rules': {
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/module-solutions/article-approvals/template.hbs'],
			'rules': {
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-solutions/article-form/template.hbs'],
			'rules': {
				'no-action': false,
				'no-curly-component-invocation': false
			}
		},
		{
			'files': ['**/app/components/module-solutions/article-reorder/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-solutions/article-show/template.hbs'],
			'rules': {
				'link-href-attributes': false,
				'no-invalid-interactive': false,
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-solutions/category-list/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-solutions/folder-list/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/power-select/before-options/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/ui-components/attach-files/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/ui-components/debounced-search-input/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false,
				'no-unknown-arguments-for-builtin-components': false
			}
		},
		{
			'files': ['**/app/components/ui-components/export/template.hbs'],
			'rules': {
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/ui-components/light-table-wrapper/template.hbs'],
			'rules': {
				'no-triple-curlies': false,
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/ui-components/tabs/template.hbs'],
			'rules': {
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/ui-components/ui-accordion/template.hbs'],
			'rules': {
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/ui-components/ui-collapsible/template.hbs'],
			'rules': {
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/ui-components/ui-copy-button/template.hbs'],
			'rules': {
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/ui-components/ui-list/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/ui-components/ui-list-filter/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/ui-components/ui-modal/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/templates/solutions/index/all_articles.hbs'],
			'rules': {
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/templates/solutions/index/approvals.hbs'],
			'rules': {
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/app-layout/app-header/assume-identity/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/app-layout/app-header/keyboard-shorcuts/template.hbs'],
			'rules': {
				'no-bare-strings': false
			}
		},
		{
			'files': ['**/app/components/app-layout/app-header/preview-logo/template.hbs'],
			'rules': {
				'no-bare-strings': false
			}
		},
		{
			'files': ['**/app/components/app-layout/app-header/product-updates/template.hbs'],
			'rules': {
				'no-invalid-interactive': false,
				'require-iframe-title': false,
				'no-action': false,
				'no-bare-strings': false
			}
		},
		{
			'files': ['**/app/components/app-layout/app-header/quick-help/template.hbs'],
			'rules': {
				'no-triple-curlies': false,
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/form-fields/user-field/select-options/template.hbs'],
			'rules': {
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-business-objects/record-form/dependent-field/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-business-objects/record-form/dropdown-field/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-business-objects/record-form/location-field/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-business-objects/record-form/lookup-field/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-business-objects/record-form/number-field/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false,
				'no-unknown-arguments-for-builtin-components': false
			}
		},
		{
			'files': ['**/app/components/module-business-objects/record-form/text-field/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-sam/details/allocation-overview/template.hbs'],
			'rules': {
				'no-triple-curlies': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-sam/details/installations/template.hbs'],
			'rules': {
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/module-sam/details/license-overview/template.hbs'],
			'rules': {
				'no-triple-curlies': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-sam/details/licenses/template.hbs'],
			'rules': {
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/module-sam/details/usage-overview/template.hbs'],
			'rules': {
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-sam/details/users/template.hbs'],
			'rules': {
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/module-sam/form/select-options/template.hbs'],
			'rules': {
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/module-sam/light-table-components/link/template.hbs'],
			'rules': {
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/module-sam/light-table-components/checkbox-cell/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-sam/light-table-components/link-with-image/template.hbs'],
			'rules': {
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-sam/list/select-create/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-solutions/article-from-external-url/form/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-solutions/article-from-external-url/show/template.hbs'],
			'rules': {
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-solutions/article-show/article-analytics/template.hbs'],
			'rules': {
				'link-href-attributes': false,
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-solutions/article-show/article-approvers/template.hbs'],
			'rules': {
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-solutions/article-show/article-properties/template.hbs'],
			'rules': {
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-solutions/article-table/bulk-actions/template.hbs'],
			'rules': {
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-solutions/category-list/category-header/template.hbs'],
			'rules': {
				'no-invalid-interactive': false,
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/ui-components/attach-files/list-files/template.hbs'],
			'rules': {
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/ui-components/light-table-wrapper/column-customizer/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false,
				'no-unknown-arguments-for-builtin-components': false
			}
		},
		{
			'files': ['**/app/components/ui-components/light-table-wrapper/custom-sort-icon/template.hbs'],
			'rules': {
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/ui-components/light-table-wrapper/page-nav/template.hbs'],
			'rules': {
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/ui-components/tabs/pane/template.hbs'],
			'rules': {
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/ui-components/ui-accordion/accordion-header/template.hbs'],
			'rules': {
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/ui-components/ui-accordion/accordion-item/template.hbs'],
			'rules': {
				'no-action': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/ui-components/ui-modal/modal-header/template.hbs'],
			'rules': {
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/ui-components/ui-modal/view-more/template.hbs'],
			'rules': {
				'no-inline-styles': false
			}
		},
		{
			'files': ['**/app/components/ui-components/import/template.hbs'],
			'rules': {
				'no-passed-in-event-handlers': false
			}
		},
		{
			'files': ['**/app/templates/solutions/index/categories/folders.hbs'],
			'rules': {
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/templates/solutions/index/categories/index.hbs'],
			'rules': {
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/app-layout/app-header/spotlight-search/search-field/template.hbs'],
			'rules': {
				'no-bare-strings': false
			}
		},
		{
			'files': ['**/app/components/module-business-objects/records-list/table/inline-editor/template.hbs'],
			'rules': {
				'no-invalid-interactive': false,
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-sam/details/properties/checkbox/template.hbs'],
			'rules': {
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-sam/details/properties/user/template.hbs'],
			'rules': {
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-sam/details/users/add/template.hbs'],
			'rules': {
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/module-sam/list/select-create/add-option-btn/template.hbs'],
			'rules': {
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/module-solutions/article-show/article-approvers/article-approver/template.hbs'],
			'rules': {
				'link-href-attributes': false,
				'no-invalid-interactive': false,
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-solutions/article-table/table-header/category-actions/template.hbs'],
			'rules': {
				'link-href-attributes': false,
				'no-invalid-interactive': false,
				'no-action': false,
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-dashboard/widget-library/form/template.hbs'],
			'rules': {
				'no-passed-in-event-handlers': false
			}
		},
		{
			'files': ['**/app/components/admin/itom/rules-list/template.hbs'],
			'rules': {
				'no-redundant-fn': false
			}
		},
		{
			'files': ['**/app/components/module-kanban-board/column-limit-modal/template.hbs'],
			'rules': {
				'builtin-component-arguments': false
			}
		},
		{
			'files': ['**/app/components/app-components/native-integrations/jira/template.hbs'],
			'rules': {
				'no-passed-in-event-handlers': false
			}
		},
		{
			'files': ['**/app/components/module-solutions/folder-form/folder-fields/template.hbs'],
			'rules': {
				'no-passed-in-event-handlers': false
			}
		}
		,
		{
			'files': ['**/app/components/ui-components/audio-recording/template.hbs'],
			'rules': {
				'builtin-component-arguments': false
			}
		},
		{
			'files': ['**/app/components/ui-components/common-module/tabs/assets/asset-edit-form/template.hbs'],
			'rules': {
				'no-passed-in-event-handlers': false
			}
		},
		{
			'files': ['**/app/components/module-tickets/details/fulfill-request/software-form/template.hbs'],
			'rules': {
				'no-passed-in-event-handlers': false
			}
		},
		{
			'files': ['**/app/components/module-tickets/details/requested-items/stage-dropdown/template.hbs'],
			'rules': {
				'no-passed-in-event-handlers': false
			}
		},
		{
			'files': ['**/app/components/module-solutions/category-form/template.hbs'],
			'rules': {
				'no-passed-in-event-handlers': false
			}
		},
		{
			'files': ['**/app/components/admin/roles/form/template.hbs'],
			'rules': {
				'no-passed-in-event-handlers': false
			}
		},
		{
			'files': ['**/app/components/form-fields/user-field/select-options/template.hbs'],
			'rules': {
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/module-dashboard/list/template.hbs'],
			'rules': {
				'no-pointer-down-event-binding': false,
				'require-input-label': false
			}
		},
		{
			'files': ['**/app/components/module-sam/form/select-options/template.hbs'],
			'rules': {
				'no-action': false
			}
		},
		{
			'files': ['**/app/components/ui-components/pagination/template.hbs'],
			'rules': {
				'no-redundant-fn': false,
				'no-redundant-role': false
			}
		},
		{
			'files': ['**/app/components/module-purchase-orders/purchase-order-form/input-select/template.hbs'],
			'rules': {
				'no-pointer-down-event-binding': false
			}
		},
		{
			'files': ['**/app/components/module-purchase-orders/details/po-add-to-inventory/form/template.hbs'],
			'rules': {
				'builtin-component-arguments': false,
				'no-passed-in-event-handlers': false,
				'no-redundant-fn': false,
				'require-input-label': false
			}
		},
		{
			'files': ['**/app/components/ui-components/ui-toggle-switch/template.hbs'],
			'rules': {
				'require-input-label': false
			}
		},
		{
			'files': ['**/app/components/module-purchase-orders/light-table-components/received-items-cell/template.hbs'],
			'rules': {
				'no-unknown-arguments-for-builtin-components': false,
				'require-input-label': false,
			}
		},
		{
			'files': ['**/app/components/app-components/collab-widget/tools/ms-teams/existing-channel-collab/template.hbs'],
			'rules': {
				'no-passed-in-event-handlers': false
			}
		},
		{
			'files': ['**/app/components/app-components/collab-widget/tools/ms-teams/new-channel-collab/template.hbs'],
			'rules': {
				'no-passed-in-event-handlers': false
			}
		},
		{
			'files': ['**/app/components/app-components/collab-widget/tools/slack/existing-channel-collab/template.hbs'],
			'rules': {
				'no-passed-in-event-handlers': false
			}
		},
		{
			'files': ['**/app/components/app-components/collab-widget/tools/slack/new-channel-collab/template.hbs'],
			'rules': {
				'no-passed-in-event-handlers': false
			}
		},
		{
			'files': ['**/app/components/module-dashboard/dashboard-widgets/widget-agent-availability/template.hbs'],
			'rules': {
				'no-redundant-fn': false
			}
		},
		{
			'files': ['**/app/components/ui-components/ember-table-wrapper/common-cell-components/child-tickets-progress-cell/template.hbs'],
			'rules': {
				'no-curly-component-invocation': false,
				'no-implicit-this': false
			}
		},
		{
			'files': ['**/app/components/ui-components/form-fields/textfield-multiselect/template.hbs'],
			'rules': {
				'no-pointer-down-event-binding': false
			}
		},
		{
			'files': ['**/app/components/module-tickets/details/template.hbs'],
			'rules': {
				'no-capital-arguments': false
			}
		},
		//a11y lintrc changes
		{
			// Ignoring below rule as the role is passed as ember argument
			files: [
				'**/app/components/module-dashboard/header/template.hbs',
				'**/app/components/module-dashboard/announcement-widget/template.hbs',
				'**/app/components/app-components/requester-info/template.hbs',
				'**/app/components/module-purchase-orders/details/po-associations/template.hbs',
				'**/app/components/module-dashboard/announcement-widget/template.hbs',
				'**/app/components/module-dashboard/dashboard-widgets/widget-barchart/template.hbs',
				'**/app/components/module-dashboard/dashboard-widgets/widget-freshvisuals/template.hbs',
				'**/app/components/module-dashboard/dashboard-widgets/widget-piechart/template.hbs',
				'**/app/components/module-problems/details/quick-actions/template.hbs',
				"**/app/components/ui-components/multitab-nav/template.hbs",
				'**/app/components/ui-components/common-module/merge-entities/template.hbs',
				'**/app/components/ui-components/dropdown/workspace/group-option/template.hbs',
				'**/app/components/module-solutions/template.hbs',
				'**/app/components/admin/document-templates/options-component/group-option/template.hbs'
			],
			rules: {
				'require-context-role': false,
			}
		},
		{
			files: ['**/app/components/module-dashboard/list/template.hbs'],
			rules: {
				'require-context-role': false,
				'require-input-label': false,
			}
		},
		{
			files: [
				'**/app/components/module-dashboard/dashboard-widgets/widget-leaderboard/template.hbs', 
				'**/app/components/ui-components/demo-video/template.hbs'
			],
			rules: {
				'require-presentational-children': false,
			}
		},
		{
			files: ['**/app/components/ui-components/attach-files/template.hbs'],
			rules: {
				'no-aria-unsupported-elements': false,
				'no-unsupported-role-attributes': false
			}
		},
		{
			files: ['**/app/components/ui-components/ui-toggle-switch/template.hbs'],
			rules: {
				'require-input-label': false
			}
		},
		{
			files: ['**/app/components/module-solutions/article-show/template.hbs'],
			rules: {
				'link-href-attributes': false,
				'no-invalid-interactive': false
			}
		},
		{
			files: ['**/app/components/module-dashboard/trial-notifier/template.hbs'],
			rules: {
				'no-redundant-role': false,
			}
		},
		{
			files: [
				'**/app/components/module-kanban-board/ticket-card/template.hbs',
				'**/app/components/ui-components/dropdown/workspace/select-option/template.hbs',
				'**/app/components/admin/connector-apps/apps/app/template.hbs',
				'**/app/components/admin/document-templates/options-component/group-option/template.hbs',
				'**/app/components/admin/document-templates/options-component/options-with-divider/template.hbs'
			],
			rules: {
				'require-presentational-children': false,
			}
		},
		{
			files: ['**/app/components/module-dashboard/year-in-review-banner/template.hbs'],
			rules: {
				'require-media-caption': false,
			}
		},
		{
			files: ['**/app/components/ui-components/dropdown/empty-option/template.hbs'],
			rules: {
				'require-mandatory-role-attributes': false
			}
		},
		{
			'files': ['**/app/components/app-components/request-time-off/template.hbs'],
			'rules': {
				'no-passed-in-event-handlers': false
			}
		}
	]
};
