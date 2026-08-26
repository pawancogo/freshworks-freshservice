import { create, isPresent, text, attribute, hasClass } from 'ember-cli-page-object';

const SELECTORS = {
	EXTERNAL_CONTAINER: '.external-article-container',
	ARTICLE_LINK: '.article-link',
	SOLUTION_DETAILS_WRAPPER: '.solution-details-wrapper',
	SOLUTION_TITLE: '.solution-title',
	SOLUTION_DESC: '.solution-desc',
	SOLUTION_ATTACHMENTS: '.solution-attachments',
	ATTACHMENTS_TITLE: '.tkt-sugg-attachments-title',
	EMPTY_STATE: '.empty-sidemodal-list-content',
	SHIMMER: '.shimmer-loader'
};

export default create({
	externalContainer: {
		scope: SELECTORS.EXTERNAL_CONTAINER,
		isPresent: isPresent()
	},
	
	articleLink: {
		scope: SELECTORS.ARTICLE_LINK,
		isPresent: isPresent(),
		href: attribute('href'),
		text: text()
	},
	
	solutionDetailsWrapper: {
		scope: SELECTORS.SOLUTION_DETAILS_WRAPPER,
		isPresent: isPresent()
	},
	
	solutionTitle: {
		scope: SELECTORS.SOLUTION_TITLE,
		isPresent: isPresent(),
		text: text()
	},
	
	solutionDesc: {
		scope: SELECTORS.SOLUTION_DESC,
		isPresent: isPresent(),
		hasSolutionsTextClass: hasClass('solutions_text')
	},
	
	solutionAttachments: {
		scope: SELECTORS.SOLUTION_ATTACHMENTS,
		isPresent: isPresent()
	},
	
	attachmentsTitle: {
		scope: SELECTORS.ATTACHMENTS_TITLE,
		isPresent: isPresent(),
		text: text()
	},
	
	emptyState: {
		scope: SELECTORS.EMPTY_STATE,
		isPresent: isPresent()
	},
	
	shimmer: {
		scope: SELECTORS.SHIMMER,
		isPresent: isPresent()
	}
});

