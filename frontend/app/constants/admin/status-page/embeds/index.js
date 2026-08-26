const EMBED_TYPES = {
	BADGE: 'badge',
	WIDGET: 'widget'
}

const EMBEDS_CONFIG = {
	badge: {
		modelName: 'status-page/badge',
		maxLimit: 10,
		newLinkTextKey: 'fs.status_page.status_embeds.badge.new',
		emptyStateMessage: 'fs.status_page.status_embeds.badge.empty_state_message',
		emptyStateImagePath: '/a/assets/images/empty-states/no-status-embeds.svg',
		limitTooltip: 'fs.status_page.status_embeds.badge.limit',
		newRoute: 'admin.status-pages.show.embeds.badges.new',
		editRoute: 'admin.status-pages.show.embeds.badges.show',
	},
	widget: {
		modelName: 'status-page/widget',
		maxLimit: 10,
		newLinkTextKey: 'fs.status_page.status_embeds.widget.new',
		emptyStateMessage: 'fs.status_page.status_embeds.widget.empty_state_message',
		emptyStateImagePath: '/a/assets/images/empty-states/no-status-embeds.svg',
		limitTooltip: 'fs.status_page.status_embeds.widget.limit',
		newRoute: 'admin.status-pages.show.embeds.widgets.new',
		editRoute: 'admin.status-pages.show.embeds.widgets.show',
	}
}

const EMBED_SETUP_LINK = "https://support.freshservice.com/en/support/solutions/articles/50000010030-configuring-badges-and-widgets-for-a-status-page";

export {
	EMBED_TYPES,
	EMBEDS_CONFIG,
	EMBED_SETUP_LINK
}
