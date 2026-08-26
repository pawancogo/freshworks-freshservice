# frozen_string_literal: true

FactoryBot.define do
  factory :sandbox_job do
    sandbox_account_id { 1 }
    status { SandboxJob::STATUSES[:in_progress] }
    job_type { SandboxJob::JOB_TYPES[:account_creation] }
  end
end
