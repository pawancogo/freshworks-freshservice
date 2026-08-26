// TPCR Adjacent items navigation constants.
const TOOLTIP_DELAY = 300;
const PREV_BTN_CLASS = 'item-nav-btn prev-item btn';
const NEXT_BTN_CLASS = 'item-nav-btn next-item btn';

// Add TR modules here when required.
const ADJACENT_ITEMS_SUPPORTED_MODULES = ['changes', 'problems', 'releases'];

// default views that does not support adjacent item navigation in their respective details view.
const ADJACENT_ITEMS_UNSUPPORTED_VIEWS = ['deleted', 'spam'];
const RIGHT_DIRECTION = 'right';
const LEFT_DIRECTION = 'left';

const DEFAULT_ORDER_BY = 'created_at';
const DEFAULT_ORDER_TYPE = 'desc';
const DEFAULT_PER_PAGE = 30;

export {
	TOOLTIP_DELAY,
	PREV_BTN_CLASS,
	NEXT_BTN_CLASS,
	RIGHT_DIRECTION,
	LEFT_DIRECTION,
	ADJACENT_ITEMS_UNSUPPORTED_VIEWS,
	ADJACENT_ITEMS_SUPPORTED_MODULES,
	DEFAULT_ORDER_BY,
	DEFAULT_ORDER_TYPE,
	DEFAULT_PER_PAGE
};
