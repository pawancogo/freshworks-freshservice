export const PAGE_BRANDING_SCHEMA = {
	name: 'status-page-page-branding-form',
	formOptions: { class: 'ember-form' },
	fields: [
		{
			name: 'page-branding-render-component',
			inputType: 'render-component',
			fieldOptions: {
				componentPath: 'admin/status-page/customization/color-font-picker',
			},
			fields: [
			],
		}
	],
};

export const PAGE_BRANDING_CONTENT = [
  {
    "title": "fs.status_page.customization.page_branding.background_color.title",
    "content": [
      {
        "label": "fs.status_page.customization.page_branding.background_color.body",
        "name": "body_bg_color"
      },
      {
        "label": "fs.status_page.customization.page_branding.background_color.header",
        "name": "header_bg_color"
      },
      {
        "label": "fs.status_page.customization.page_branding.background_color.footer",
        "name": "footer_bg_color"
      }
    ]
  },
  {
    "title": "fs.status_page.customization.page_branding.link_color.title",
    "content": [
      {
        "label": "fs.status_page.customization.page_branding.link_color.link_text_color",
        "name": "link_color"
      },
      {
        "label": "fs.status_page.customization.page_branding.link_color.link_hover_color",
        "name": "link_hover_color"
      }
    ]
  },
  {
    "title": "fs.status_page.customization.page_branding.tab_color.title",
    "content": [
      {
        "label": "fs.status_page.customization.page_branding.tab_color.active_background",
        "name": "tab_active_bg_color"
      },
      {
        "label": "fs.status_page.customization.page_branding.tab_color.active_tab_color",
        "name": "tab_active_color",
        "class": "end-flex"
      },
      {
        "label": "fs.status_page.customization.page_branding.tab_color.inactive_background",
        "name": "tab_inactive_bg_color"
      },
      {
        "label": "fs.status_page.customization.page_branding.tab_color.inactive_tab_color",
        "name": "tab_inactive_color"
      }
    ]
  },
  {
    "title": "fs.status_page.customization.page_branding.form.title",
    "content": [
      {
        "label": "fs.status_page.customization.page_branding.form.divider",
        "name": "divider_color"
      },
      {
        "label": "fs.status_page.customization.page_branding.form.primary_button_color",
        "name": "button_bg_color"
      }
    ]
  },
  {
    "title": "fs.status_page.customization.page_branding.portal.title",
    "content": [
      {
        "label": "fs.status_page.customization.page_branding.portal.base_font",
        "name": "base_font",
        "type": "font"
      },
      {
        "label": "fs.status_page.customization.page_branding.portal.color",
        "name": "base_color",
        "class": "end-flex"
      },
      {
        "label": "fs.status_page.customization.page_branding.portal.header_font",
        "name": "heading_font",
        "type": "font"
      },
      {
        "label": "fs.status_page.customization.page_branding.portal.color",
        "name": "heading_color",
        "class": "end-flex"
      },
      {
        "label": "fs.status_page.customization.page_branding.portal.secondary_font",
        "name": "secondary_font",
        "type": "font"
      },
      {
        "label": "fs.status_page.customization.page_branding.portal.color",
        "name": "secondary_color"
      }
    ]
  }
];

export const PAGE_FONTS = [
	"Helvetica Neue", "Helvetica", "Verdana", "Georgia", "Tahoma", "Trebuchet MS",
	"Source Sans Pro", "Droid Sans", "Lato", "Arvo", "Droid Serif", "Oswald",
	"Open Sans Condensed", "Open Sans", "Merriweather", "Roboto Condensed", "Roboto",
	"Varela Round", "System Font Stack"
];

export const CUSTOMIZATION_PROPERTIES = [
  'base_color', 'link_color', 'body_bg_color', 'divider_color', 'heading_color', 'button_bg_color',
  'footer_bg_color', 'header_bg_color', 'secondary_color', 'link_hover_color', 'tab_active_color',
  'tab_inactive_color', 'tab_active_bg_color', 'tab_inactive_bg_color'
];

export const SYSTEM_FONT_STACK_VALUE = '-apple-system, BlinkMacSystemFont, "Segoe UI", "Roboto", "Helvetica Neue", Arial, sans-serif';
export const SYSTEM_FONT_STACK_LABEL = 'System Font Stack';