const ARTICLE_TABLE_COLUMNS = (isSolutionFolderHierarchyAllowed) => {
	return [{
		label: '',
		ariaLabeledBy: 'article',
		valuePath: 'isSelected',
		name: 'isSelected',
		isSortable: false,
		headerCellClassNames: 'cell-article-header-check-box',
		cellClassNames: 'cell-article-item-check-box',
		cellComponent: 'ui-components/ember-table-wrapper/common-cell-components/checkbox-cell',
		width: '16px' //handling width here as it will break when handled via css for agents without access to bulk actions.
	},
	{
		label: isSolutionFolderHierarchyAllowed ? 'fs.common.title' : 'fs.common.article',
		valuePath: 'title',
		name: 'title',
		isSortable: false,
		headerCellClassNames: 'cell-article-header-title',
		cellClassNames: 'cell-article-item-title',
		cellComponent: 'module-solutions/article-table/table-cells/article-link'
	},
	{
		label: 'fs.common.status',
		valuePath: 'status',
		name: 'status',
		sortKey: 'status',
		headerCellClassNames: 'cell-article-header-status',
		cellClassNames: 'cell-article-item-status',
		cellComponent: 'module-solutions/article-table/table-cells/article-status',
		isSortable: true
	},
	{
		label: 'fs.solutions.article.helpful',
		valuePath: 'thumbsUp',
		name: 'thumbsUp',
		sortKey: 'thumbs_up',
		headerCellClassNames: 'cell-article-header-thumbs-up',
		cellClassNames: 'cell-article-item-thumbs-up',
		isSortable: true
	},
	{
		label: 'fs.solutions.article.not_helpful',
		valuePath: 'thumbsDown',
		name: 'thumbsDown',
		sortKey: 'thumbs_down',
		headerCellClassNames: 'cell-article-header-thumbs-down',
		cellClassNames: 'cell-article-item-thumbs-down',
		isSortable: true
	},
	{
		label: 'fs.common.views',
		valuePath: 'views',
		name: 'views',
		sortKey: 'hits',
		headerCellClassNames: 'cell-article-header-views',
		cellClassNames: 'cell-article-item-views',
		isSortable: true
	},
	{
		label: 'fs.solutions.article.inserted_in_tickets',
		valuePath: 'insertedIntoTickets',
		name: 'insertedIntoTickets',
		sortKey: 'inserted_into_tickets',
		headerCellClassNames: 'cell-article-header-inserted-into-tickets',
		cellClassNames: 'cell-article-item-inserted-into-tickets',
		isSortable: true
	},
	{
		label: 'fs.common.author',
		valuePath: 'author.name',
		name: 'author',
		sortKey: 'author',
		headerCellClassNames: 'cell-article-header-author-name ellipsis',
		cellClassNames: 'cell-article-item-author-name',
		isSortable: true
	},
	{
		label: 'fs.common.category',
		valuePath: 'categoryName',
		name: 'categoryName',
		isSortable: false,
		headerCellClassNames: 'cell-article-header-category-name ellipsis',
		cellClassNames: 'cell-article-item-category-name'
	},
	{
		label: 'fs.common.folder',
		valuePath: 'folderName',
		name: 'folderName',
		sortKey: 'folder',
		headerCellClassNames: 'cell-article-header-folder-name ellipsis',
		cellClassNames: 'cell-article-item-folder-name',
		isSortable: true
	},
	{
		label: 'fs.common.folder',
		valuePath: 'translatedFolderName',
		name: 'translatedFolderName',
		isSortable: false,
		classNames: 'cell-article-header-folder-name ellipsis',
		cellClassNames: 'cell-article-item-folder-name'
	},
	{
		headerCellClassNames: 'cell-article-header-translate',
		cellClassNames: 'cell-article-item-translate',
		name: 'translateAction',
		isSortable: false,
		valuePath: 'translateAction',
		cellComponent: 'module-solutions/article-table/table-cells/article-link',
	}]
};

const DEFAULT_ARTICLE_TABLE_COLUMNS = ['isSelected', 'title', 'status', 'thumbsUp', 'thumbsDown', 'views', 'insertedIntoTickets', 'author'];
const UNTRANSLATED_ARTICLE_TABLE_COLUMNS = ['title', 'status', 'categoryName', 'folderName', 'translateAction'];
const PER_PAGE = 30;

export { ARTICLE_TABLE_COLUMNS, DEFAULT_ARTICLE_TABLE_COLUMNS, UNTRANSLATED_ARTICLE_TABLE_COLUMNS, PER_PAGE };
