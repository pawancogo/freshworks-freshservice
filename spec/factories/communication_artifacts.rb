# frozen_string_literal: true

FactoryBot.define do
  factory :communication_artifacts, class: 'Communication::CommunicationArtifact' do
    communication_id { 1 }
    artifact_type { Communication::CommunicationArtifact.artifact_types[:transcript] }
    account_id { 1 }
    workspace_id { 1 }
    recording_start_time { Faker::Time.backward(days: 10, period: :evening) }
    recording_end_time { Faker::Time.backward(days: 2, period: :evening) }
    artifact_id { 1 }
  end
end
