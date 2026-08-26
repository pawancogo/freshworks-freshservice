const FONTS = [
	"Helvetica Neue", "Helvetica", "Verdana", "Georgia", "Tahoma", "Trebuchet MS",
	"Source Sans Pro", "Droid Sans", "Lato", "Arvo", "Droid Serif", "Oswald",
	"Open Sans Condensed", "Open Sans", "Merriweather", "Roboto Condensed", "Roboto",
	"Varela Round"
]
const GOOGLE_FONT_URL = 'https://fonts.googleapis.com/css?family=Open+Sans+Condensed:700|Source+Sans+Pro|Droid+Sans|Lato|Arvo|Droid+Serif|Oswald|Open+Sans|Merriweather|Roboto+Condensed|Roboto|Varela+Round';
const COLORS_AND_FONTS_PREFERENCES = [{
	type: "background",
	key: "portal_designer.background_color",
	properties: [{
		field: "bg_color",
		key: "portal_designer.body"
	}, {
		field: "header_color",
		key: "portal_designer.header"
	}, {
		field: "footer_color",
		key: "portal_designer.footer"
	}]
}, {
	type: "navigationMenu",
	key: "portal_designer.navigation_menu",
	properties: [{
		field: "nav_background",
		key: "portal_designer.background_color"
	}, {
		field: "nav_active",
		key: "portal_designer.nav_active"
	}, {
		field: "nav_hover",
		key: "portal_designer.nav_hover"
	}]
}, {
	type: "portal_fonts",
	key: "portal_designer.portal_fonts",
	properties: [{
		field: "baseFont",
		key: "portal_designer.base_font",
		type: 'font'
	}, {
		field: "textColor",
		key: "portal_designer.base_color"
	}, {
		field: "headingsFont",
		key: "portal_designer.heading_font",
		type: 'font'
	}, {
		field: "headingsColor",
		key: "portal_designer.heading_color"
	}, {
		field: "secondaryFont",
		key: "portal_designer.secondary_font",
		type: 'font'
	}, {
		field: "secondaryColor",
		key: "portal_designer.secondary_color"
	}]
}, {
	type: "linkColor",
	key: "portal_designer.link_color",
	properties: [{
		field: "linkColor",
		key: "portal_designer.link_text"
	}, {
		field: "linkColorHover",
		key: "portal_designer.link_text_hover"
	}]
}];

const COLORS_AND_FONTS_COMPONENT_NAME = 'portal-designer/sidebar/colors-and-fonts';

export {
	COLORS_AND_FONTS_COMPONENT_NAME,
	COLORS_AND_FONTS_PREFERENCES,
	FONTS,
	GOOGLE_FONT_URL
}