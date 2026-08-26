/**
 * Returns true when the "New Article" flow should open the article templates
 * picker modal instead of navigating directly to the new-article route.
 *
 * Centralised here so the check is not duplicated across every component
 * that renders a "New Article" entry point.
 */
function isArticleTemplateEnabled(currentAccount, currentUser) {
	return currentAccount.hasTempFeature('mee_article_templates') && currentUser.hasAbility('publish_solution');
}

function shouldOpenArticleTemplatesModal(currentAccount, currentUser, solutions) {
	const isFeatureEnabled = isArticleTemplateEnabled(currentAccount, currentUser);

	return isFeatureEnabled && solutions.hasArticleTemplates;
}

export {
	isArticleTemplateEnabled,
	shouldOpenArticleTemplatesModal,
};
