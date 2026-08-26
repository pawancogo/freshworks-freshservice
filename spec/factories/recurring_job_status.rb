# frozen_string_literal: true
FactoryBot.define do
  factory :recurring_jobs_status, class: RecurringJobsStatus do
    account_id { Account.current.id }
    workspace_id { Workspace.primary_workspace_display_id }
    job_type { :supervisor }
    status { RecurringJobsStatus.statuses[:enqueued] }
  end
end
