# frozen_string_literal: true
FactoryBot.define do
  factory :asset_candidates, class: Cmdb::AssetCandidate do
    source_id { Faker::Number.number(digits: 8).to_i }
    source_type { Cmdb::AssetCandidate.source_types[:alert_integrations] }
    # Unique per (account_id, source_id) — index index_asset_candidate_on_account_id_source_id_asset_name
    sequence(:discovered_asset_name) { |n| "asset_candidate_discovered_#{n}" }
    meta do  {
      asset_mapping_id:  Faker::Number.number(digits: 8).to_i
    }
    end
  end

  factory :dismissed_asset_candidates, parent: :asset_candidates do
    deleted { true }
  end
end
