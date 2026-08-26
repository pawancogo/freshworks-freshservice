import ENV from 'freshservice/config/environment';

const PER_PAGE = 300;
const PUBLISHED_STATE = 2;

const KEYWORDS_MAX_COUNT = 25;
const KEYWORD_MAX_LENGTH = 50;
const KEYWORD_MIN_LENGTH = 2;
const ARTICLE_REORDER_URL = "solutions/articles/reorder";
const CATEGORY_REORDER_URL = "solutions/categories/reorder";
const FOLDER_REORDER_URL = "solutions/folders/reorder";
const REORDER_PERPAGE = 100;
const REORDER_STARTINGPAGE = 1;

const ARTICLE_TYPES = {
	1: 'permanent',
	2: 'workaround'
};

const ARTICLE_IDS_BY_TYPE = {
	PERMANENT: 1,
	WORKAROUND: 2
}

const BR_FIELD_TO_ARTICLE_TYPE = {
	'solution': ARTICLE_IDS_BY_TYPE.PERMANENT,
	'workaround': ARTICLE_IDS_BY_TYPE.WORKAROUND
};

const ARTICLE_TYPE_TO_BR_FIELD = {
	[ARTICLE_IDS_BY_TYPE.PERMANENT]: 'solution',
	[ARTICLE_IDS_BY_TYPE.WORKAROUND]: 'workaround'
};

const ARTICLE_TYPES_KEY_VALUE_PAIRS = [
	{
		id: '1',
		label: 'fs.common.permanent'
	},
	{
		id: '2',
		label: 'fs.common.workaround'
	}
];

const STATUS_TYPES = {
	1: 'draft',
	2: 'published',
	3: 'in_review',
	4: 'edits_suggested',
	5: 'approved'
};

const ARTICLE_STATUS_IDS = {
	DRAFT: 1,
	PUBLISHED: 2,
	IN_REVIEW: 3,
	EDITS_SUGGESTED: 4,
	APPROVED: 5,
};

// Integer keys on STATUS_TYPES sort ascending with Object.keys(); dropdown order is explicit here.
const ARTICLE_STATUS_FILTER_DISPLAY_ORDER = [
	ARTICLE_STATUS_IDS.DRAFT,
	ARTICLE_STATUS_IDS.IN_REVIEW,
	ARTICLE_STATUS_IDS.EDITS_SUGGESTED,
	ARTICLE_STATUS_IDS.APPROVED,
	ARTICLE_STATUS_IDS.PUBLISHED
];

const STATUS_BADGE_CLASSES = {
	1: 'ember-badge-light',   // draft
	2: 'ember-badge-success',  // published
	3: 'ember-badge-in-review',   // in review
	4: 'ember-badge-edits-suggested',   // edits suggested
	5: 'ember-badge-approved'   // approved
};

const STATUS_OPTIONS = ARTICLE_STATUS_FILTER_DISPLAY_ORDER.map((value) => ({
	id: value,
	value,
	labelKey: `fs.common.${STATUS_TYPES[value]}`
}));

// UI-only default for the review-date filter dropdown ("All articles").
// Using 0 instead of null or '' because Power Select treats those as no selection (placeholder).
const ALL_ARTICLES_REVIEW_VALUE = 0;

const REVIEW_DATE_STATUS_OPTIONS = [
	{ id: 'all_articles', value: ALL_ARTICLES_REVIEW_VALUE, labelKey: 'fs.solutions.article.filters.all_articles_review' },
	{ id: 'within_review_date', value: 'within', labelKey: 'fs.solutions.article.filters.within_review_date' },
	{ id: 'past_review_date', value: 'past', labelKey: 'fs.solutions.article.filters.past_review_date' }
];

