# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
RSpec.configure do |config|
  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.shared_context_metadata_behavior = :apply_to_host_groups

  # Include factory helpers
  config.include FactoryBot::Syntax::Methods

  # Use RSpec around hook to properly configure Sidekiq testing mode with block
  # This prevents leaking the setting to other tests
  config.around(:each) do |example|
    if defined?(Sidekiq)
      Sidekiq::Testing.fake! { example.run }
    else
      example.run
    end
  end

  config.before(:each) do
    # Clear sidekiq jobs before each test
    Sidekiq::Worker.clear_all if defined?(Sidekiq)
  end

  # Time helpers for testing time-dependent functionality
  config.include ActiveSupport::Testing::TimeHelpers

  # Custom matchers for bulk import specific testing
  RSpec::Matchers.define :have_bulk_import_error do |expected_code|
    match do |errors|
      errors.any? { |error| error[:code] == expected_code || error['code'] == expected_code }
    end

    failure_message do |errors|
      "expected errors to include error with code '#{expected_code}', but got: #{errors.map { |e| e[:code] || e['code'] }}"
    end
  end

  RSpec::Matchers.define :be_valid_bulk_import_result do
    match do |result|
      result.respond_to?(:success?) &&
      result.respond_to?(:errors) &&
      result.respond_to?(:payload_data) &&
      result.respond_to?(:total_records) &&
      result.respond_to?(:entity_type)
    end

    failure_message do |result|
      "expected result to be a valid BulkImport::ValidationService::Result, but it was #{result.class}"
    end
  end

  # Helper methods for bulk import testing
  config.include Module.new {
    def create_bulk_import_payload(count = 3, attributes = {})
      Array.new(count) do |i|
        {
          subject: "Test Ticket #{i + 1}",
          description: "Test Description #{i + 1}"
        }.merge(attributes)
      end
    end

    def create_large_bulk_import_payload(count = 301)
      create_bulk_import_payload(count)
    end

    def create_invalid_json_payload
      '{"invalid": json}'
    end

    def create_non_array_payload
      { subject: 'Single Ticket' }
    end

    def stub_entity_processor(entity_type = 'ticket', return_value = { id: Faker::Number.number(digits: 3) })
      processor = double('EntityProcessor')
      allow(processor).to receive(:process_entity).and_return(return_value)
      allow(::BulkImport::Processors::EntityProcessorFactory).to receive(:get_processor)
        .with(entity_type).and_return(processor)
      processor
    end

    def mock_sidekiq_worker(worker_class)
      allow(worker_class).to receive(:perform_async)
    end

    def expect_sidekiq_job(worker_class, args = nil)
      if args
        expect(worker_class).to receive(:perform_async).with(args)
      else
        expect(worker_class).to receive(:perform_async)
      end
    end

    def create_job_with_records(job_attributes = {}, success_count = 0, failure_count = 0)
      job_attrs = { account: @account }.merge(job_attributes)
      job = create(:bulk_import_job, job_attrs)

      success_count.times do |i|
        create(:bulk_import_job_record, :success,
               job_id: job.job_id,
               account: @account,
               record_index: i,
               created_entity_id: 100 + i)
      end

      failure_count.times do |i|
        create(:bulk_import_job_record, :failure,
               job_id: job.job_id,
               account: @account,
               record_index: success_count + i)
      end

      job.update!(
        successful_records: success_count,
        failed_records: failure_count,
        processed_records: success_count + failure_count
      )

      job
    end
  }
end
