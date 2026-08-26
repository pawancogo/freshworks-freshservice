# frozen_string_literal: true

require 'spec_helper'
require Rails.root.to_s.concat('/spec/api/controllers/channel/iam/shared_examples/required_features.rb')

RSpec.describe Channel::Iam::FrAuthenticator do
  describe '#required_features' do
    include_examples 'required_features', nil, %i[fr_project]
  end

  describe '#build headers' do
    it 'generates jwt for requester' do
      requester = add_new_user(@account)
      requester.make_current
      headers = described_class.new(nil).build_headers
      expect(headers).to have_key('authorization')
      token = headers['authorization'].split[1]
      data = JWE.decrypt(token, FRESHRELEASE_CONFIG[:api_secret])
      decoded_data = JWT.decode(data, FRESHRELEASE_CONFIG[:api_secret])[0]
      expect(decoded_data['type']).to be_eql('requester')
    end

    it 'generates jwt for agent' do
      agent = add_agent(@account, { user_roles_attributes: [role_id: @account.roles.agent_role.id] })
      agent.make_current
      allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
      headers = described_class.new(nil).build_headers
      expect(headers).to have_key('authorization')
      token = headers['authorization'].split[1]
      data = JWE.decrypt(token, FRESHRELEASE_CONFIG[:api_secret])
      decoded_data = JWT.decode(data, FRESHRELEASE_CONFIG[:api_secret])[0]
      expect(decoded_data['type']).to be_eql('agent')
    end

    it 'generates jwt for account with fr_app installed' do
      agent = add_agent(@account, { user_roles_attributes: [role_id: @account.roles.agent_role.id] })
      agent.make_current
      allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
      fr_app_setup_with_installed_application_without_input
      headers = described_class.new(nil).build_headers
      expect(headers).to have_key('authorization')
    ensure
      @account.features.fr_project.destroy!
      uninstall_app('freshrelease')
    end

    it 'generates jwt for account with fr_app installed and has input' do
      agent = add_agent(@account, { user_roles_attributes: [role_id: @account.roles.agent_role.id] })
      agent.make_current
      allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
      fr_app_setup_with_installed_application_with_input
      headers = described_class.new(nil).build_headers
      expect(headers).to have_key('authorization')
    ensure
      @account.features.fr_project.destroy!
      uninstall_app('freshrelease')
    end

    it 'generates jwt for account with fr_app installed and doesnt have config or input' do
      agent = add_agent(@account, { user_roles_attributes: [role_id: @account.roles.agent_role.id] })
      agent.make_current
      allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
      fr_app_setup
      allow_any_instance_of(Account).to receive(:freshid_bundle_id).and_return(12345678)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      @app = FactoryBot.build(:installed_application, 'application_id' => Integrations::Application.find_by(name: 'freshrelease').id, 'account_id' => @account.id, 'configs' => {})
      @app.save
      headers = described_class.new(nil).build_headers
      expect(headers).to have_key('authorization')
    ensure
      @account.features.fr_project.destroy!
      uninstall_app('freshrelease')
    end

    it 'generates jwt for account with doesnt have fr_app installed' do
      agent = add_agent(@account, { user_roles_attributes: [role_id: @account.roles.agent_role.id] })
      agent.make_current
      allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:fr_app).and_return(nil)
      headers = described_class.new(nil).build_headers
      expect(headers).to have_key('authorization')
    ensure
      @account.features.fr_project.destroy!
    end
  end

  private

  def fr_app_setup
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    @account.features.fr_project.create unless @account.features_included?(:fr_project)
  end

  def fr_app_setup_with_installed_application_without_input
    fr_app_setup
    allow_any_instance_of(Account).to receive(:freshid_bundle_id).and_return(12345678)
    install_app('freshrelease', {})
  end

  def fr_app_setup_with_installed_application_with_input
    fr_app_setup
    allow_any_instance_of(Account).to receive(:freshid_bundle_id).and_return(12345678)
    install_app('freshrelease', { domain: 'xyz@yopmail.com' })
  end

  def install_app(app_name, inputs_hash)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    @app = FactoryBot.build(:installed_application, 'application_id' => Integrations::Application.find_by(name: app_name).id, 'account_id' => @account.id)
    @app.set_configs(inputs_hash)
    @app.save
  end

  def uninstall_app(app_name)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    @account.installed_applications.with_name(app_name).each { |installed_app| installed_app.destroy }
  end
end
