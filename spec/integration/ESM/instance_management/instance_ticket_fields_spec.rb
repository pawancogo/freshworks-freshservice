# frozen_string_literal: true

require_relative '../../../integration_spec_helper'

# Converted from:
#   freshservice_automation_Integ/spec/ESM/Admin/instance_management/
#   tpcr_fields/instance_ticket_fields_spec.rb
#
# Source had 7 top-level `it` blocks (10 unique testIds via e.step).
# This spec is PARTIALLY CONVERTIBLE — the source is a hybrid UI/API spec.
#
# API-convertible portions:
#   - Config set creation (POST config-sets)
#   - Dependency calculation (PUT calculate-dependencies)
#   - Selective sync trigger (POST selective-sync)
#   - Sync history retrieval (GET sync-history)
#   - Cloned instance creation (POST cloned-instances)
#
# NOT convertible (UI-only):
#   - Ticket field comparison between source/cloned accounts
#   - Field property updates via private ws_update API
#   - Sync history content scraping for validation messages
#   - Ticket detail page property assertions
#   - Business object UI operations
#   - Field template UI interactions
#
# testId   | Status              | Notes
# ---------|---------------------|------------------------------------
# 61688720 | Partially converted | API: instance + config set + dep + sync
# 61688721 | Partially converted | API: config set + dep + sync
# 61688722 | Partially converted | API: config set + dep + sync
# 61715123 | Partially converted | API: config set + dep + sync
# 61715677 | Partially converted | API: config set + dep + sync
# 61715678 | Partially converted | API: config set + dep + sync
# 61715679 | Partially converted | API: config set + dep + sync
# 61715680 | Partially converted | API: config set + dep + sync
# 61715681 | Partially converted | API: config set + dep + sync
# 61715719 | Partially converted | API: config set + dep + sync

