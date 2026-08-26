# frozen_string_literal: true

FactoryBot.define do
  factory :admin_data_import, class: 'Admin::DataImport' do
    created_at { Time.zone.now }
    updated_at { Time.zone.now }
  end
end
