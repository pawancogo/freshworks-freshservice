/**
 * VA On Portal Customization Override
 * Handles search form replacements for VA-enabled portals
 *
 * Regexes here match <section> tags with id="banner-search" or id="search-header" (single or double quotes).
 *
 * Example matches:
 *   <section id="banner-search"> ... </section>
 *   <section class="foo" id='search-header' data-x> ... </section>
 *
 * Pitfalls:
 * - Only the first matching <section> is replaced.
 * - Fails if id is unquoted or HTML is malformed/minified.
 * - Might break the layout if the matched section contains nested sub-sections
 * - Fail/might break the layout if the section is not properly closed
 */

// Initialize global customization overrides
window.customizationOverrides = window.customizationOverrides || {};

window.customizationOverrides.vaOnPortal = {
    // Search patterns and templates
    HOME_SEARCH_REGEX: /<section\s+[^>]*\bid\s*=\s*(['"])banner-search\1[^>]*>[\s\S]*?<\/section>/i,
    HEADER_SEARCH_REGEX: /<section\s+[^>]*\bid\s*=\s*(['"])search-header\1[^>]*>[\s\S]*?<\/section>/i,
    
    HOME_SEARCH_TEMPLATE: "{{> home_search_form config=searchConfig}}",
    HEADER_SEARCH_TEMPLATE: "{{> header_search_form}}",

    shouldRender: function () {
        return window.FEATURES.freddy_agent_enabled;
    },

    render: function () {
        this.replaceHomeSearch();
        this.replaceHeaderSearch();
    },

    replaceHomeSearch: function () {
        if (!window.CUSTOM_PAGES.pages && window.CUSTOM_PAGES.pages.home) return;

        var homePage = window.CUSTOM_PAGES.pages.home;
        var updatedPage = this.replaceSearchInContent(
            homePage, 
            this.HOME_SEARCH_REGEX, 
            this.HOME_SEARCH_TEMPLATE
        );

        if (updatedPage) {
            window.CUSTOM_PAGES.pages.home = updatedPage;
        }
    },

    replaceHeaderSearch: function () {
        if (!window.CUSTOM_PAGES.layout && window.CUSTOM_PAGES.layout.header) return;

        var headerPage = window.CUSTOM_PAGES.layout.header;
        var updatedPage = this.replaceSearchInContent(
            headerPage, 
            this.HEADER_SEARCH_REGEX, 
            this.HEADER_SEARCH_TEMPLATE
        );

        if (updatedPage) {
            window.CUSTOM_PAGES.layout.header = updatedPage;
        }
    },

    replaceSearchInContent: function (content, searchRegex, replacement) {
        if (!content) return;

        var match = content.match(searchRegex);
        return match && content.replace(match[0], replacement);
    }
};