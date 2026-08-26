# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Itam::AuthGateway::Device42Core::JwtHelper do

  let(:issuer) { 'dummy_issuer' }
  let(:secret) { 'dummy_secret' }

  before_all do
    User.first.make_current
  end

  before do
    described_class.instance_variable_set(:@user, nil)
  end

  it 'returns the encoded JWT token when issuer is not given' do
    result = described_class.generate_jwt(secret: secret)
    decoded_values = JWT.decode(result, secret)
    expect(result.split('.').size).to eq(3)
    expect(decoded_values[0]['iss']).to eq(AppConfig['app_name'].downcase)
    expect(decoded_values[0]).to have_key('tz')
    expect(decoded_values[0]).to have_key('locale')
    expect(decoded_values[0]).to have_key('tf')
  end

  it 'returns the encoded JWT token' do
    result = described_class.generate_jwt(issuer: issuer, secret: secret)
    decoded_values = JWT.decode(result, secret)
    expect(result.split('.').size).to eq(3)
    expect(decoded_values[0]['iss']).to eq(issuer)
    expect(decoded_values[0]).to have_key('tz')
    expect(decoded_values[0]).to have_key('locale')
    expect(decoded_values[0]).to have_key('tf')
  end

  it 'should return encoded JWT token with requester level privileges for requester' do
    user = add_new_user(Account.current)
    user.make_current
    result = described_class.generate_jwt(issuer: issuer, secret: secret)
    decoded_values = JWT.decode(result, secret)[0]
    expect(result.split('.').size).to eq(3)
    expect(decoded_values['iss']).to eq(issuer)
    expect(decoded_values['user_id']).to be_eql(user.id.to_s)
    expect(decoded_values['user_name']).to be_eql(user.name)
    expect(decoded_values['account_id']).to be_eql(Account.current.id.to_s)
    expect(decoded_values['user_type']).to be_eql('Requester')
    expect(decoded_values['privileges'].keys).to be_eql(%w(only_assets_assigned_to_them search_and_associate_any_asset))
    expect(decoded_values).to have_key('tz')
    expect(decoded_values).to have_key('locale')
    expect(decoded_values).to have_key('tf')
  end

  it 'JWT token should have department IDs of the requester' do
    user = add_new_user(Account.current)
    user.make_current
    department = Account.current.departments.first
    user.department_users.create(department_id: department.id)
    result = described_class.generate_jwt(issuer: issuer, secret: secret)
    decoded_values = JWT.decode(result, secret)[0]
    expect(decoded_values['user_id']).to be_eql(user.id.to_s)
    expect(decoded_values['user_name']).to be_eql(user.name)
    expect(decoded_values['account_id']).to be_eql(Account.current.id.to_s)
    expect(decoded_values['user_type']).to be_eql('Requester')
    expect(decoded_values['department_ids']).to be_eql([department.id])
  end

  it 'JWT token should have legacy_msp set to true when account has msp_plugin feature' do
    user = add_new_user(Account.current)
    user.make_current
    allow_any_instance_of(Account).to receive(:features_included?).with(:msp_plugin).and_return(true)
    result = described_class.generate_jwt(issuer: issuer, secret: secret)
    decoded_values = JWT.decode(result, secret)[0]
    expect(decoded_values['legacy_msp']).to eq(true)
  end

  it 'JWT token should have legacy_msp set to false when account does not have msp_plugin feature' do
    user = add_new_user(Account.current)
    user.make_current
    allow_any_instance_of(Account).to receive(:features_included?).with(:msp_plugin).and_return(false)
    result = described_class.generate_jwt(issuer: issuer, secret: secret)
    decoded_values = JWT.decode(result, secret)[0]
    expect(decoded_values['legacy_msp']).to eq(false)
  end

  it 'should return encoded JWT token with agent level privileges for agent' do
    user = add_test_agent(Account.current)
    user.make_current
    result = described_class.generate_jwt(issuer: issuer, secret: secret)
    decoded_values = JWT.decode(result, secret)[0]
    expect(result.split('.').size).to eq(3)
    expect(decoded_values['iss']).to eq(issuer)
    expect(decoded_values['user_id']).to be_eql(user.id.to_s)
    expect(decoded_values['user_name']).to be_eql(user.name)
    expect(decoded_values['account_id']).to be_eql(Account.current.id.to_s)
    expect(decoded_values['user_type']).to be_eql('Agent')
    expect(decoded_values['privileges'].transform_keys(&:to_sym).keys).to eq(YAML.load_file(Rails.root.join('components/itam/config/itam_privileges.yml')).values.flatten)
    expect(decoded_values).to have_key('tz')
    expect(decoded_values).to have_key('locale')
    expect(decoded_values).to have_key('tf')
  end

  it 'JWT token should have department_ids empty for agent' do
    user = add_test_agent(Account.current)
    user.make_current
    user.department_users.create(department_id: Account.current.departments.first.id)
    result = described_class.generate_jwt(issuer: issuer, secret: secret)
    decoded_values = JWT.decode(result, secret)[0]
    expect(result.split('.').size).to eq(3)
    expect(decoded_values['iss']).to eq(issuer)
    expect(decoded_values['user_id']).to be_eql(user.id.to_s)
    expect(decoded_values['user_name']).to be_eql(user.name)
    expect(decoded_values['account_id']).to be_eql(Account.current.id.to_s)
    expect(decoded_values['user_type']).to be_eql('Agent')
    expect(decoded_values['department_ids']).to be_eql([])
  end

  it 'should return agent privileges from redis if available in redis' do
    user = add_test_agent(Account.current)
    user.make_current
    redis_key = Redis::RedisKeys.key(:itam_agent_privileges, Account.current.id)
    agent_privileges = {view_ci: {}, manage_ci: {all: {ws: [2]}}}
    BaseRedis.add_to_hash(redis_key, user.id, agent_privileges.to_json)
    result = described_class.generate_jwt(issuer: issuer, secret: secret)
    decoded_values = JWT.decode(result, secret)[0]
    expect(result.split('.').size).to eq(3)
    expect(decoded_values['iss']).to eq(issuer)
    expect(decoded_values['user_id']).to be_eql(user.id.to_s)
    expect(decoded_values['user_name']).to be_eql(user.name)
    expect(decoded_values['account_id']).to be_eql(Account.current.id.to_s)
    expect(decoded_values['user_type']).to be_eql('Agent')
    expect(decoded_values['privileges'].transform_keys(&:to_sym).keys).to eq(agent_privileges.keys)
  end

  it 'should return encoded JWT token with admin privileges' do
    user = add_test_agent(Account.current)
    user.make_current
    admin_privileges = {view_contacts: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID], delete_contact: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID], manage_contacts: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID], manage_configuration_settings: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID], view_department: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID], manage_department: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID], delete_department: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID], manage_credentials: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID], configure_financial_management: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]}
    allow_any_instance_of(User).to receive(:privileged_workspace_from_cache).and_return(admin_privileges)
    result = described_class.generate_jwt(issuer: issuer, secret: secret)
    decoded_values = JWT.decode(result, secret)[0]
    expect(decoded_values['user_type']).to be_eql('Agent')
    expect(decoded_values['privileges'].transform_keys(&:to_sym).keys).to eq(YAML.load_file(Rails.root.join('components/itam/config/itam_privileges.yml')).values.flatten)
    admin_privileges.each do |key, value|
      expect(decoded_values['privileges'][key.to_s]['all']['ws']).to eq(value)
    end
  end

  describe 'payload tz, locale, tf fallback' do
    context 'when user has tz, locale, and tf set' do
      it 'uses user values for tz, locale, and tf' do
        user = add_test_agent(Account.current)
        user.make_current
        allow(user).to receive(:time_zone).and_return('Asia/Kolkata')
        allow(user).to receive(:language).and_return('fr')
        allow(user).to receive(:time_format).and_return('24h')

        result = described_class.generate_jwt(issuer: issuer, secret: secret)
        decoded_values = JWT.decode(result, secret)[0]

        expect(decoded_values['tz']).to eq('Asia/Kolkata')
        expect(decoded_values['locale']).to eq('fr')
        expect(decoded_values['tf']).to eq('24h')
      end
    end

    context 'when user values are blank and account has values' do
      it 'falls back to account values for tz, locale, and tf' do
        user = add_test_agent(Account.current)
        user.make_current
        allow(user).to receive(:time_zone).and_return(nil)
        allow(user).to receive(:language).and_return(nil)
        allow(user).to receive(:time_format).and_return(nil)
        allow(Account.current).to receive(:time_zone).and_return('America/New_York')
        allow(Account.current).to receive(:language).and_return('de')
        allow(Account.current).to receive(:time_format).and_return('24h')

        result = described_class.generate_jwt(issuer: issuer, secret: secret)
        decoded_values = JWT.decode(result, secret)[0]

        expect(decoded_values['tz']).to eq('America/New_York')
        expect(decoded_values['locale']).to eq('de')
        expect(decoded_values['tf']).to eq('24h')
      end
    end

    context 'when both user and account values are blank' do
      it 'falls back to system defaults for tz, locale, and tf' do
        user = add_test_agent(Account.current)
        user.make_current
        allow(user).to receive(:time_zone).and_return(nil)
        allow(user).to receive(:language).and_return(nil)
        allow(user).to receive(:time_format).and_return(nil)
        allow(Account.current).to receive(:time_zone).and_return(nil)
        allow(Account.current).to receive(:language).and_return(nil)
        allow(Account.current).to receive(:time_format).and_return(nil)

        result = described_class.generate_jwt(issuer: issuer, secret: secret)
        decoded_values = JWT.decode(result, secret)[0]

        expect(decoded_values['tz']).to eq(Time.zone&.name)
        expect(decoded_values['locale']).to eq(I18n.default_locale.to_s)
        expect(decoded_values['tf']).to eq(FsTimeFormat::TIME_FORMATS[:default])
      end
    end
  end
end
