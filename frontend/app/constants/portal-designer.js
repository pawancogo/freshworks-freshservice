import { A } from '@ember/array';

const PORTAL_HOME_URL = '/support/home';
const PORTAL_HOME_DESIGNER_URL = '/support/home?designer=true';

const EDITOR_COMPONENT_PREFIX = 'portal-designer/sidebar/edit/';

const ADMIN_LANG_URL = '/admin/manage_languages';

const STOCK_BACKGROUND_IMAGES = A([{
	name: 'default',
	image: 'none, url("/assets/portal_v2/hero-left.svg"), url("/assets/portal_v2/hero-right.svg"), linear-gradient(356.12deg, rgb(87, 86, 209) 0%, rgb(57, 36, 167) 100%)',
	thumbnailURL: '/a/assets/images/portal-designer/banner-thumbnails/default.png',
	background: 'none, url("/assets/portal_v2/hero-left.svg") left bottom no-repeat, url("/assets/portal_v2/hero-right.svg") right bottom no-repeat, linear-gradient(356.12deg, rgb(87, 86, 209) 0%, rgb(57, 36, 167) 100%)'
}, {
	name: 'celebration',
	image: 'url("/a/assets/images/portal-designer/portal-banners/celebration.png")',
	thumbnailURL: '/a/assets/images/portal-designer/banner-thumbnails/celebration.png',
}, {
	name: 'desert',
	image: 'url("/a/assets/images/portal-designer/portal-banners/desert.png")',
	thumbnailURL: '/a/assets/images/portal-designer/banner-thumbnails/desert.png'
}, {
	name: 'halloween',
	image: 'url("/a/assets/images/portal-designer/portal-banners/halloween.png")',
	thumbnailURL: '/a/assets/images/portal-designer/banner-thumbnails/halloween.png'
}, {
	name: 'leaf-green',
	image: 'url("/a/assets/images/portal-designer/portal-banners/leaf-green.png")',
	thumbnailURL: '/a/assets/images/portal-designer/banner-thumbnails/leaf-green.png'
}, {
	name: 'light',
	image: 'url("/a/assets/images/portal-designer/portal-banners/light.png")',
	thumbnailURL: '/a/assets/images/portal-designer/banner-thumbnails/light.png'
}, {
	name: 'winter',
	image: 'url("/a/assets/images/portal-designer/portal-banners/winter.png")',
	thumbnailURL: '/a/assets/images/portal-designer/banner-thumbnails/winter.png'
}]);

const BACKGROUND_SIZE_FIT_VALUE = 'cover';

const CARD_IMAGES = [{
  url: '/a/assets/images/portal-designer/card-images/solutions.svg',
  altText: ''
}, {
  url: '/a/assets/images/portal-designer/card-images/customer-satisfaction.svg',
  altText: ''
}, {
  url: '/a/assets/images/portal-designer/card-images/service_catalog.svg',
  altText: ''
},{
  url: '/a/assets/images/portal-designer/card-images/incident.svg',
  altText: ''
},{
  url: '/a/assets/images/portal-designer/card-images/employee_onboarding.svg',
  altText: ''
},{
  url: '/a/assets/images/portal-designer/card-images/change.svg',
  altText: ''
},{
  url: '/a/assets/images/portal-designer/card-images/approvals.svg',
  altText: ''
},{
  url: '/a/assets/images/portal-designer/card-images/employee_offboarding.svg',
  altText: ''
}];

const DEFAULT_IMAGE = '/assets/portal_v2/image-bordered.svg'

const RTL_LANGUAGES = ['ar', 'he'];

const COLORS_AND_FONTS = "colors-and-fonts";
const HOME_PAGE_DESIGNER = "home-page-designer";
const PENDING_APPROVALS = "pending-approvals";

const DESIGNER_PAGES = [HOME_PAGE_DESIGNER, COLORS_AND_FONTS];

