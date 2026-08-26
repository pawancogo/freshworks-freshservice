/**
 *
 * @param {*} intl
 * @returns {Object} PAGE_SWITCHER_CONSTANTS, PATH_TRANSLATION_CONSTANTS, PATH_API_CONSTANTS
 * @property {Array of objects} PAGE_SWITCHER_CONSTANTS Array of sections, containg sections name and entries of pages
 * @property {Object} PATH_TRANSLATION_CONSTANTS attribute path -> attribute name mappings
 * @property {Object} PATH_API_CONSTANTS attribute path -> attribute attrPathInAPI mappings
 *
 */

const PAGE_SWITCHER_SECTIONS = (intl, currentAccount) => {
	/**
	 * @property {String} name page name
	 * @property {String} path route path of the page
	 * @property {String} attrPathInAPI Attribute object path in API response
	 * @property {String} section translated section name
	 */

	const PAGES = [{
			"name": intl.t("portal_designer.home_page_designer"),
			"path": "home-page-designer",
			"section": "",
			"pageToken": "portal_home",
			"featureRequired": "home_page_designer"
	},
	{
			"name": intl.t("portal_designer.colors_and_fonts"),
			"path": "colors-and-fonts",
			"section": intl.t("portal_designer.appearance"),
			"pageToken": "preferences"
	},
	{
			"name": intl.t("portal_designer.custom_stylesheet"),
			"path": "custom-css",
			"attrPathInAPI": "template.custom_css",
			"section": intl.t("portal_designer.common_layout"),
			"pageToken": "custom_css"
	},
	{
			"name": intl.t("portal_designer.head"),
			"path": "head",
			"attrPathInAPI": "template.head",
			"section": intl.t("portal_designer.common_layout"),
			"pageToken": "head"
	},
	{
			"name": intl.t("portal_designer.header"),
			"path": "header",
			"attrPathInAPI": "template.header",
			"section": intl.t("portal_designer.common_layout"),
			"pageToken": "header"
	},
	{
			"name": intl.t("portal_designer.footer"),
			"path": "footer",
			"attrPathInAPI": "template.footer",
			"section": intl.t("portal_designer.common_layout"),
			"pageToken": "footer"
	},
	{
			"name": intl.t("portal_designer.page_layout"),
			"path": "layout",
			"attrPathInAPI": "template.layout",
			"section": intl.t("portal_designer.common_layout"),
			"pageToken": "layout"
	},
	{
			"name": intl.t("portal_designer.portal_home"),
			"path": "portal-home",
			"attrPathInAPI": "pages.portal_home",
			"section": intl.t("portal_designer.home_and_login"),
			"pageToken": "portal_home"
	},
	{
			"name": intl.t("portal_designer.new_user_signup"),
			"path": "user-signup",
			"attrPathInAPI": "pages.user_signup",
			"section": intl.t("portal_designer.home_and_login"),
			"pageToken": "user_signup"
	},
	{
			"name": intl.t("portal_designer.search_layout"),
			"path": "search-layout",
			"attrPathInAPI": "pages.search_layout",
			"section": intl.t("portal_designer.search"),
			"pageToken": "search_layout"
	},
	{
			"name": intl.t("portal_designer.search_results"),
			"path": "search-results",
			"attrPathInAPI": "pages.search_result",
			"section": intl.t("portal_designer.search"),
			"pageToken": "search_result"
	},
	{
			"name": intl.t("portal_designer.solutions_home"),
			"path": "solutions-home",
			"attrPathInAPI": "pages.solution_home",
			"section": intl.t("portal_designer.solutions"),
			"pageToken": "solution_home"
	},
	{
			"name": intl.t("portal_designer.articles_list"),
			"path": "articles-list",
			"attrPathInAPI": "pages.article_list",
			"section": intl.t("portal_designer.solutions"),
			"pageToken": "article_list"
	},
	{
			"name": intl.t("portal_designer.article_view"),
			"path": "article-view",
			"attrPathInAPI": "pages.article_view",
			"section": intl.t("portal_designer.solutions"),
			"pageToken": "article_view"
	},
	{
			"name": intl.t("portal_designer.solution_category"),
			"path": "solution-category",
			"attrPathInAPI": "pages.solution_category",
			"section": intl.t("portal_designer.solutions"),
			"pageToken": "solution_category"
	},
	{
			"name": intl.t("portal_designer.new_ticket"),
			"path": "new-ticket",
			"attrPathInAPI": "pages.submit_ticket",
			"section": intl.t("portal_designer.tickets"),
			"pageToken": "submit_ticket"
	},
	{
			"name": intl.t("portal_designer.ticket_list"),
			"path": "tickets-list",
			"attrPathInAPI": "pages.ticket_list",
			"section": intl.t("portal_designer.tickets"),
			"pageToken": "ticket_list"
	},
	{
			"name": intl.t("portal_designer.ticket_details"),
			"path": "ticket-details",
			"attrPathInAPI": "pages.ticket_view",
			"section": intl.t("portal_designer.tickets"),
			"pageToken": "ticket_view"
	},
	{
			"name": intl.t("portal_designer.announcements_home"),
			"path": "announcements-home",
			"attrPathInAPI": "pages.announcements_home",
			"section": intl.t("portal_designer.announcement"),
			"pageToken": "announcements_home"
	},
	{
			"name": intl.t("portal_designer.announcement_view"),
			"path": "announcement-view",
			"attrPathInAPI": "pages.announcement_view",
			"section": intl.t("portal_designer.announcement"),
			"pageToken": "announcement_view"
	},
	{
			"name": intl.t("portal_designer.pending_approvals"),
			"path": "pending-approvals",
			"attrPathInAPI": "pages.pending_approvals",
			"section": intl.t("portal_designer.approvals"),
			"pageToken": "pending_approvals",
			"featureRequired": "approval_page_customization"
	}];
	let PAGE_SWITCHER_CONSTANTS = [],
			PATH_TRANSLATION_CONSTANTS={},
			PATH_API_CONSTANTS={},
			PAGE_TOKEN_TRANSLATION = {},
			sectionHash={},
			sectionCount = 0;

	PAGES.forEach(page=>{
		if(page.featureRequired && currentAccount && !currentAccount.hasFeature(page.featureRequired)) {
			return;
		}
    PAGE_TOKEN_TRANSLATION[page.pageToken] = page.name;
    PATH_TRANSLATION_CONSTANTS[page.path] = page.name;
    if(page.attrPathInAPI) PATH_API_CONSTANTS[page.path] = page.attrPathInAPI;
    let section = page.section;

    if(PAGE_SWITCHER_CONSTANTS[sectionHash[section]]) PAGE_SWITCHER_CONSTANTS[sectionHash[section]].entries.push(page);
    else{
        sectionHash[section] = sectionCount;
        PAGE_SWITCHER_CONSTANTS[sectionCount++] = {section, entries:[page], section_key: page?.section_key}
    }
	});

	return {
		PAGE_SWITCHER_CONSTANTS,
		PATH_TRANSLATION_CONSTANTS,
		PATH_API_CONSTANTS,
		PAGE_TOKEN_TRANSLATION
	};
}

export default PAGE_SWITCHER_SECTIONS;
