# frozen_string_literal: true
# rubocop:disable Cop/CopDisableFinder, Rails/HttpPositionalArguments
require 'spec_helper'
RSpec.describe ApiProjectsController, type: :controller, v2_controller: true do
  include AccountHelper
  include Export::Project::Constants
  before { setup }

  it 'initiate success with project export Project feature enabled' do
    enable_feature(:project) do
      migration_flag_disabled_private_api { put(:export, params: controller_params, format: :json) }
      assert_response(202)
    end
  end

  it 'initiates post migration with disabled migration flag' do
    migration_flag_disabled_private_api do
      put(:update_migration_data, construct_params({ 'project_keys' => { 0 => 'NSRP' } }))
    end

    assert_response(404)
  end

  it 'initiate post migration with enabled migration flag and invalid params' do
    migration_flag_enabled_private_api do
      put(:update_migration_data, controller_params({ @controller.class.controller_name.singularize => ({ 'project_keys' => ({}) }) }, false))
    end
    assert_response(422)
  end

  it 'initiate post migration with enabled migration flag and valid params' do
    migration_flag_enabled_private_api do
      put(:update_migration_data, controller_params({ @controller.class.controller_name.singularize => ({ 'project_keys' => ({ 0 => 'NSRP' }) }) }, false))
    end
    assert_response(202)
  end
  def migration_flag_disabled_private_api
    stub_private_api
    enable_feature(:fr_project) { yield }
  ensure
    extend(DropFeatureDataMethods).safe_send(:drop_fr_project_data, @account)
  end
  def migration_flag_enabled_private_api
    stub_private_api
    migration_flag = (::Export::Project::Constants::MIGRATION_FLAG % { account_id: @account.id })
    BaseRedis.set_key(migration_flag, true)
    enable_feature(:fr_project) { yield }
    BaseRedis.remove_key(migration_flag)
  ensure
    extend(DropFeatureDataMethods).safe_send(:drop_fr_project_data, @account)
  end
end
# rubocop:enable Cop/CopDisableFinder, Rails/HttpPositionalArguments