const NEW_ARTICLE_FORM_SCHEMA = (isSolutionFolderHierarchyAllowed)=>{
	const formSchema = {};
	formSchema.formOptions = {
		class: 'ember-form'
	};
	formSchema.fields = [{
		label: 'fs.common.category',
		name: 'categoryId',
		link: ENV.environment === 'development' ? `${ENV.APP.hostURL}/api/_/solutions/categories?per_page=${PER_PAGE}` : `/api/_/solutions/categories?per_page=${PER_PAGE}`,
		optionValuePath: 'id',
		optionLabelPath: 'name',
		optionTargetPath: 'categories',
		placeholder: 'fs.form.dropdown.select',
		inputType: 'power-select-field',
		editable: true,
		renderInPlace: true,
		required: true,
		hidden: isSolutionFolderHierarchyAllowed
	},
	{
		label: 'fs.common.folder',
		name: 'folderId',
		optionValuePath: 'id',
		optionLabelPath: 'label',
		placeholder: 'fs.form.dropdown.select',
		inputType: 'power-select-field',
		editable: true,
		renderInPlace: true,
		required: true,
		getChoices: [],
		hidden: isSolutionFolderHierarchyAllowed
	},
	{
		name: 'folderLocation',
		label: 'fs.common.folder',
		inputType: 'render-component',
		fieldOptions: {
			componentPath:
				'module-solutions/folder-form/folder-input-field',
		}
	},
	{
		label: 'fs.common.type',
		name: 'articleType',
		optionValuePath: 'id',
		optionLabelPath: 'label',
		placeholder: 'fs.form.dropdown.select',
		inputType: 'power-select-field',
		editable: true,
		renderInPlace: true,
		getChoices: ARTICLE_TYPES_KEY_VALUE_PAIRS
	}, {
		label: 'fs.common.author',
		name: 'author',
		inputType: 'auto-complete',
		link: ENV.environment === 'development' ? `${ENV.APP.hostURL}/search/autocomplete/agents` : '/search/autocomplete/agents',
		editable: true,
		renderInPlace: true,
		optionLabelPath: 'value',
		optionTargetPath: 'results',
		placeholder: 'fs.common.search_author'
	}, {
		name: 'reviewDate',
		label: 'fs.common.review_date',
		inputType: 'date-field',
		editable: true,
		fieldOptions: {
			dateFormat: '',
			allowClear: true
		},
		placeholder: 'fs.common.placeholders.date'
	}, {
		inputType: 'auto-complete',
		link: ENV.environment === 'development' ? `${ENV.APP.hostURL}/search/autocomplete/tags` : '/search/autocomplete/tags',
		fieldOptions: {
			multiple: true,
			creatable: true,
			searchMessage: 'fs.common.type_to_add',
			loadingMessage: 'fs.common.loading_options'
		},
		label: 'fs.common.tags',
		name: 'tags',
		editable: true,
		renderInPlace: true,
		optionLabelPath: 'value',
		placeholder: 'fs.common.tags_search'
	}, {
		inputType: 'auto-complete',
		fieldOptions: {
			multiple: true,
			creatable: true,
			searchMessage: 'fs.common.type_to_add'
		},
		label: 'fs.solutions.article.form.keywords',
		name: 'keywords',
		editable: true,
		renderInPlace: true,
		optionLabelPath: 'value',
		placeholder: 'fs.solutions.article.form.keywords_placeholder'
	}]
	return formSchema;
};

const CHILD_ARTICLE_FORM_SCHEMA = {
	formOptions: {
		class: 'ember-form'
	},
	fields: [{
		name: 'translatedCategoryName',
		label: 'fs.common.category',
		inputType: 'text-field',
		editable: true,
		required: true,
		placeholder: 'fs.solutions.category.form.name_placeholder',
		autocomplete: 'off'
	}, {
		name: 'translatedFolderName',
		label: 'fs.common.folder',
		inputType: 'text-field',
		editable: true,
		required: true,
		placeholder: 'fs.solutions.folder.form.name_placeholder',
		autocomplete: 'off'
	}, {
		label: 'fs.common.type',
		name: 'articleType',
		optionValuePath: 'id',
		optionLabelPath: 'label',
		placeholder: 'fs.form.dropdown.select',
		inputType: 'power-select-field',
		editable: true,
		renderInPlace: true,
		getChoices: ARTICLE_TYPES_KEY_VALUE_PAIRS
	}, {
		label: 'fs.common.author',
		name: 'author',
		inputType: 'auto-complete',
		link: ENV.environment === 'development' ? `${ENV.APP.hostURL}/search/autocomplete/agents` : '/search/autocomplete/agents',
		editable: true,
		renderInPlace: true,
		optionLabelPath: 'value',
		optionTargetPath: 'results',
		placeholder: 'fs.common.search_author'
	}, {
		name: 'reviewDate',
		label: 'fs.common.review_date',
		inputType: 'date-field',
		editable: true,
		fieldOptions: {
			dateFormat: 'MM/DD/YYYY',
			allowClear: true
		},
		placeholder: 'fs.common.placeholders.date'
	}, {
		inputType: 'auto-complete',
		link: ENV.environment === 'development' ? `${ENV.APP.hostURL}/search/autocomplete/tags` : '/search/autocomplete/tags',
		fieldOptions: {
			multiple: true,
			creatable: true,
			searchMessage: 'fs.common.type_to_add',
			loadingMessage: 'fs.common.loading_options'
		},
		label: 'fs.common.tags',
		name: 'tags',
		editable: true,
		renderInPlace: true,
		optionLabelPath: 'value',
		placeholder: 'fs.common.tags_search'
	}, {
		inputType: 'auto-complete',
		fieldOptions: {
			multiple: true,
			creatable: true,
			searchMessage: 'fs.common.type_to_add'
		},
		label: 'fs.solutions.article.form.keywords',
		name: 'keywords',
		editable: true,
		renderInPlace: true,
		optionLabelPath: 'value',
		placeholder: 'fs.solutions.article.form.keywords_placeholder'
	}]
};

export {
	NEW_ARTICLE_FORM_SCHEMA,
	CHILD_ARTICLE_FORM_SCHEMA,
	ARTICLE_TYPES,
	ARTICLE_IDS_BY_TYPE,
	BR_FIELD_TO_ARTICLE_TYPE,
	ARTICLE_TYPE_TO_BR_FIELD,
	STATUS_TYPES,
	STATUS_BADGE_CLASSES,
	STATUS_OPTIONS,
	ARTICLE_STATUS_IDS,
	REVIEW_DATE_STATUS_OPTIONS,
	ALL_ARTICLES_REVIEW_VALUE,
	KEYWORDS_MAX_COUNT,
	KEYWORD_MAX_LENGTH,
	KEYWORD_MIN_LENGTH,
	PER_PAGE,
	PUBLISHED_STATE,
	ARTICLE_REORDER_URL,
	REORDER_STARTINGPAGE,
	REORDER_PERPAGE,
	CATEGORY_REORDER_URL,
	FOLDER_REORDER_URL
};
