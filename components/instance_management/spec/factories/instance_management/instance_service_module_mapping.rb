# frozen_string_literal: true
FactoryBot.define do
  factory :instance_service_module_mapping, class: InstanceServiceModuleMapping do
    # Unique module_name so module_config_name (module_name + "Configuration") stays unique and avoids
    # ActiveRecord::RecordNotUnique / Duplicate entry for key 'ismm_idx_module_config_name'
    module_name { |params| params[:module_name] || "#{Faker::Lorem.word}_#{SecureRandom.hex(4)}" }
    instance_service_id { |params| params[:instance_service_id] }
    module_config_name  { |params| params[:module_config_name] || "#{module_name}Configuration" }
    module_config_data { |params| params[:mod_config_data] || { global: true, visible: false } }
    prev_module_config { |params| params[:prev_module_config] || nil }
    prev_ui_module_config { |params| params[:prev_ui_module_config] || nil }
    status { |params| params[:status] || 'active' }
    created_at { Time.zone.now }
    updated_at { Time.zone.now }
  end
end
