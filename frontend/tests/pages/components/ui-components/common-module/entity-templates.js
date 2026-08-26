import { create, isVisible, clickable, fillable, collection, text } from 'ember-cli-page-object';

export default create({
	isTemplatesRendered: isVisible('.entity-template'),
	hasTemplatesDropdown: isVisible('.template-list-dropdown'),
	hasClearTemplatesBtn: isVisible('.clear-template'),
	haRecentTemplates: isVisible('.recent-templates'),
	hasCreateTemplateBtn: isVisible('.create-template'),
	hasTemplateSearch: isVisible('[data-test-field-name="template"] .ember-power-select-search'),
	hasWorkspaceLogoInDropdown: isVisible('.ws-logo '),

	recentTemplates: collection('.recent-templates .recent-template-list-item', {
		templateName: text('.recent-template-link'),
	}),
	applyRecentTemplate: clickable('.recent-templates .recent-template-list-item button'),
	triggerTemplateDropdown: clickable('[data-test-field-name="template"] .ember-basic-dropdown-trigger'),
	clearAppliedTemplate: clickable('.clear-template'),

	searchTemplate: fillable('[data-test-field-name="template"] .ember-power-select-search-input'),
	templateGroups: collection('.ember-power-select-group', {
		groupName: text('.ws-name'),
		templates: collection('.ember-power-select-option'),
	}),
	globalTemplateGroups: collection('.ember-power-select-group:has(.global-template-option)', {
		groupName: text('.ws-name'),
		templates: collection('.ember-power-select-option'),
	}),
	nonGlobalTemplateGroups: collection('.ember-power-select-group:not(:has(.global-template-option))', {
		groupName: text('.ws-name'),
		templates: collection('.ember-power-select-option'),
	})
});
