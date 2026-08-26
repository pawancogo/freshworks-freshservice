# frozen_string_literal: true

FactoryBot.define do
  factory :bulk_import_job do
    association :account
    entity_type { 'ticket' }
    total_records { 10 }
    status { 'queued' }
    processed_records { 0 }
    successful_records { 0 }
    failed_records { 0 }

    trait :processing do
      status { 'processing' }
    end

    trait :success do
      status { 'success' }
      processed_records { total_records }
      successful_records { total_records }
      failed_records { 0 }
      completed_at { Time.current }
    end

    trait :failure do
      status { 'failure' }
      processed_records { total_records }
      successful_records { 0 }
      failed_records { total_records }
      completed_at { Time.current }
    end

    trait :success_with_failure do
      status { 'success_with_failure' }
      processed_records { total_records }
      successful_records { 5 }
      failed_records { 5 }
      completed_at { Time.current }
    end

    trait :partially_processed do
      processed_records { 5 }
      successful_records { 3 }
      failed_records { 2 }
    end

    trait :note_entity do
      entity_type { 'note' }
    end

    trait :attachment_entity do
      entity_type { 'attachment' }
    end

    trait :with_large_count do
      total_records { 1000 }
    end
  end
end
