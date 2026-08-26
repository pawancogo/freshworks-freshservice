const RELATED_ARTICLES = 'relatedArticles';
const RELATED_ARTICLES_WIDGET_ID = 'related-articles';

const DEFAULT_WIDGET_ICONS = [
	{
		id: RELATED_ARTICLES,
		widgetId: RELATED_ARTICLES_WIDGET_ID,
		default: true,
		isAccordion: true,
		widgetClass: 'ticket-quick-icon ticket-default-icon',
		svgName: 'dew-related-article',
		tooltipClass: 'info-tooltip-container quick-action-tooltip',
		tooltipText: 'fs.tickets.articles.related_articles'
	}
];

export {
	DEFAULT_WIDGET_ICONS,
	RELATED_ARTICLES_WIDGET_ID
};