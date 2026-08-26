SCHEDULE_MAINTENANCE_CONSTANTS = {
  STATUS_MAINTENANCE_STATUS: {
    0: 'js_translations.change_windows.schedule_maintenance.status.upcoming',
    1: 'js_translations.change_windows.schedule_maintenance.status.ongoing',
    2: 'js_translations.change_windows.schedule_maintenance.status.completed'
  },
  
  STATUS_MAINTENANCE_STATUS_CLASS: {
    0: 'upcoming',
    1: 'ongoing',
    2: 'completed'
  },
  
  CHANNEL_TYPES : {
    ASSOCIATE_MAINTENANCE_WINDOW: 'ASSOCIATE_MAINTENANCE_WINDOW',
    SCHEDULE_MAINTENANCE_CREATE: 'SCHEDULE_MAINTENANCE_CREATE',
    SCHEDULE_MAINTENANCE_DETAILS: 'SCHEDULE_MAINTENANCE_DETAILS',
    SCHEDULE_MAINTENANCE_DELETE: 'SCHEDULE_MAINTENANCE_DELETE',
    SCHEDULE_MAINTENANCE_POST_UPDATES: 'SCHEDULE_MAINTENANCE_POST_UPDATES',
  },

  API_URL_LIST: {
    STATUS_PAGES: API_V2_PATH + "/ws/{workspaceId}/status-pages",
    STATUS_MAINTENANCE: API_V2_PATH + "/changes/{changeId}/status-pages/{statusPageId}/maintenances/{statusPageRefId}",
  }
}