const INIT_UNSAVED_CHANGES = {content: { pages: {}, template: { preferences: { } }, portal: {}, translations: {} } };
const WIDGETS = [
	{
		name: 'text',
		image: 'text-widget-image'
	},
	{
		name: 'image',
		image: 'image'
	},
	{
		name: 'button',
		image: 'button'
	},
	{
		name: 'card',
		image: 'card'
	}
];

const DEFAULT_CUSTOM_BUTTON = {
	fontSize: 14,
	fontMinSize: 1,
	borderMinSize: 0,
	borderRadius: 4,
	fontColor: '#475867',
	fillColor:'#FFFFFF',
	borderColor:'#475867'
}

const CUSTOM_BUTTON_PROPERTIES = {
	fontColor: {name: 'font-color', propertyName: 'color'},
	fillColor: {name: 'fill-color', propertyName: 'background-color'},
	borderColor: {name: 'border-color', propertyName: 'border-color'}
}

const BUTTON_TYPES = ["primary", "secondary", "warning", "link", "custom"]


const DESGINER_DEFAULT_PAGE = "home-page-designer";

const EDITOR_PAGES = ["head", "header", "footer", "layout", "custom-css","search-results", "search-layout", "user-signup", "portal-home","announcements-home", "announcement-view", "solutions-home", "solution-category", "articles-list", "article-view", "ticket-details", "tickets-list", "new-ticket", "pending-approvals"];

const HANDLEBARS_CDN_PATH = "/assets/cdn/handlebars.js";

const CODE_EDITOR_ALLOWED_OPTIONS = ["fullScreen", "value", "mode"];

const PORTAL_PREVIEW_TAB_NAME = "portal_v2_preview"

const EDITOR_CODE_MODE = {
	'custom-css': { name:"css", base: "text/css" },
	'head': "text/html",
	'default': { name: "handlebars", base: "text/html" }
}

const HIDE_AND_SHOW_DISPLAY_VALUE = {
	'none': 'none',
	'block': 'block'
}

const MAPPING_PORTAL_KEYS = {
	"portal-logo": {name: "logo_url", iteration: 2},
	"portal-name": {name: "name", iteration: 2},
	"linkback-url": {name:"linkback_url", iteration: 1},
	"helpdesk-number": {name: "contact_info", iteration: 1}
}

const HEADER_ELEMENTS = ["portal-logo", "portal-name", "linkback-url", "helpdesk-number"]

const IMAGE_SIZE_UNIT = "px";

const SUPPORT_ARTICLE_LINK = "https://support.freshservice.com/support/solutions/articles/50000005600";

const SANITIZE_OPTIONS = { ADD_ATTR: ['target'] }

export {
	INIT_UNSAVED_CHANGES,
	PORTAL_HOME_URL,
	PORTAL_HOME_DESIGNER_URL,
	EDITOR_COMPONENT_PREFIX,
	DESIGNER_PAGES,
	EDITOR_PAGES,
	HANDLEBARS_CDN_PATH,
	DESGINER_DEFAULT_PAGE,
	CODE_EDITOR_ALLOWED_OPTIONS,
	STOCK_BACKGROUND_IMAGES,
  BACKGROUND_SIZE_FIT_VALUE,
	ADMIN_LANG_URL,
	RTL_LANGUAGES,
	PORTAL_PREVIEW_TAB_NAME,
	COLORS_AND_FONTS,
	PENDING_APPROVALS,
	EDITOR_CODE_MODE,
  CARD_IMAGES,
	WIDGETS,
	BUTTON_TYPES,
	DEFAULT_CUSTOM_BUTTON,
	CUSTOM_BUTTON_PROPERTIES,
	DEFAULT_IMAGE,
	HIDE_AND_SHOW_DISPLAY_VALUE,
	MAPPING_PORTAL_KEYS,
	HEADER_ELEMENTS,
	IMAGE_SIZE_UNIT,
	SUPPORT_ARTICLE_LINK,
	HOME_PAGE_DESIGNER,
	SANITIZE_OPTIONS
};
