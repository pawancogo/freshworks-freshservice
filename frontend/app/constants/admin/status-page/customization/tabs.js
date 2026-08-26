const TAB_SETTINGS = [
  {
      name: 'page-information-pane',
      route: 'admin.status-pages.show.customization.page-information',
      title: 'fs.status_page.customization.page_information'
  },
  {
      name: 'email-pane',
      route: 'admin.status-pages.show.customization.email-settings',
      title: 'fs.common.email'
  },
  {
      name: 'page-branding-pane',
      route: 'admin.status-pages.show.customization.page-branding',
      title: 'fs.status_page.customization.page_branding.title'
  },
  {
    name: 'custom-status-pane',
    route: 'admin.status-pages.show.customization.custom-status',
    title: 'fs.status_page.customization.custom_status.title',
    previewComponent: "admin/status-page/preview/custom-status"
  },
  {
      name: 'advanced-pane',
      route: 'admin.status-pages.show.customization.advanced',
      title: 'fs.status_page.customization.advanced.title'
  }
];

export {
  TAB_SETTINGS
};
