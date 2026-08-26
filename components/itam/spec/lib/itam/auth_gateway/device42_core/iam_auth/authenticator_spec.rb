# frozen_string_literal: true
require 'spec_helper'
require Rails.root.to_s.concat('/spec/api/controllers/channel/iam/shared_examples/required_features.rb')

RSpec.describe Itam::AuthGateway::Device42Core::IamAuth::Authenticator do
  include RolesHelper
  include ControllerHelper

  describe '#required_features' do
    include_examples 'required_features', nil, %i[]
  end

  describe '#build headers' do
    it 'generates jwt for curent requestor for the given context path' do
      @account = Account.current
      @account.reload
      user = add_new_user(@account)
      user.make_current
      headers = described_class.new(Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]).build_headers
      expect(headers).to have_key('authorization')
      token = headers['authorization'].split[1]
      data, _headers = JWT.decode(token, AuthHelper.get_iam_service_secret('itam_service'))
      expect(data['user_id']).to be_eql(user.id.to_s)
      expect(data['user_name']).to be_eql(user.name)
      expect(data['iss']).to be_eql('fs-iam-service')
      expect(data['account_id']).to be_eql(@account.id.to_s)
      expect(data['user_type']).to be_eql('Requester')
      expect(data['privileges'].keys).to be_eql(%w(only_assets_assigned_to_them search_and_associate_any_asset))
    end

    it 'JWT token should have department IDs of the requester' do
      @account = Account.current
      @account.reload
      user = add_new_user(@account)
      user.make_current
      department = Account.current.departments.first
      user.department_users.create(department_id: department.id)
      headers = described_class.new(Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]).build_headers
      expect(headers).to have_key('authorization')
      token = headers['authorization'].split[1]
      data, _headers = JWT.decode(token, AuthHelper.get_iam_service_secret('itam_service'))
      expect(data['user_id']).to be_eql(user.id.to_s)
      expect(data['user_name']).to be_eql(user.name)
      expect(data['department_ids']).to be_eql([department.id])
    end

    it 'generates jwt for curent agent for the given context path' do
      @account = Account.current
      @account.reload
      user = add_test_agent(@account)
      user.make_current
      headers = described_class.new(Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]).build_headers
      expect(headers).to have_key('authorization')
      token = headers['authorization'].split[1]
      data, _headers = JWT.decode(token, AuthHelper.get_iam_service_secret('itam_service'))
      expect(data['user_id']).to be_eql(user.id.to_s)
      expect(data['user_name']).to be_eql(user.name)
      expect(data['iss']).to be_eql('fs-iam-service')
      expect(data['account_id']).to be_eql(@account.id.to_s)
      expect(data['user_type']).to be_eql('Agent')
      expect(data['privileges'].transform_keys(&:to_sym).keys).to eq(YAML.load_file(Rails.root.join('components/itam/config/itam_privileges.yml')).values.flatten)

    end
  end

  describe 'payload tz, locale, tf fallback' do
    let(:endpoint) { Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items] }
    let(:secret) { AuthHelper.get_iam_service_secret('itam_service') }

    def decoded_payload(headers)
      token = headers['authorization'].split[1]
      JWT.decode(token, secret)[0]
    end

    context 'when user has tz, locale, and tf set' do
      it 'uses user values for tz, locale, and tf' do
        @account = Account.current
        @account.reload
        user = add_test_agent(@account)
        user.make_current
        allow(user).to receive(:time_zone).and_return('Asia/Kolkata')
        allow(user).to receive(:language).and_return('fr')
        allow(user).to receive(:time_format).and_return('24h')

        data = decoded_payload(described_class.new(endpoint).build_headers)

        expect(data['tz']).to eq('Asia/Kolkata')
        expect(data['locale']).to eq('fr')
        expect(data['tf']).to eq('24h')
      end
    end

    context 'when user values are blank and account has values' do
      it 'falls back to account values for tz, locale, and tf' do
        @account = Account.current
        @account.reload
        user = add_test_agent(@account)
        user.make_current
        allow(user).to receive(:time_zone).and_return(nil)
        allow(user).to receive(:language).and_return(nil)
        allow(user).to receive(:time_format).and_return(nil)
        allow(@account).to receive(:time_zone).and_return('America/New_York')
        allow(@account).to receive(:language).and_return('de')
        allow(@account).to receive(:time_format).and_return('24h')

        data = decoded_payload(described_class.new(endpoint).build_headers)

        expect(data['tz']).to eq('America/New_York')
        expect(data['locale']).to eq('de')
        expect(data['tf']).to eq('24h')
      end
    end

    context 'when both user and account values are blank' do
      it 'falls back to system defaults for tz, locale, and tf' do
        @account = Account.current
        @account.reload
        user = add_test_agent(@account)
        user.make_current
        allow(user).to receive(:time_zone).and_return(nil)
        allow(user).to receive(:language).and_return(nil)
        allow(user).to receive(:time_format).and_return(nil)
        allow(@account).to receive(:time_zone).and_return(nil)
        allow(@account).to receive(:language).and_return(nil)
        allow(@account).to receive(:time_format).and_return(nil)

        data = decoded_payload(described_class.new(endpoint).build_headers)

        expect(data['tz']).to eq(Time.zone.name)
        expect(data['locale']).to eq(I18n.default_locale.to_s)
        expect(data['tf']).to eq(FsTimeFormat::TIME_FORMATS[:default])
      end
    end

    it 'JWT token should have department_ids empty for agent' do
      @account = Account.current
      @account.reload
      user = add_test_agent(@account)
      user.department_users.create(department_id: Account.current.departments.first.id)
      user.make_current
      headers = described_class.new(Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]).build_headers
      expect(headers).to have_key('authorization')
      token = headers['authorization'].split[1]
      data, _headers = JWT.decode(token, AuthHelper.get_iam_service_secret('itam_service'))
      expect(data['user_id']).to be_eql(user.id.to_s)
      expect(data['user_name']).to be_eql(user.name)
      expect(data['department_ids']).to be_eql([])
    end

    it 'JWT token should have legacy_msp set to true when account has msp_plugin feature' do
      @account = Account.current
      @account.reload
      user = add_new_user(@account)
      user.make_current
      allow_any_instance_of(Account).to receive(:features_included?).with(:msp_plugin).and_return(true)
      headers = described_class.new(Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]).build_headers
      expect(headers).to have_key('authorization')
      token = headers['authorization'].split[1]
      data, _headers = JWT.decode(token, AuthHelper.get_iam_service_secret('itam_service'))
      expect(data['user_id']).to be_eql(user.id.to_s)
      expect(data['user_name']).to be_eql(user.name)
      expect(data['legacy_msp']).to eq(true)
    end

    it 'JWT token should have legacy_msp set to false when account does not have msp_plugin feature' do
      @account = Account.current
      @account.reload
      user = add_new_user(@account)
      user.make_current
      allow_any_instance_of(Account).to receive(:features_included?).with(:msp_plugin).and_return(false)
      headers = described_class.new(Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]).build_headers
      expect(headers).to have_key('authorization')
      token = headers['authorization'].split[1]
      data, _headers = JWT.decode(token, AuthHelper.get_iam_service_secret('itam_service'))
      expect(data['user_id']).to be_eql(user.id.to_s)
      expect(data['user_name']).to be_eql(user.name)
      expect(data['legacy_msp']).to eq(false)
    end
  end
end
