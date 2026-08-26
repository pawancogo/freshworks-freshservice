# frozen_string_literal: true

require_relative '../../integration_spec_helper'
require 'sidekiq/testing'

RSpec.describe 'Instance Management API V2', type: :request do
  include Integration::Admin::ClonedInstanceApiHelper

  before_all do
    @account = make_account_current
  end

  let_it_be(:admin_user) { @account.account_managers.first }

  let(:headers) do
    {
      'Accept' => 'application/json',
      'Content-Type' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  let(:read_headers) do
    headers.except('Content-Type')
  end

  before do
    @account.make_current
    Workspace.primary_workspace&.make_current
    admin_user.make_current
    enable_feature(:instance_management) unless @account.features_included?(:instance_management)
    # Trial accounts fail InstanceManagementEnableFeature validation;
    # insert directly to mirror what after_create_commit does on active subscriptions.
    unless Account.current.features_included?(:instance_management_enable)
      InstanceManagementEnableFeature.new(account_id: @account.id).save!(validate: false)
      Account.current.features.reload
      Account.current.reset_feature_from_cache_variable
    end
    allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)

    InstanceManagement::ClonedInstance.skip_callback(:commit, :after, :enqueue_instance_creation, raise: false)
    InstanceManagement::ClonedInstance.skip_callback(:validate, :before, :api_name_population_in_progress?, raise: false)
    InstanceManagement::ClonedInstance.skip_callback(:validate, :before, :validate_source_instance_status, raise: false)
    InstanceManagement::ClonedInstance.skip_callback(:validate, :before, :old_sandbox_status, raise: false)
    InstanceManagement::ClonedInstance.skip_callback(:validate, :before, :cloned_limit, raise: false)

    InstanceManagement::ClonedInstance.create_default_instance if @account.current_instance.blank?
    @account.instance_variable_set(:@current_instance, nil)
  end

  after do
    make_account_current
    disable_feature(:instance_management_enable) if @account.features_included?(:instance_management_enable)
    disable_feature(:instance_management) if @account.features_included?(:instance_management)

    InstanceManagement::ClonedInstance.set_callback(:commit, :after, :enqueue_instance_creation, raise: false)
    InstanceManagement::ClonedInstance.set_callback(:validate, :before, :api_name_population_in_progress?, raise: false)
    InstanceManagement::ClonedInstance.set_callback(:validate, :before, :validate_source_instance_status, raise: false)
    InstanceManagement::ClonedInstance.set_callback(:validate, :before, :old_sandbox_status, raise: false)
    InstanceManagement::ClonedInstance.set_callback(:validate, :before, :cloned_limit, raise: false)
  end

  def restore_test_context
    @account.make_current
    Workspace.primary_workspace&.make_current
  end

  def create_sandbox_instance(name:, description:, headers:)
    restore_test_context
    json = create_cloned_instance({ name: name, description: description }, headers: headers)
    expect(response).to have_http_status(:created)
    json
  end

  describe 'cloned instances CRUD' do
    it 'creates a sandbox and returns created status', testID: '61665017' do
      time_part = Time.zone.now.strftime('%y%m%d%H%M%S')
      name = "Instance1#{time_part}"
      description = SecureRandom.hex(3)

      json = create_sandbox_instance(name: name, description: description, headers: headers)

      aggregate_failures do
        expect(json.dig('cloned_instance', 'name')).to eq(name)
        restore_test_context
        body = show_cloned_instance(json.dig('cloned_instance', 'id'), headers: read_headers)
        expect(response).to have_http_status(:ok)
        expect(body.dig('cloned_instance', 'name')).to eq(name)
      end
    end

    it 'updates a sandbox instance', testID: '61665018' do
      time_part = Time.zone.now.strftime('%y%m%d%H%M%S')
      create_json = create_sandbox_instance(
        name: "Instance1#{time_part}",
        description: SecureRandom.hex(3),
        headers: headers
      )
      instance_id = create_json.dig('cloned_instance', 'id')

      update_name = "Update#{time_part}"
      restore_test_context
      update_attrs = { name: update_name, description: SecureRandom.hex(3) }
      json = update_cloned_instance(instance_id, update_attrs, headers: headers)
      expect(response).to have_http_status(:ok)
      expect(json.dig('cloned_instance', 'name')).to include(update_name)
    end

    it 'returns sandbox details on show', testID: '61665019' do
      time_part = Time.zone.now.strftime('%y%m%d%H%M%S')
      update_name = "Update#{time_part}"
      create_json = create_sandbox_instance(
        name: "Instance1#{time_part}",
        description: SecureRandom.hex(3),
        headers: headers
      )
      instance_id = create_json.dig('cloned_instance', 'id')
      restore_test_context
      update_attrs = { name: update_name, description: SecureRandom.hex(3) }
      update_cloned_instance(instance_id, update_attrs, headers: headers)
      expect(response).to have_http_status(:ok)

      restore_test_context
      body = show_cloned_instance(instance_id, headers: read_headers)
      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(body.dig('cloned_instance', 'id')).to eq(instance_id)
        expect(body.dig('cloned_instance', 'name')).to eq(update_name)
      end
    end

    it 'deletes a sandbox and omits it from the index', testID: '61665020' do
      time_part = Time.zone.now.strftime('%y%m%d%H%M%S')
      create_json = create_sandbox_instance(
        name: "Instance1#{time_part}",
        description: SecureRandom.hex(3),
        headers: headers
      )
      instance_id = create_json.dig('cloned_instance', 'id')

      restore_test_context
      delete_cloned_instance(instance_id, headers: headers)
      expect(response).to have_http_status(:no_content)

      restore_test_context
      list_json = list_cloned_instances(headers: read_headers)
      expect(response).to have_http_status(:ok)
      ids = Array(list_json['cloned_instances']).map { |x| x['id'] }
      expect(ids).not_to include(instance_id)
    end

    it 'allows creating a sandbox with the same name after deletion', testID: '61665021' do
      time_part = Time.zone.now.strftime('%y%m%d%H%M%S')
      name = "Instance1#{time_part}"
      description = SecureRandom.hex(3)

      first = create_sandbox_instance(name: name, description: description, headers: headers)
      instance_id = first.dig('cloned_instance', 'id')

      restore_test_context
      delete_cloned_instance(instance_id, headers: headers)
      expect(response).to have_http_status(:no_content)

      second = create_sandbox_instance(name: name, description: description, headers: headers)
      expect(second.dig('cloned_instance', 'name')).to eq(name)
    end
  end

  describe 'cloned instances errors' do
    it 'returns invalid_source_account when source_account_id does not exist', testID: '61665024' do
      time_part = Time.zone.now.strftime('%y%m%d%H%M%S')
      InstanceManagement::ClonedInstance.set_callback(:validate, :before, :validate_source_instance_status, raise: false)
      begin
        restore_test_context
        json = create_cloned_instance(
          {
            name: "ism#{time_part}",
            description: SecureRandom.hex(3),
            source_account_id: 9_999_999_999
          },
          headers: headers
        )
        expect(response).to have_http_status(:bad_request)
        error = Array(json['errors']).find { |e| e['field'].to_s == 'source_account_id' }
        expect(error).to be_present
        combined = [error['code'], error['message']].compact.join(' ')
        expect(combined).to match(/invalid_source_account|Invalid source account/i)
      ensure
        InstanceManagement::ClonedInstance.skip_callback(:validate, :before, :validate_source_instance_status, raise: false)
      end
    end
  end
end
