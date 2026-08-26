# frozen_string_literal: true

FactoryBot.define do
  factory :bulk_import_job_record do
    association :account
    job_id { SecureRandom.uuid }
    record_index { 0 }
    status { 'processing' }

    trait :success do
      status { 'success' }
      created_entity_id { 123 }
      created_entity_type { 'ticket' }
      error_code { nil }
      error_message { nil }
      error_details { nil }
    end

    trait :failure do
      status { 'failure' }
      created_entity_id { nil }
      created_entity_type { nil }
      error_code { 'VALIDATION_ERROR' }
      error_message { 'Subject is required' }
      error_details { { field: 'subject' } }
    end

    trait :processing do
      status { 'processing' }
      created_entity_id { nil }
      created_entity_type { nil }
      error_code { nil }
      error_message { nil }
      error_details { nil }
    end

    trait :with_note_entity do
      created_entity_type { 'note' }
    end

    trait :with_attachment_entity do
      created_entity_type { 'attachment' }
    end

    trait :with_validation_error do
      status { 'failure' }
      error_code { 'VALIDATION_ERROR' }
      error_message { 'Validation failed' }
      error_details { { fields: %w[subject description] } }
    end

    trait :with_permission_error do
      status { 'failure' }
      error_code { 'PERMISSION_ERROR' }
      error_message { 'Access denied' }
      error_details { { reason: 'insufficient_privileges' } }
    end

    trait :with_not_found_error do
      status { 'failure' }
      error_code { 'NOT_FOUND_ERROR' }
      error_message { 'Resource not found' }
      error_details { { resource_type: 'contact', resource_id: 456 } }
    end

    trait :with_generic_error do
      status { 'failure' }
      error_code { 'GENERIC_ERROR' }
      error_message { 'An unexpected error occurred' }
      error_details { { exception_class: 'StandardError' } }
    end

    factory :bulk_import_job_record_with_job do
      transient do
        job { create(:bulk_import_job) }
      end
      job_id { job.job_id }
      account { job.account }
    end
  end
end
