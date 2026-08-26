# frozen_string_literal: true

require 'spec_helper'
require Rails.root.to_s.concat('/spec/api/controllers/channel/iam/shared_examples/required_features.rb')

RSpec.describe WorkflowService::Authenticator, type: :unit do
  include RolesHelper

  describe '.path_feature_mapping' do
    it 'returns a frozen hash with alert_management as the default feature' do
      expect(described_class.path_feature_mapping).to eq('default' => %i[alert_management])
      expect(described_class.path_feature_mapping).to be_frozen
    end

    it 'memoizes the mapping' do
      expect(described_class.path_feature_mapping).to be(described_class.path_feature_mapping)
    end
  end

  describe '#required_features' do
    context 'when path includes module/5 (asset module)' do
      include_examples 'required_features', '/api/_/workflow_service/module/5/automations', %i[hardware_asset_management]
      include_examples 'required_features', '/api/_/workflow_service/module/5', %i[hardware_asset_management]
    end

    context 'when path does not include module/5 (default)' do
      include_examples 'required_features', nil, %i[alert_management]
      include_examples 'required_features', '/api/_/workflow_service/automations', %i[alert_management]
    end
  end

  describe '#admin_module?' do
    it 'always returns true' do
      expect(described_class.new(nil).admin_module?).to be true
    end

    it 'returns true regardless of path' do
      expect(described_class.new('/api/_/workflow_service/module/5/automations').admin_module?).to be true
    end
  end

  describe '#build_headers' do
    it 'generates a JWT with an authorization header for the current user' do
      user = add_new_user(@account)
      user.make_current
      headers = described_class.new(nil).build_headers
      expect(headers).to have_key('authorization')
      expect(headers['authorization']).to start_with('Bearer ')
    end
  end

  describe '#construct_privileges' do
    it 'delegates privilege construction to WorkflowService::Privileges.for' do
      user = add_new_user(@account)
      user.make_current
      expected_privileges = [{ workspace_id: 1, privileges: '1' }]
      allow(WorkflowService::Privileges).to receive(:for).with(user).and_return(expected_privileges)
      authenticator = described_class.new(nil)
      result = authenticator.send(:construct_privileges, user)
      expect(result).to eq(expected_privileges)
    end
  end
end
