const NATIVE_APP_INSTALL = 'install';
const NATIVE_APP_UNINSTALL = 'delete';
const NATIVE_APP_UPDATE  = 'settingsUpdate';
const NATIVE_APP_VERSION_UPDATE  = 'update';


const NATIVE_APP_INSTALL_REDIRECT = 'oauth_redirect_install';
const NATIVE_APP_INSTALL_PAGE = 'auth_form_install';
const NATIVE_APP_INSTALL_DIRECT = 'direct_app_install';

const MARKETPLACE_GALLERY_URL = '/a/admin/marketplace/gallery';
const GALLERY_PREREQUISITE_URL = "gallery_v2_prerequisites/update_cache";

const GALLERY_FRAME_ID = 'gallery-frame';
const GALLERY_VIEW_ID = 'gallery-view';


const NATIVE_APPS = {
  'jira-freshservice': {
    'install': '/integrations/marketplace_apps/jira/install',
    'delete': '/integrations/marketplace_apps/jira/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/jira/edit'
  },
  "salesforce-freshservice": {
    'install': '/integrations/marketplace_apps/salesforce/install',
    'delete': '/integrations/marketplace_apps/salesforce/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/salesforce/edit'
  },
  'msteams-freshservice': {
    'install': '/integrations/marketplace_apps/msteams/install',
    'delete': '/integrations/marketplace_apps/msteams/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/msteams/edit'
  },
  'yammer': {
    'install': '/integrations/marketplace_apps/yammer/install',
    'delete': '/integrations/marketplace_apps/yammer/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/yammer/edit'
  },
  'google_calendar-freshservice': {
    'install': '/integrations/marketplace_apps/google_calendar/install',
    'delete': '/integrations/marketplace_apps/google_calendar/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/google_calendar/edit'
  },
  'quickbooks-freshservice': {
    'install': '/integrations/marketplace_apps/quickbooks/install',
    'delete': '/integrations/marketplace_apps/quickbooks/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/quickbooks/edit'
  },
  'dropbox-freshservice': {
    'install': '/integrations/marketplace_apps/dropbox/install',
    'delete': '/integrations/marketplace_apps/dropbox/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/dropbox/edit'
  },
  'slack-freshservice': {
    'install': '/integrations/marketplace_apps/slack/install',
    'delete': '/integrations/marketplace_apps/slack/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/slack/edit'
  },
  'sharepoint-freshservice': {
    'install': '/integrations/marketplace_apps/sharepoint/install',
    'delete': '/integrations/marketplace_apps/sharepoint/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/sharepoint/edit'
  },
  'google_analytics-freshservice': {
    'install': '/integrations/marketplace_apps/google_analytics/install',
    'delete': '/integrations/marketplace_apps/google_analytics/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/google_analytics/edit'
  },
  'freshbooks-freshservice': {
    'install': '/integrations/marketplace_apps/freshbooks/install',
    'delete': '/integrations/marketplace_apps/freshbooks/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/freshbooks/edit'
  },
  'box-freshservice': {
    'install': '/integrations/marketplace_apps/box/install',
    'delete': '/integrations/marketplace_apps/box/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/box/edit'
  },
  'office365-freshservice': {
    'install': '/integrations/marketplace_apps/office365/install',
    'delete': '/integrations/marketplace_apps/office365/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/office365/edit'
  },
  'bomgar': {
    'install': '/integrations/marketplace_apps/bomgar/install',
    'delete': '/integrations/marketplace_apps/bomgar/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/bomgar/edit'
  },

  'harvest-freshservice' :{
    'install': '/integrations/marketplace_apps/harvest/install',
    'delete': '/integrations/marketplace_apps/harvest/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/harvest/edit'
  },
  'aws' :{
    'install': '/integrations/marketplace_apps/aws/install',
    'delete': '/integrations/marketplace_apps/aws/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/aws/edit'
  },
  'chrome-connector' : {
    'install': '/integrations/marketplace_apps/chrome-connector/install',
    'delete': '/integrations/marketplace_apps/chrome-connector/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/chrome-connector/edit'
  },
  'docusign' :{
    'install': '/integrations/marketplace_apps/docusign/install',
    'delete': '/integrations/marketplace_apps/docusign/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/docusign/edit'
  },
  'google_drive-freshservice' :{
    'install': '/integrations/marketplace_apps/google_drive/install',
    'delete': '/integrations/marketplace_apps/google_drive/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/google_drive/edit'
  },
  'pagerduty': {
    'install': '/integrations/marketplace_apps/pagerduty/install',
    'delete': '/integrations/marketplace_apps/pagerduty/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/pagerduty/edit'
  },
  'sugarcrm-freshservice' : {
    'install': '/integrations/marketplace_apps/sugarcrm/install',
    'delete': '/integrations/marketplace_apps/sugarcrm/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/sugarcrm/edit'
  },
  'pivotal_tracker-freshservice': {
    'install': '/integrations/marketplace_apps/pivotal_tracker/install',
    'delete': '/integrations/marketplace_apps/pivotal_tracker/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/pivotal_tracker/edit'
  },
  'logmein-freshservice': {
    'install': '/integrations/marketplace_apps/logmein/install',
    'delete': '/integrations/marketplace_apps/logmein/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/logmein/edit'
  },
  'surveymonkey-freshservice': {
    'install': '/integrations/marketplace_apps/surveymonkey/install',
    'delete': '/integrations/marketplace_apps/surveymonkey/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/surveymonkey/edit'    
  },
  'jamf': {
    'install': '/integrations/marketplace_apps/jamf/install',
    'delete': '/integrations/marketplace_apps/jamf/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/jamf/edit' 
  },
  'asset_label_designer': {
    'install': '/integrations/marketplace_apps/asset_label_designer/install',
    'delete': '/integrations/marketplace_apps/asset_label_designer/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/asset_label_designer/edit' 
  },
  'okta': {
    'install': '/integrations/marketplace_apps/okta/install',
    'delete': '/integrations/marketplace_apps/okta/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/okta/edit' 
  },
  'gsuite' : {
    'install': '/integrations/marketplace_apps/gsuite/install',
    'delete': '/integrations/marketplace_apps/gsuite/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/gsuite/edit' 
  },
  'azure': {
    'install': '/integrations/marketplace_apps/azure_ad/install',
    'delete': '/integrations/marketplace_apps/azure_ad/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/azure_ad/edit' 
  },
  'sfb': {
    'install': '/integrations/marketplace_apps/sfb/install',
    'delete': '/integrations/marketplace_apps/sfb/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/sfb/edit' 
  },
  'workflow_max-freshservice' :{
    'install': '/integrations/marketplace_apps/workflow_max/install',
    'delete': '/integrations/marketplace_apps/workflow_max/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/workflow_max/edit' 
  },
  'google_contacts-freshservice': {
    'install': '/integrations/marketplace_apps/google_contacts/install',
    'delete': '/integrations/marketplace_apps/google_contacts/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/google_contacts/edit' 
  },
  'service_bot_slack-freshservice': {
    'install': '/integrations/marketplace_apps/service_bot_slack/install',
    'delete': '/integrations/marketplace_apps/service_bot_slack/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/service_bot_slack/edit' 
  },
  'cti-freshservice': {
    'install': '/integrations/marketplace_apps/cti/install',
    'delete': '/integrations/marketplace_apps/cti/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/cti/edit' 
  },
  'one_drive-freshservice': {
    'install': '/integrations/marketplace_apps/one_drive/install',
    'delete': '/integrations/marketplace_apps/one_drive/uninstall',
    'settingsUpdate': '/integrations/marketplace_apps/one_drive/edit'
  }
};

const INTERFACE_API_TIMEOUT = 15000;
export {
  NATIVE_APPS,
  NATIVE_APP_INSTALL,
  NATIVE_APP_UNINSTALL,
  NATIVE_APP_UPDATE,
  NATIVE_APP_VERSION_UPDATE,
  NATIVE_APP_INSTALL_REDIRECT,
  NATIVE_APP_INSTALL_PAGE,
  NATIVE_APP_INSTALL_DIRECT,
  MARKETPLACE_GALLERY_URL,
  INTERFACE_API_TIMEOUT,
  GALLERY_FRAME_ID,
  GALLERY_VIEW_ID,
  GALLERY_PREREQUISITE_URL
};
