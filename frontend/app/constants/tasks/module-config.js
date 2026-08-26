import { EMBER_ROUTES } from 'freshservice/constants/ember-route';

const MODULE_CONFIG = {
  module: 'task',
  modulePlural: 'tasks',
  viewIdKey: "view",
  viewIndexRoute: EMBER_ROUTES.tasks.view.index.name,
  viewRoute: EMBER_ROUTES.tasks.view.show.name,
  defaultView: 'my_tasks', // Will be changed once we implement views
  moduleViewModel: "task-filter",
  tasksCacheKey: "tasks", // We are storing all task related localstorage data under this key
  agentKey: 'ownerId',
  includeBusinessAgentsForAssign: true,
  completedStatusId: 3,
  apiViewIdKey: "filter",
  columnCustomizer: {
    // skipHeaders removes the headers from being shown in UI, the removed headers will be mapped
    // to the sorted position of the value assigned to the key
    // ex => position of display_id will be same as title when saving the columns
    skipHeaders: { display_id: 'title' }
  },
  bulkActions: {
    successMessage: {
      assign: 'fs.tasks.bulk_actions.success_messages.tasks_assigned',
      markComplete: 'fs.tasks.bulk_actions.success_messages.tasks_marked_complete'
    },
    failureMessageSingular: {
      assign: 'fs.tasks.bulk_actions.error_codes',
      markComplete: 'fs.tasks.bulk_actions.error_codes'
    },
    failureMessagePlural: {
      assign: 'fs.tickets.assign_failure_message',
      markComplete: 'fs.tasks.bulk_actions.error_messages.mark_as_complete_failure'
    }
  },
  urls: {
    bulkUpdate: "tasks/update_multiple",
    markAsComplete: 'tasks/update_multiple',
    bulkDelete: 'tasks/delete_multiple?ids='
  },
  // key used to store data in localStorage
  queryHashKey: "tasksListQueryHash",
  selectedViewIdKey: "tasksListSelectedView",
  queryParams: ['per_page', 'page', 'order_by', 'order_type', 'query_hash', 'default_query'],
  hideSearchField: true,
  allowBulkUpdate: true,
  fieldNameToHintComponentMap: { "taskable_type": "ui-components/form-fields/field-hint" },
  viewList: {
    burgerMenuCustomClass: 'module-view-list',
    menuTriggerCustomClass: 'module-view-list-trigger'
  },
  viewActions: {
    permissions: {
      //users who has access only can able to view task list page
      canCreateAndUpdateView: true
    }
  },
  moduleSpecificTaskStatusChoice:{},
  taskableType: {
    'Helpdesk::Ticket': "ticket",
    'Itil::Problem': "problem",
    'Itil::Change': "change",
    'Itil::Release': "release",
    'Freshrelease::Projects': "project" 
  },
  taskableFields : ['ticket', 'problem', 'change', 'release']
}

export default MODULE_CONFIG;
