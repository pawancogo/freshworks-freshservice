# frozen_string_literal: true
FactoryBot.define do
  factory :personalised_columns_view, class: Wf::PersonalisedColumnsView do
    filter_type_id { 9 }
    filter_id { Cmdb::AssetAssociationConstants::ASSET_ASSOCIATION_MODULE_TO_FILTER_ID[:ticket] }
    data_set { Faker::Lorem.sentence(word_count: 3) }
  end
end