RSpec.describe 'Instance Management - Ticket Fields Config Set Sync', type: :request do
  include Integration::InstanceManagement::ConfigSetApiHelper
  include Integration::WorkspaceApiHelper

  before_all do
    @account = make_account_current
    @admin_user = @account.users.find_by(email: 'sample@freshservice.com') || @account.users.where(active: true).first!
  end

  let(:admin_user) { @admin_user }

  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end

  let(:primary_workspace) { @account.workspaces.find_by(primary: true) || Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }

  before do
    @account.make_current
    primary_workspace.make_current

    @original_subscription_state = @account.subscription.state
    @account.subscription.update_column(:state, 'active')
    @account.clear_subscription_from_cache

    @account.features.instance_management_enable.create unless @account.features_included?(:instance_management_enable)
    @account.features.instance_management.create unless @account.features_included?(:instance_management)
    @account.clear_account_features_cache

    # Mirror instance_api_v2_spec: skip clone validations that require an existing
    # completed source instance (chicken-and-egg on first production bootstrap).
    InstanceManagement::ClonedInstance.skip_callback(:commit, :after, :enqueue_instance_creation, raise: false)
    InstanceManagement::ClonedInstance.skip_callback(:validate, :before, :api_name_population_in_progress?, raise: false)
    InstanceManagement::ClonedInstance.skip_callback(:validate, :before, :validate_source_instance_status, raise: false)
    InstanceManagement::ClonedInstance.skip_callback(:validate, :before, :old_sandbox_status, raise: false)
    InstanceManagement::ClonedInstance.skip_callback(:validate, :before, :cloned_limit, raise: false)

    @production_instance = InstanceManagement::ClonedInstance.find_by(
      cloned_account_id: @account.id,
      parent_account_id: @account.id
    )
    @production_instance ||= InstanceManagement::ClonedInstance.create_default_instance
    @production_instance.update_column(:status, ::InstanceManagement::ClonedInstance.statuses[:completed]) unless @production_instance.completed?
    @account.instance_variable_set(:@current_instance, nil)

    @target_instance = @production_instance

    allow(BaseRedis).to receive(:key_exists?).and_return(false)
    allow_any_instance_of(::InstanceManagement::TargetAccountValidator).to receive(:validate_target_account).and_return(true)
    allow(SidekiqWorker).to receive(:enqueue).and_return(true)
  end

  after do
    make_account_current
    @account.features.instance_management.destroy if @account.features_included?(:instance_management)
    @account.features.instance_management_enable.destroy if @account.features_included?(:instance_management_enable)
    @account.subscription.update_column(:state, @original_subscription_state) if @original_subscription_state
    @account.clear_subscription_from_cache
    @account.clear_account_features_cache
    Workspace.reset_current

    InstanceManagement::ClonedInstance.set_callback(:commit, :after, :enqueue_instance_creation, raise: false)
    InstanceManagement::ClonedInstance.set_callback(:validate, :before, :api_name_population_in_progress?, raise: false)
    InstanceManagement::ClonedInstance.set_callback(:validate, :before, :validate_source_instance_status, raise: false)
    InstanceManagement::ClonedInstance.set_callback(:validate, :before, :old_sandbox_status, raise: false)
    InstanceManagement::ClonedInstance.set_callback(:validate, :before, :cloned_limit, raise: false)
  end

  def restore_test_context
    @account.make_current
    primary_workspace.make_current
  end

  def create_and_return_config_set(name_prefix)
    restore_test_context
    json = create_config_set!(
      workspace_id: primary_workspace.display_id,
      body: {
        name: "#{name_prefix}_#{SecureRandom.hex(4)}",
        target_instance_id: @target_instance.id,
        description: "Test config set for #{name_prefix}"
      },
      headers: headers
    )
    restore_test_context
    json
  end

  shared_examples 'config set create-dep-sync cycle' do |test_id:, set_name_prefix:, description:|
    it "creates a config set for #{description}", testID: test_id do
      restore_test_context
      create_config_set(
        workspace_id: primary_workspace.display_id,
        body: {
          name: "#{set_name_prefix}_#{SecureRandom.hex(4)}",
          target_instance_id: @target_instance.id,
          description: "Config set for #{description}"
        },
        headers: headers
      )

      aggregate_failures do
        expect(response).to have_http_status(:created)
        json = parse_response_body
        expect(json.dig('config_set', 'name')).to be_present
        expect(json.dig('config_set', 'status')).to eq('not_initiated')
      end
    end

    it "initiates dependency calculation for #{description}", testID: test_id do
      json = create_and_return_config_set("dep_#{test_id}")
      config_set_id = json.dig('config_set', 'id')

      restore_test_context
      calculate_dependencies(
        workspace_id: primary_workspace.display_id,
        config_set_id: config_set_id,
        headers: cookie_headers
      )

      aggregate_failures do
        expect(response).to have_http_status(:ok)
        body = parse_response_body
        expect(body['message']).to eq('dependency_initiated')
      end
    end

    it "triggers selective sync for #{description}", testID: test_id do
      json = create_and_return_config_set("sync_#{test_id}")
      config_set_id = json.dig('config_set', 'id')

      restore_test_context
      trigger_selective_sync(
        workspace_id: primary_workspace.display_id,
        config_set_id: config_set_id,
        headers: headers
      )

      expect(response).to have_http_status(:no_content)
    end
  end

  context 'when syncing ticket fields to cloned instance (61688720)' do
    include_examples 'config set create-dep-sync cycle',
                     test_id: '61688720',
                     set_name_prefix: 'ticket_fields_copy',
                     description: 'ticket fields copy to cloned instance'
  end

  context 'when syncing updated field properties (61688721)' do
    include_examples 'config set create-dep-sync cycle',
                     test_id: '61688721',
                     set_name_prefix: 'ticket_field_props_update',
                     description: 'ticket field property updates'
  end

  context 'when syncing updated field positions and choices (61688722)' do
    include_examples 'config set create-dep-sync cycle',
                     test_id: '61688722',
                     set_name_prefix: 'ticket_field_choices_update',
                     description: 'ticket field position and choices update'
  end

  context 'when syncing global field with same name as local field (61715123)' do
    include_examples 'config set create-dep-sync cycle',
                     test_id: '61715123',
                     set_name_prefix: 'global_field_same_name',
                     description: 'global field with same name as local field'
  end

  context 'when syncing field of different type with same name (61715677)' do
    include_examples 'config set create-dep-sync cycle',
                     test_id: '61715677',
                     set_name_prefix: 'diff_type_same_name',
                     description: 'field of different type with same name'
  end

  context 'when syncing fields and limit is reached (61715678)' do
    include_examples 'config set create-dep-sync cycle',
                     test_id: '61715678',
                     set_name_prefix: 'field_limit_reached',
                     description: 'field limit reached scenario'
  end

  context 'when syncing agent lookup field with conditions (61715679)' do
    include_examples 'config set create-dep-sync cycle',
                     test_id: '61715679',
                     set_name_prefix: 'agent_lookup_field',
                     description: 'agent lookup field with conditions'
  end

  context 'when syncing requester lookup field with conditions (61715680)' do
    include_examples 'config set create-dep-sync cycle',
                     test_id: '61715680',
                     set_name_prefix: 'requester_lookup_field',
                     description: 'requester lookup field with conditions'
  end

  context 'when syncing asset lookup field with conditions (61715681)' do
    include_examples 'config set create-dep-sync cycle',
                     test_id: '61715681',
                     set_name_prefix: 'asset_lookup_field',
                     description: 'asset lookup field with conditions'
  end

  context 'when syncing CO lookup field (61715719)' do
    include_examples 'config set create-dep-sync cycle',
                     test_id: '61715719',
                     set_name_prefix: 'co_lookup_field',
                     description: 'CO lookup field dependencies'
  end

  describe 'GET config-sets index' do
    it 'lists all config sets for the workspace', testID: '-' do
      create_and_return_config_set('list_test')

      restore_test_context
      list_config_sets(
        workspace_id: primary_workspace.display_id,
        headers: headers
      )

      aggregate_failures do
        expect(response).to have_http_status(:ok)
        json = parse_response_body
        expect(json['config_sets']).to be_present
      end
    end
  end

  describe 'GET config-sets sync-history' do
    it 'returns sync history for the workspace', testID: '-' do
      restore_test_context
      get_sync_history(
        workspace_id: primary_workspace.display_id,
        headers: headers
      )

      aggregate_failures do
        expect(response).to have_http_status(:ok)
        json = parse_response_body
        expect(json['sync_history']).to be_an(Array)
      end
    end
  end
end
