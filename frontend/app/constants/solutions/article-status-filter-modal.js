import { STATUS_OPTIONS, REVIEW_DATE_STATUS_OPTIONS } from 'freshservice/constants/solutions/article';

/**
 * Schema for {@link DynamicFormFor} in the article list status / review-date filter modal.
 * Choice rows are shallow-copied so {@link translatePaths} does not mutate shared exports from `article.js`.
 */
export function buildArticleStatusFilterModalFormSchema() {
	return {
		formOptions: {
			class: 'ember-form'
		},
		fields: [
			{
				label: 'fs.solutions.article.filters.status_filter_label',
				name: 'status',
				inputType: 'multi-select-dropdown-field',
				placeholder: 'fs.form.dropdown.select',
				optionValuePath: 'value',
				optionLabelPath: 'labelKey',
				renderInPlace: true,
				allowClear: true,
				editable: true,
				getChoices: STATUS_OPTIONS.map((row) => ({ ...row }))
			},
			{
				label: 'fs.solutions.article.filters.review_date_status_label',
				name: 'reviewDate',
				inputType: 'power-select-field',
				optionValuePath: 'value',
				optionLabelPath: 'labelKey',
				renderInPlace: true,
				editable: true,
				getChoices: REVIEW_DATE_STATUS_OPTIONS.map((row) => ({ ...row }))
			}
		]
	};
}
