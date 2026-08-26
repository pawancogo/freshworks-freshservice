# frozen_string_literal: true

RSpec::Matchers.define :have_enqueued_sidekiq_job_with_params do |expected_job_class, expected_params|
  match do |actual_jobs|
    actual_jobs.any? do |job|
      job['class'] == expected_job_class && job['args'].include?(expected_params)
    end
  end

  failure_message do
    "Expected to find a Sidekiq job of class '#{expected_job_class}' with params '#{expected_params}' among the enqueued jobs, but it was not found."
  end
end
