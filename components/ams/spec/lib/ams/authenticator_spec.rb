# frozen_string_literal: true

require 'spec_helper'
require Rails.root.to_s.concat('/components/ams/spec/helpers/ams/configs_helper.rb')
require Rails.root.to_s.concat('/spec/api/controllers/channel/iam/shared_examples/required_features.rb')

RSpec.describe Ams::Authenticator do
  include Ams::ConfigsHelper
  include RolesHelper
  include ControllerHelper

  describe '#required_features' do
    include_examples 'required_features', '/api/_/ams/alert_intelligence', %i[alert_management display_alert_intelligence]
    include_examples 'required_features', '/api/_/ams/alert_intelligence/toggle', %i[alert_management display_alert_intelligence]
    include_examples 'required_features', nil, %i[alert_management]
  end

  describe '#build headers' do
    it 'generates jwt for user for account with esm non account context path' do
      @account.features.alert_management.create unless @account.features_included?(:alert_management)
      Config.unscoped_config(:alert_management).delete_all
      Config.clear_cache_for(:alert_management)
      save_alert_config
      @account.reload
      user = add_new_user(@account)
      user.make_current
      headers = described_class.new('/api/_/ams/integrations').build_headers
      expect(headers).to have_key('authorization')
      expect(headers).to have_key('host')
      expect(headers).to have_key('X-ENV-WORKSPACE-ID')
      expect(headers).not_to have_key('X-FS-USER-WORKSPACE-IDS')
      token = headers['authorization'].split[1]
      data, _headers = JWT.decode(token, AuthHelper.get_service_secret('ams'))
      expect(data['user_id']).to be_eql(user.id.to_s)
      expect(data['user_name']).to be_eql(user.name)
    end

    it 'generates jwt for user for account with esm account context path' do
      @account.features.alert_management.create unless @account.features_included?(:alert_management)
      Config.unscoped_config(:alert_management).delete_all
      Config.clear_cache_for(:alert_management)
      save_alert_config
      @account.reload
      user = add_new_user(@account)
      user.make_current
      headers = described_class.new('/api/_/ams/sources').build_headers
      expect(headers).to have_key('authorization')
      expect(headers).to have_key('host')
      expect(headers).not_to have_key('X-ENV-WORKSPACE-ID')
      token = headers['authorization'].split[1]
      data, _headers = JWT.decode(token, AuthHelper.get_service_secret('ams'))
      expect(data['user_id']).to be_eql(user.id.to_s)
      expect(data['user_name']).to be_eql(user.name)
    end
  end

  describe '#public_api?' do
    before do
      @account.features.alert_management.create unless @account.features_included?(:alert_management)
      Config.unscoped_config(:alert_management).delete_all
      Config.clear_cache_for(:alert_management)
      save_alert_config
      @account.reload
      user = add_new_user(@account)
      user.make_current
    end

    it 'returns true for api/v2 namespaced endpoints' do
      obj = described_class.new('/api/v2/ams/alerts')
      expect(obj.public_api?).to be_truthy
    end

    it 'returns false for api/_ namespaced endpoints' do
      obj = described_class.new('/api/_/channel/alerts')
      expect(obj.public_api?).to be_falsey
    end
  end

  describe '#user_privileged_workspace_ids' do
    let(:privileges) { [:view_alerts] }
    let(:authenticator) { described_class.new('/api/_/ams/alerts') }

    it 'calls user_workspace_display_ids_for_privileges with default privilege' do
      @account.features.alert_management.create unless @account.features_included?(:alert_management)
      Config.unscoped_config(:alert_management).delete_all
      Config.clear_cache_for(:alert_management)
      save_alert_config
      @account.reload
      user = add_new_user(@account)
      user.make_current
      allow(authenticator).to receive(:current_user).and_return(user)
      expect(user).to receive(:user_workspace_display_ids_for_privileges).and_return([1, 2])
      expect { authenticator.send(:user_privileged_workspace_ids) }.not_to raise_error
    end
  end
end
