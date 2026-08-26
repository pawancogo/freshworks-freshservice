# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::CreateWorkspaceService do
  context '#perform' do
    before do
      @account.make_current
      Config.destroy_alert_management!
    end

    it 'should create ams account and workspace without flags' do
      allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(workspace_data(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
      allow_any_instance_of(described_class).to receive(:ams_temp_flags).and_return(nil)
      described_class.new.perform
      expect(Config.alert_management(Workspace.current)).not_to be_nil
    end

    it 'should create ams account and workspace with flags' do
      Account.current.enable_alert_automator!
      allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(workspace_data(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
      allow_any_instance_of(described_class).to receive(:ams_temp_flags).and_return({ alert_automator: true })
      described_class.new.perform
      expect(Config.alert_management(Workspace.current)).not_to be_nil
    end

    it 'should create ams account and workspace with sandbox flag' do
      Account.current.enable_itom_alert_custom_fields!
      service_obj = described_class.new
      cloned_instance = FactoryBot.create(:cloned_instance)
      allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(workspace_data(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
      allow(@account).to receive(:current_instance).and_return(cloned_instance)
      allow(cloned_instance).to receive(:cloned?).and_return(true)
      service_obj.perform
      expect(Config.alert_management(Workspace.current)).not_to be_nil
    end

    it 'should create ams account and workspace with alert_automator' do
      Account.first.make_current
      Config.destroy_alert_management!
      Account.current.enable_alert_automator!
      allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(workspace_data(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
      described_class.new.perform
      # Expectation to verify if Account.current.alert_automator? flag returns true
      expect(Account.current.alert_automator?).to eq(true)
      expect(Config.alert_management(Workspace.current)).not_to be_nil
    end

    it 'should have account freshid_orguid in payload' do
      expect(described_class.new.send(:account_payload)).to include(:freshid_org_uid)
    end
  end

  describe '#alert_field_in_source?' do
    let(:service) { described_class.new }
    let(:sandbox_account) { double('Account', id: 123) }
    let(:redis_key) { "IM_CROSS_POD_EXTRA_META:123" }

    before do
      allow(Rails.logger).to receive(:info)
    end

    context 'when cross_pod_meta is blank' do
      it 'returns nil when Redis returns nil' do
        allow($redis_others).to receive(:get).with(redis_key).and_return(nil)
        result = service.send(:alert_field_in_source?, sandbox_account)
        expect(result).to be_nil
        expect(Rails.logger).to have_received(:info).with("Cross pod meta for account_id: 123, meta: ")
      end

      it 'returns nil when Redis returns empty string' do
        allow($redis_others).to receive(:get).with(redis_key).and_return('')
        result = service.send(:alert_field_in_source?, sandbox_account)
        expect(result).to be_nil
        expect(Rails.logger).to have_received(:info).with("Cross pod meta for account_id: 123, meta: ")
      end
    end

    context 'when cross_pod_meta contains valid JSON' do
      it 'returns true when alert_custom_field is "true"' do
        json_data = { alert_custom_field: 'true', other_field: 'value' }.to_json
        allow($redis_others).to receive(:get).with(redis_key).and_return(json_data)
        result = service.send(:alert_field_in_source?, sandbox_account)
        expect(result).to be true
        expect(Rails.logger).to have_received(:info).with("Cross pod meta for account_id: 123, meta: #{json_data}")
      end

      it 'returns false when alert_custom_field is "false"' do
        json_data = { alert_custom_field: 'false', other_field: 'value' }.to_json
        allow($redis_others).to receive(:get).with(redis_key).and_return(json_data)
        result = service.send(:alert_field_in_source?, sandbox_account)
        expect(result).to be false
        expect(Rails.logger).to have_received(:info).with("Cross pod meta for account_id: 123, meta: #{json_data}")
      end

      it 'returns false when alert_custom_field has other string values' do
        json_data = { alert_custom_field: 'yes', other_field: 'value' }.to_json
        allow($redis_others).to receive(:get).with(redis_key).and_return(json_data)
        result = service.send(:alert_field_in_source?, sandbox_account)
        expect(result).to be false
        expect(Rails.logger).to have_received(:info).with("Cross pod meta for account_id: 123, meta: #{json_data}")
      end

      it 'returns false when alert_custom_field is missing' do
        json_data = { other_field: 'value', another_field: 'data' }.to_json
        allow($redis_others).to receive(:get).with(redis_key).and_return(json_data)
        result = service.send(:alert_field_in_source?, sandbox_account)
        expect(result).to be false
        expect(Rails.logger).to have_received(:info).with("Cross pod meta for account_id: 123, meta: #{json_data}")
      end

      it 'returns false when alert_custom_field is nil' do
        json_data = { alert_custom_field: nil, other_field: 'value' }.to_json
        allow($redis_others).to receive(:get).with(redis_key).and_return(json_data)
        result = service.send(:alert_field_in_source?, sandbox_account)
        expect(result).to be false
        expect(Rails.logger).to have_received(:info).with("Cross pod meta for account_id: 123, meta: #{json_data}")
      end
    end

    context 'when cross_pod_meta contains invalid JSON' do
      it 'returns false and logs error when JSON parsing fails' do
        invalid_json = '{ invalid json structure'
        allow($redis_others).to receive(:get).with(redis_key).and_return(invalid_json)
        result = service.send(:alert_field_in_source?, sandbox_account)
        expect(result).to be false
        expect(Rails.logger).to have_received(:info).with("Cross pod meta for account_id: 123, meta: #{invalid_json}")
        expect(Rails.logger).to have_received(:info).with(/Error while parsing JSON/)
      end

      it 'handles JSON::ParserError gracefully' do
        invalid_json = 'not json at all'
        allow($redis_others).to receive(:get).with(redis_key).and_return(invalid_json)
        allow(JSON).to receive(:parse).with(invalid_json).and_raise(JSON::ParserError.new('test error'))
        result = service.send(:alert_field_in_source?, sandbox_account)
        expect(result).to be false
        expect(Rails.logger).to have_received(:info).with("Cross pod meta for account_id: 123, meta: #{invalid_json}")
        expect(Rails.logger).to have_received(:info).with(/Error while parsing JSON.*test error/)
      end
    end

    context 'edge cases' do
      it 'handles boolean true value for alert_custom_field' do
        json_data = { alert_custom_field: true }.to_json
        allow($redis_others).to receive(:get).with(redis_key).and_return(json_data)
        result = service.send(:alert_field_in_source?, sandbox_account)
        expect(result).to be false # Only string 'true' should return true
      end

      it 'handles integer values for alert_custom_field' do
        json_data = { alert_custom_field: 1 }.to_json
        allow($redis_others).to receive(:get).with(redis_key).and_return(json_data)
        result = service.send(:alert_field_in_source?, sandbox_account)
        expect(result).to be false
      end

      it 'handles empty JSON object' do
        json_data = {}.to_json
        allow($redis_others).to receive(:get).with(redis_key).and_return(json_data)

        result = service.send(:alert_field_in_source?, sandbox_account)

        expect(result).to be false
      end

      it 'handles nested JSON structure' do
        json_data = {
          alert_custom_field: 'true',
          nested: {
            deep: {
              value: 'test'
            }
          }
        }.to_json
        allow($redis_others).to receive(:get).with(redis_key).and_return(json_data)

        result = service.send(:alert_field_in_source?, sandbox_account)

        expect(result).to be true
      end
    end

    context 'Redis key formatting' do
      it 'uses correct Redis key format with account ID' do
        expect($redis_others).to receive(:get).with("IM_CROSS_POD_EXTRA_META:123").and_return(nil)

        service.send(:alert_field_in_source?, sandbox_account)
      end

      it 'works with different account IDs' do
        different_account = double('Account', id: 456)
        different_redis_key = "IM_CROSS_POD_EXTRA_META:456"

        expect($redis_others).to receive(:get).with(different_redis_key).and_return(nil)

        service.send(:alert_field_in_source?, different_account)
      end
    end
  end

  describe '#itom_alert_custom_fields?' do
    let(:service) { described_class.new }
    let(:sandbox_account) { double('Account', id: 123) }

    before do
      allow(Account).to receive(:current).and_return(sandbox_account)
      allow(sandbox_account).to receive(:make_current).and_return(sandbox_account)
      allow(Rails.logger).to receive(:info)
    end

    context 'when sandbox_account.detached_clone_account? returns true' do
      before do
        allow(sandbox_account).to receive(:detached_clone_account?).and_return(true)
      end

      it 'should call alert_field_in_source? and return true when Redis has alert_custom_field: "true"' do
        json_data = { alert_custom_field: 'true' }.to_json
        redis_key = "IM_CROSS_POD_EXTRA_META:123"
        allow($redis_others).to receive(:get).with(redis_key).and_return(json_data)

        result = service.send(:itom_alert_custom_fields?)

        expect(result).to be true
        expect(Rails.logger).to have_received(:info).with("Cross pod meta for account_id: 123, meta: #{json_data}")
      end

      it 'should call alert_field_in_source? and return false when Redis has alert_custom_field: "false"' do
        json_data = { alert_custom_field: 'false' }.to_json
        redis_key = "IM_CROSS_POD_EXTRA_META:123"
        allow($redis_others).to receive(:get).with(redis_key).and_return(json_data)

        result = service.send(:itom_alert_custom_fields?)

        expect(result).to be false
        expect(Rails.logger).to have_received(:info).with("Cross pod meta for account_id: 123, meta: #{json_data}")
      end

      it 'should call alert_field_in_source? and return nil when Redis data is blank' do
        redis_key = "IM_CROSS_POD_EXTRA_META:123"
        allow($redis_others).to receive(:get).with(redis_key).and_return(nil)

        result = service.send(:itom_alert_custom_fields?)

        expect(result).to be_nil
        expect(Rails.logger).to have_received(:info).with("Cross pod meta for account_id: 123, meta: ")
      end

      it 'should handle JSON parsing errors gracefully' do
        invalid_json = '{ invalid json'
        redis_key = "IM_CROSS_POD_EXTRA_META:123"
        allow($redis_others).to receive(:get).with(redis_key).and_return(invalid_json)

        result = service.send(:itom_alert_custom_fields?)

        expect(result).to be false
        expect(Rails.logger).to have_received(:info).with("Cross pod meta for account_id: 123, meta: #{invalid_json}")
        expect(Rails.logger).to have_received(:info).with(/Error while parsing JSON/)
      end

      it 'should not call Sharding.select_shard_of when detached_clone_account? is true' do
        json_data = { alert_custom_field: 'true' }.to_json
        redis_key = "IM_CROSS_POD_EXTRA_META:123"
        allow($redis_others).to receive(:get).with(redis_key).and_return(json_data)

        expect(Sharding).not_to receive(:select_shard_of)

        service.send(:itom_alert_custom_fields?)
      end
    end

    context 'when sandbox_account.detached_clone_account? returns false' do
      let(:current_instance) { double('Instance', source_account_id: 456) }
      let(:source_account) { double('Account', itom_alert_custom_fields?: true) }

      before do
        allow(sandbox_account).to receive(:detached_clone_account?).and_return(false)
        allow(sandbox_account).to receive(:current_instance).and_return(current_instance)
        allow(sandbox_account).to receive(:make_current).and_return(sandbox_account)
      end

      it 'should use Sharding.select_shard_of and return source account itom_alert_custom_fields? value' do
        expect(Sharding).to receive(:select_shard_of).with(456).and_yield
        expect(Account).to receive(:fetch_by_id).with(456).and_return(source_account)
        expect(source_account).to receive(:make_current).and_return(source_account)
        expect(ActsAsTenant).to receive(:current_tenant=).with(source_account)
        expect(ActsAsTenant).to receive(:current_tenant=).with(sandbox_account)

        result = service.send(:itom_alert_custom_fields?)

        expect(result).to be true
      end

      it 'should ensure ActsAsTenant.current_tenant is reset to sandbox_account even if exception occurs' do
        expect(Sharding).to receive(:select_shard_of).with(456).and_yield
        expect(Account).to receive(:fetch_by_id).with(456).and_raise(StandardError.new('Test error'))
        expect(ActsAsTenant).to receive(:current_tenant=).with(sandbox_account)

        expect { service.send(:itom_alert_custom_fields?) }.to raise_error(StandardError, 'Test error')
      end
    end
  end
end
