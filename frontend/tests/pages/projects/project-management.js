import { create, isPresent, visitable } from "ember-cli-page-object";

// Selectors
const SELECTORS = {
	PROJECTS_CONTENT: 'iframe'
};

export default create({
	// visit
	visit: visitable("/admin/project-management/admin-settings"),

	// contents
	isIframePresent: isPresent(SELECTORS.PROJECTS_CONTENT)
});
