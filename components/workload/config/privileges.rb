# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  manage_tickets do
    resource :'workload/workload', only: [:tickets, :tasks, :entity_metrics], visible_to: [:business_agent]
    resource :'workload/setting', only: [:show], visible_to: [:business_agent]
  end

  view_releases do
    resource :'workload/workload', only: [:releases, :tasks, :entity_metrics]
    resource :'workload/setting', only: [:show]
  end

  view_changes do
    resource :'workload/workload', only: [:changes, :tasks, :entity_metrics]
    resource :'workload/setting', only: [:show]
  end

  view_problems do
    resource :'workload/workload', only: [:problems, :tasks, :entity_metrics]
    resource :'workload/setting', only: [:show]
  end

  view_projects do
    resource :'workload/workload', only: [:project_tasks, :entity_metrics]
    resource :'workload/setting', only: [:show]
  end

  manage_agent_workschedule do
    resource :'workload/work_schedule', only: [:index]
  end

  admin_tasks do
    resource :'workload/work_schedule'
  end
end
