const APPLICABILITY_FILTER_ENUM = {
	ALL: 1,
	APPLICABLE: 2,
	NOT_APPLICABLE: 3
};

const APPLICABILITY_FILTER_OPTIONS = [
	{ label: 'fs.solutions.article.applicable_to.all', value: APPLICABILITY_FILTER_ENUM.ALL },
	{ label: 'fs.solutions.article.applicable_to.applicable', value: APPLICABILITY_FILTER_ENUM.APPLICABLE },
	{ label: 'fs.solutions.article.applicable_to.not_applicable', value: APPLICABILITY_FILTER_ENUM.NOT_APPLICABLE }
];

const APPLICABILITY_QUERY_PARAMS = {
	[APPLICABILITY_FILTER_ENUM.ALL]: 'all',
	[APPLICABILITY_FILTER_ENUM.APPLICABLE]: 'included_workspaces',
	[APPLICABILITY_FILTER_ENUM.NOT_APPLICABLE]: 'excluded_workspaces'
};


const META_DATA = {
	FOLDERS_COUNT: {
		labelKeyPath: 'fs.common.folders',
		tId: 'folders-count',
		valueKeyPath: 'foldersCount'
	},
	ARTICLES_COUNT: {
		labelKeyPath: 'fs.common.articles',
		tId: 'articles-count',
		valueKeyPath: 'articlesCount'
	},
	VISIBILITY: {
		labelKeyPath: 'fs.solutions.folder.form.visibility_label',
		tId: 'visibility',
		valueKeyPath: 'folderVisibility'
	},
	MANAGED_BY: {
		labelKeyPath: 'fs.common.managed_by',
		tId: 'managed-by',
		valueKeyPath: 'managedByGroupsNames'
	}
};

const META_DATA_KEYS_WITH_FOLDER_HIERARCHY = [
	'FOLDERS_COUNT',
	'ARTICLES_COUNT',
	'VISIBILITY',
	'MANAGED_BY'
];

const META_DATA_KEYS_WITHOUT_FOLDER_HIERARCHY = [
	'VISIBILITY',
	'MANAGED_BY'
];

export {
	APPLICABILITY_FILTER_ENUM,
	APPLICABILITY_FILTER_OPTIONS,
	APPLICABILITY_QUERY_PARAMS,
	META_DATA,
	META_DATA_KEYS_WITH_FOLDER_HIERARCHY,
	META_DATA_KEYS_WITHOUT_FOLDER_HIERARCHY
}
