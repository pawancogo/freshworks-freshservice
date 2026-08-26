import { create, count, clickable, isVisible, visitable, text, fillable } from 'ember-cli-page-object';

export default create({
	workspacePrimaryCount: count('[data-test-id="primary-workspace"]'),
	workspaceDraftCount: count('[data-test-id="draft-workspace"]'),
	moveTicketsBtn: clickable('#migrate-tickets-link'),
	visit: visitable('/admin/workspaces'),
	quickAddContent: text('[data-test-id="qa-ws-content"]'),
	createWs: isVisible('[data-test-id="create-ws"].disabled'),
	searchBox: fillable('.workspace-search .search-box .search-text-box')
});
