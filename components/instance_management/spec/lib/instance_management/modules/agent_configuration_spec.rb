# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::AgentConfiguration, instance_management: true do
  include ContactFieldsHelper
  include UsersHelper
  include Cmdb::CmdbTestHelper

  include_examples :ConfigurationActions, { module_name: 'AgentConfiguration', _partial_status: false, _dependencies: false, global: true, increment_case: false }

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it "imports when agent has date and checkbox custom fields" do
    @target_account.make_current
    @target_workspace = @target_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
    contact_form = Account.current.contact_form
    @checkbox_field = contact_form.all_custom_checkbox_fields.first || create_contact_field(cf_params(type: "checkbox", field_type: "custom_checkbox", label: Faker::Name.name, editable_in_signup: "true"))
    @date_field = contact_form.all_custom_date_contact_fields.first || create_contact_field(cf_params(type: "date", field_type: "custom_date", label: Faker::Name.name, editable_in_signup: "true"))
    contact_form.reload

    date = Time.zone.today
    model_hash = {
      license_type: "it_agent",
      occasional: false,
      signature_html: nil,
      user: {
        name: Faker::Name.name,
        email: Faker::Internet.email,
        custom_field: {
          "#{@checkbox_field.name}": false,
          "#{@date_field.name}": date.to_s,
        }
      }
    }

    status, _imported_model_id, imported_model = module_handler.import(nil, Faker::Lorem.word, model_hash)
    expect(status).to eql(InstanceManagement::ConfigSetItem.statuses[:completed])
    expect(imported_model.user.send(@date_field.name)).to eq(date)
    expect(imported_model.user.send(@checkbox_field.name)).to eq(false)
  end

  it "should not import if business agent limit is reached" do
    allow(ApiUserHelper).to receive(:business_agent_limit_reached?).and_return(true)
    allow(Account).to(receive(:subscribed_business_agent_licenses).and_return(0))
    @target_account.make_current
    @target_workspace = @target_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
    model_hash = {
      license_type: "business_agent",
      occasional: false,
      signature_html: nil,
      user: {
        name: Faker::Name.name,
        email: Faker::Internet.email,
      }
    }
    expect { module_handler.import(nil, Faker::Lorem.word, model_hash) }.to raise_error(ActiveRecord::RecordInvalid)
  end

  it "should import business agent" do
    allow(ApiUserHelper).to receive(:business_agent_limit_reached?).and_return(false)
    @target_account.make_current
    @target_workspace = @target_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
    model_hash = {
      license_type: "business_agent",
      occasional: false,
      signature_html: nil,
      user: {
        name: Faker::Name.name,
        email: Faker::Internet.email,
      }
    }
    status, _imported_model_id, imported_model = module_handler.import(nil, Faker::Lorem.word, model_hash)
    expect(status).to eql(InstanceManagement::ConfigSetItem.statuses[:completed])
    expect(imported_model.license_type).to eq("business_agent")
  end

  it "should import agent with workload configs" do
    allow_any_instance_of(User).to receive(:agent?).and_return(true)
    @target_account.make_current
    allow(@target_account).to receive(:route_iq_enabled?).and_return(true)
    @target_workspace = @target_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
    model_hash = {
      license_type: "it_agent",
      occasional: false,
      signature_html: nil,
      user: {
        name: Faker::Name.name,
        email: Faker::Internet.email,
        workload_configs: [
        { module_name: "ticket", load_limit: 10 }
      ]
    }
  }
    status, _imported_model_id, imported_model = module_handler.import(nil, Faker::Lorem.word, model_hash)
    expect(status).to eql(InstanceManagement::ConfigSetItem.statuses[:completed])
    expect(imported_model.workload_configs.first.module_name).to eq('ticket')
    expect(imported_model.workload_configs.first.load_limit).to eq(10)
  ensure
    @target_account.features.route_iq.destroy
  end

  it "should import agent as occasional once agent limit is reached" do
    allow(ApiUserHelper).to(receive(:agent_limit_reached?).and_return([true, 100]))
    @target_account.make_current
    @target_workspace = @target_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
    model_hash = {
      license_type: "it_agent",
      occasional: true,
      signature_html: nil,
      user: {
        name: Faker::Name.name,
        email: Faker::Internet.email,
      }
    }
    status, _imported_model_id, imported_model = module_handler.import(nil, Faker::Lorem.word, model_hash, { pass: 1 })
    expect(status).to eql(InstanceManagement::ConfigSetItem.statuses[:completed])
    expect(imported_model.occasional).to be(true)
  end

  it 'should resolve_custom_fields when custom_fields is not present in model_hash' do
    @target_account.make_current
    @target_workspace = @target_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
    contact_form = Account.current.contact_form
    @checkbox_field = contact_form.all_custom_checkbox_fields.first || create_contact_field(cf_params(type: "checkbox", field_type: "custom_checkbox", label: Faker::Name.name, editable_in_signup: "true"))
    @checkbox_field1 = create_contact_field(cf_params(type: "checkbox", field_type: "custom_checkbox", label: Faker::Name.name, editable_in_signup: "true"))
    contact_form.reload

    model_hash = {
      license_type: "it_agent",
      occasional: false,
      signature_html: nil,
      user: {
        name: Faker::Name.name,
        email: Faker::Internet.email
      }
    }
    allow_any_instance_of(ContactForm).to receive(:contact_fields_from_cache).and_return([@checkbox_field1])
    allow_any_instance_of(NilClass).to receive(:blank?).and_return(false)
    allow_any_instance_of(NilClass).to receive(:slice!).and_return(nil)
    module_handler.safe_send(:resolve_custom_fields, model_hash[:user])
  end

  it 'validate secondary_email_params' do
    user = add_new_user(Account.current)
    email = "#{Time.now.to_i}#{Faker::Internet.email}"
    UserEmail.create({ email: email, primary_role: 0, user_id: user.id, account_id: Account.current.id })
    model_hash = {
      license_type: "it_agent",
      occasional: false,
      signature_html: nil,
      user: {
        name: Faker::Name.name,
        email: email
      }
    }
    module_handler.safe_send(:secondary_email_params, user, model_hash[:user])
  end

  describe '#construct_hyperlink' do
    it 'returns the correct agent URL' do
      model = double('Agent', id: 42)
      dummy = InstanceManagement::Modules::AgentConfiguration.new
      expect(dummy.send("construct_hyperlink", model)).to eq('/agents/42')
    end
  end

  describe '#find_config_by_api_name' do
    it 'returns nil for not present api_name' do
      dummy = InstanceManagement::Modules::AgentConfiguration.new
      expect(dummy.find_config_by_api_name('test')).to be(nil)
    end
  end

  describe '#fallback_url' do
    it 'returns the agents index URL' do
      dummy = InstanceManagement::Modules::AgentConfiguration.new
      expect(dummy.send("fallback_url", 123)).to eq('/agents')
      expect(dummy.send("fallback_url", nil)).to eq('/agents')
    end
  end

  private

  def successful_import_model
    Account.current.agents.last
  end

  def expected_keys
    %i[signature_html occasional license_type user]
  end

  def update_attribute_value
    [:signature_html, Faker::Lorem.characters(number: 3)]
  end

  def new_model_data_from_source
    add_agent(Account.current).agent
  end

  def model_dependency_list
    ['Itil::Department', 'Itil::Department', 'Cmdb::Location', 'Agent']
  end

  def new_model_data_with_dependency
    agent = add_test_agent(Account.current)
    location = create_location
    dep1 = create_department
    dep2 = create_department
    new_agent = FactoryBot.build(:agent,
                                account_id: Account.current.id,
                                available: 1,
                                license_type: Agent.license_types['it_agent'])
    new_user = FactoryBot.build(:user,
                                name: 'Dummy user',
                                email: Faker::Internet.email,
                                time_zone: 'Chennai',
                                delta: 1,
                                deleted: 0,
                                blocked: 0,
                                language: 'en')
    new_user.location_id = location.id
    new_user.department_ids = [dep1.id, dep2.id]
    new_user.reporting_manager_id = agent.id
    new_user.agent = new_agent
    new_user.save
    new_user.agent
  end

  def model_for_api_name(email = nil)
    new_agent = FactoryBot.build(:agent,
                                account_id: Account.current.id,
                                available: 1,
                                license_type: Agent.license_types['it_agent'])
    new_user = FactoryBot.build(:user,
                                name: 'Dummy user',
                                email: email || Faker::Internet.email,
                                time_zone: 'Chennai',
                                delta: 1,
                                deleted: 0,
                                blocked: 0,
                                language: 'en')
    new_user.agent = new_agent
    new_user.save
    new_user.agent
  end

  def model_scoper
    Agent.all
  end

  def api_name_attribute
    :email
  end

  def mock_api_name
    Faker::Internet.email
  end

  def update_api_name_attribute(model)
    model.user.update(email: mock_api_name)
  end

  def delete_error(model_updated, _model)
    expect(model_updated.api_name).to eq(nil)
  end
end
