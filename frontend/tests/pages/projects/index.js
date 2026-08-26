import { create, text, isPresent, visitable } from "ember-cli-page-object";

// Selectors
const SELECTORS = {
	PAGE_HEADING: '.empty-state-container h3',
	PAGE_DESCRIPTION: '.empty-state-container p',
	PAGE_REVERT_IDENTITY_LINK: '.assumed-identity a',
	PROJECTS_CONTENT: 'iframe'
};

export default create({
	// visit
	visit: visitable("/project_management"),

	// text
	headingText: text(SELECTORS.PAGE_HEADING),
	descriptionText: text(SELECTORS.PAGE_DESCRIPTION),
	revertIdentityLink: text(SELECTORS.PAGE_REVERT_IDENTITY_LINK),

	// contents
	isIframePresent: isPresent(SELECTORS.PROJECTS_CONTENT)
});
