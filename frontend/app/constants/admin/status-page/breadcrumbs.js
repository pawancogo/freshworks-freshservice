/**
 * Centralized breadcrumb configurations for status pages components.
 */

const BREADCRUMB_CONFIGS = {
  CREATE: [
    { titleKey: 'fs.status_page.title_plural', routeKey: 'INDEX' },
    { titleKey: 'fs.status_page.create.title', isLast: true }
  ],

  INDEX: [
    { titleKey: 'fs.status_page.title_plural', routeKey: 'INDEX' },
    { titleKey: 'fs.status_page.manage_and_configure', isLast: true }
  ],

  CUSTOMIZATION: [
    { titleKey: 'fs.status_page.title_plural', routeKey: 'INDEX' },
    { titleKey: 'fs.status_page.manage_and_configure', routeKey: 'MANAGE_CONFIG' },
    { titleKey: 'fs.status_page.customization.title', isLast: true }
  ],

  MANAGE: [
    { titleKey: 'fs.status_page.title_plural', routeKey: 'INDEX' },
    { titleKey: 'fs.status_page.manage_and_configure', routeKey: 'MANAGE_CONFIG' },
    { titleKey: 'fs.status_page.manage', isLast: true }
  ],

  SUBSCRIBERS: [
    { titleKey: 'fs.status_page.title_plural', routeKey: 'INDEX' },
    { titleKey: 'fs.status_page.manage_and_configure', routeKey: 'MANAGE_CONFIG' },
    { titleKey: 'fs.status_page.subscribers.manage_subscribers', isLast: true }
  ],

  SUBSCRIBER_FORM: [
    { titleKey: 'fs.status_page.title_plural', routeKey: 'INDEX' },
    { titleKey: 'fs.status_page.manage_and_configure', routeKey: 'MANAGE_CONFIG' },
    { titleKey: 'fs.status_page.subscribers.manage_subscribers', routeKey: 'SUBSCRIBERS_INDEX' },
    { titleKey: null, isDynamic: true, isLast: true }
  ],

  SECURITY_SETTINGS: [
    { titleKey: 'fs.status_page.title_plural', routeKey: 'INDEX' },
    { titleKey: 'fs.status_page.manage_and_configure', routeKey: 'MANAGE_CONFIG' },
    { titleKey: 'fs.status_page.security_settings.title', isLast: true }
  ],

  EMBEDS: [
    { titleKey: 'fs.status_page.title_plural', routeKey: 'INDEX' },
    { titleKey: 'fs.status_page.manage_and_configure', routeKey: 'MANAGE_CONFIG' },
    { titleKey: 'fs.status_page.status_embeds.title', isLast: true }
  ],

  EMBED_DETAILS: [
    { titleKey: 'fs.status_page.title_plural', routeKey: 'INDEX' },
    { titleKey: 'fs.status_page.manage_and_configure', routeKey: 'MANAGE_CONFIG' },
    { titleKey: 'fs.status_page.status_embeds.title', routeKey: 'EMBEDS_LIST' },
    { titleKey: null, isDynamic: true, isLast: true }
  ]
};

export {
  BREADCRUMB_CONFIGS,
};
