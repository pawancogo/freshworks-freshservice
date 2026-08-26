# frozen_string_literal: true
module Export::Project::Constants
  ACCOUNT_PROJECTS_QUERY = 'SELECT * FROM projects WHERE account_id = ?'
  MEMBERS_BY_ACCOUNT_ID_QUERY = 'SELECT pm.* FROM project_members pm, projects p WHERE pm.project_id = p.id AND pm.account_id = p.account_id AND pm.account_id = ?'
  TASKS_BY_ACCOUNT_ID_QUERY = "SELECT it.id, it.user_id, if(it.owner_id=(SELECT pm.user_id FROM project_members pm WHERE pm.user_id = it.owner_id AND pm.project_id = it.taskable_id AND pm.account_id = it.account_id),it.owner_id, NULL) owner_id, it.account_id, it.display_id, it.status, it.taskable_id, it.taskable_type, it.due_date, it.notify_before, it.deleted, it.title, it.description, it.created_at, it.updated_at, it.closed_at, it.group_id, it.parent_id, it.root_id, it.start_date, it.dependencies_count, it.taskable_display_id, it.wf_event_id FROM itil_tasks it, projects p WHERE it.taskable_id = p.id AND it.account_id = ? AND it.taskable_type = 'Project'"
  TIME_SHEETS_BY_ACCOUNT_ID_QUERY = "SELECT hts.* FROM helpdesk_time_sheets hts, projects p WHERE hts.workable_id = p.id AND hts.account_id  = p.account_id AND p.account_id = ? AND hts.workable_type = 'Project'"
  TIME_WATCHERS_BY_ACCOUNT_ID_QUERY = "SELECT tw.* FROM task_watchers tw, (SELECT it.* FROM itil_tasks it, projects p WHERE it.taskable_id = p.id AND it.taskable_type = 'Project') tsk WHERE tsk.id = tw.task_id AND tw.account_id = ?"
  ATTACHMENTS_BY_ACCOUNT_ID_QUERY = "SELECT * FROM itil_attachments WHERE attachable_id in (select p.id from projects p where p.account_id = ? UNION SELECT it.id FROM itil_tasks it, projects p WHERE it.account_id = ? AND it.taskable_id = p.id AND it.taskable_type = 'Project') AND account_id = ? AND attachable_type IN ('Project', 'Itil::ItTask')"
  ACCOUNT_USERS_QUERY = 'SELECT id, name, email, created_at, updated_at, time_zone FROM users WHERE account_id= ? AND id IN (SELECT user_id FROM project_members WHERE account_id = ? UNION SELECT user_id FROM task_watchers where account_id = ?)'
  TASK_COMMENTS_BY_ACCOUNT_ID_QUERY = "SELECT tc.* FROM task_comments tc, (SELECT it.* FROM itil_tasks it, projects p WHERE it.taskable_id = p.id AND it.taskable_type = 'Project') tsk WHERE tsk.id = tc.task_id AND tc.account_id = ?"
  TASK_DEPENDENCIES_QUERY = 'SELECT td.* FROM task_dependencies td, projects p WHERE td.project_id = p.id AND td.account_id = ?'
  PROJECT_TICKET_ASSOCIATION_QUERY = 'SELECT `helpdesk_tickets`.display_id as remote_resource_id, `helpdesk_tickets`.subject, `helpdesk_tickets`.ticket_type as remote_resource_type, `itil_tickets`.project_id FROM `helpdesk_tickets` INNER JOIN itil_tickets ON helpdesk_tickets.id = itil_tickets.ticket_id and helpdesk_tickets.account_id = itil_tickets.account_id WHERE `helpdesk_tickets`.`account_id` = ? AND `helpdesk_tickets`.`account_id` = ? AND (spam=0 AND helpdesk_tickets.deleted=0 AND status > 0) AND (itil_tickets.project_id IS NOT NULL)'
  PROJECT_CHANGE_ASSOCIATION_QUERY = "SELECT `itil_changes`.display_id as remote_resource_id, `itil_changes`.subject, `itil_changes`.project_id, 'Change' as remote_resource_type FROM `itil_changes` WHERE `itil_changes`.`account_id` = ? AND `itil_changes`.`account_id` = ? AND `itil_changes`.`deleted` = 0 AND (project_id IS NOT NULL)"
  PROJECT_ASSET_ASSOCIATION_QUERY = "SELECT `cmdb_config_items`.display_id as remote_resource_id, `cmdb_config_items`.name as subject, `cmdb_requests`.requestable_id as project_id, 'Asset' as remote_resource_type FROM `cmdb_config_items` INNER JOIN cmdb_requests ON cmdb_requests.item_id = cmdb_config_items.id AND cmdb_requests.account_id = cmdb_config_items.account_id WHERE `cmdb_config_items`.`account_id` = ? AND `cmdb_config_items`.`account_id` = ? AND (cmdb_requests.requestable_type = 'Project')"
  ACCOUNT_HIGH_USERS_QUERY = 'SELECT id, name, email, created_at, updated_at, time_zone FROM users WHERE account_id= ? AND helpdesk_agent = 1 AND id IN (SELECT DISTINCT user_id FROM project_members WHERE account_id = ? UNION SELECT DISTINCT user_id FROM task_watchers where account_id = ?)'

  S3_BASE_FOLDER = 'fs_fr_pm_data_bucket'
  S3_ACCOUNT_PM_FOLDER = "#{S3_BASE_FOLDER}/%{account_id}"
  MIGRATION_FLAG = 'PROJECT_MIGRATION_IN_PROGRESS:%{account_id}'
  ENTITY_S3_URLS_PARENT_KEY = :s3_file_path
  ENTITY_ROW_COUNT_PARENT_KEY = :entity_row_counts

  EXPORT_ENTITIES_AND_QUERY_WITH_PARAM_MAP = {
      account_users: ACCOUNT_USERS_QUERY,
      projects: ACCOUNT_PROJECTS_QUERY,
      project_tasks: TASKS_BY_ACCOUNT_ID_QUERY,
      project_members: MEMBERS_BY_ACCOUNT_ID_QUERY,
      project_task_time_sheets: TIME_SHEETS_BY_ACCOUNT_ID_QUERY,
      project_task_time_watchers: TIME_WATCHERS_BY_ACCOUNT_ID_QUERY,
      project_task_attachments: ATTACHMENTS_BY_ACCOUNT_ID_QUERY,
      project_task_comments: TASK_COMMENTS_BY_ACCOUNT_ID_QUERY,
      task_dependencies: TASK_DEPENDENCIES_QUERY,
      project_ticket_association: PROJECT_TICKET_ASSOCIATION_QUERY,
      project_change_association: PROJECT_CHANGE_ASSOCIATION_QUERY,
      project_asset_association: PROJECT_ASSET_ASSOCIATION_QUERY
  }

  USER_PRIVS_BY_FR_ACCESS_TYPE = {
    view_projects: [:view_projects, :view_manage_project_task_reports],
    work_on_projects: [:view_projects, :view_manage_project_task_reports, :work_on_projects],
    manage_all_projects: [:view_projects, :view_manage_project_task_reports, :work_on_projects, :manage_own_projects],
    manage_own_projects: [:view_projects, :view_manage_project_task_reports, :work_on_projects, :manage_own_projects],
    view_manage_project_task_reports: [:view_projects, :view_manage_project_task_reports]
  }

  ENTITY_TRANSFORMATION_REQUIRED_LIST = [ :project_task_attachments , :projects, :account_users, :project_task_comments, :project_task_time_watchers, :project_tasks, :project_members]

  NEW_GEN_PROJECT_ABILITIES = [:view_projects, :work_on_projects, :view_manage_project_task_reports, :manage_all_projects, :manage_own_projects]

  TASK_STATUS = [
      [ :open, 1 ],
      [ :progress, 2 ],
      [ :completed, 3 ]
  ]
  TASK_STATUS_BY_KEY = Hash[TASK_STATUS.map { |i| [i[1], i[0]] }]

  PROJECT_STATUS_BY_KEY = Hash[ProjectConstants::STATUS.map { |i| [i[2], i[0]] }]
  PROJECT_PRIORITY_BY_KEY = Hash[ProjectConstants::PRIORITY.map { |i| [i[2], i[0]] }]

  SNS_TOPIC = SNS['fr_pm_service_notification_topic']

  AGENTS_ROLE_MAP = {
    view_projects: { name: 'MIG VIEW PROJECTS', description: 'Migration seeded role with view only privliege', privilege_list: USER_PRIVS_BY_FR_ACCESS_TYPE[:view_projects] },
    work_on_projects: { name: 'MIG WORK ON PROJECTS', description: 'Migration seeded role with view and work on projects privlieges', privilege_list: USER_PRIVS_BY_FR_ACCESS_TYPE[:work_on_projects] },
    manage_own_projects: { name: 'MIG MANAGE PROJECTS', description: 'Migration seeded role with view, work and manage own projects privlieges', privilege_list: USER_PRIVS_BY_FR_ACCESS_TYPE[:manage_own_projects] },
    manage_all_projects: { name: 'MIG ADMIN PROJECTS', description: 'Migration seeded role with all project privlieges', privilege_list: USER_PRIVS_BY_FR_ACCESS_TYPE[:manage_all_projects] + [:manage_all_projects] }
  }
end
