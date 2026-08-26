const TABLE_MODULE_CONFIG = {
	module: 'attachments_list',
	perPage: 30
};

const getTableConfig = (intl) => {
	return [
		{
			name: 'name',
			valuePath: 'name',
			label: intl.t('fs.common.attachment'),
			position: 1,
			isResizable: false,
			isSortable: false,
			width: 332,
			cellComponent: 'module-tickets/details/attachments-widget/list/cell-components/name'
		},
		{
			name: 'size',
			valuePath: 'size',
			label: intl.t('fs.common.size'),
			position: 2,
			isResizable: false,
			isSortable: false,
			width: 118,
			cellComponent: 'ui-components/ember-table-wrapper/common-cell-components/size-cell'
		},
		{
			name: 'createdAt',
			valuePath: 'createdAt',
			label: intl.t('fs.tickets.attachments.attached_on'),
			position: 3,
			isResizable: false,
			isSortable: false,
			width: 188,
			cellComponent: 'ui-components/ember-table-wrapper/common-cell-components/date-cell'
		},
		{
			name: 'uploadedBy',
			valuePath: 'uploadedBy',
			label: intl.t('fs.tickets.attachments.attached_by'),
			position: 4,
			isResizable: false,
			isSortable: false,
			width: 252,
			cellComponent: 'module-tickets/details/attachments-widget/list/cell-components/attached-by'
		}
	];
};

const ATTACHABLE_TYPES = {
	ticket: 'Helpdesk::Ticket',
	requestedItem: ['Catalog::RequestedItem', 'Catalog::RequestedDocuments'],
	conversation: 'Helpdesk::Note',
	requestedDocument: 'Catalog::RequestedDocument'
}

const ATTACHMENT_LIST_CONTEXT_NAME = 'AttachmentListModel';

const SR_LIMITS = {
	BR_VALIDATION_BATCH_SIZE: 5,
	MAX_SERVICE_ITEM: 4
};

export {
	getTableConfig,
	TABLE_MODULE_CONFIG,
	ATTACHABLE_TYPES,
	ATTACHMENT_LIST_CONTEXT_NAME,
	SR_LIMITS
}
