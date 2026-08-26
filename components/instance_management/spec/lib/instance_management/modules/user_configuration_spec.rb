# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::UserConfiguration, instance_management: true do
  include ContactFieldsHelper
  include UsersHelper
  include Cmdb::CmdbTestHelper

  include_examples :ConfigurationActions, {module_name: 'UserConfiguration', _partial_status: false, _dependencies: false, global: true}

  before do
    allow_any_instance_of(Account).to receive(:work_schedule_enabled?).and_return(true)
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it "imports when requester has date and checkbox custom fields" do
    @target_account.make_current
    @target_workspace = @target_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
    contact_form = Account.current.contact_form
    @checkbox_field = contact_form.all_custom_checkbox_fields.first || create_contact_field(cf_params(type: "checkbox", field_type: "custom_checkbox", label: Faker::Name.name, editable_in_signup: "true"))
    @date_field = contact_form.all_custom_date_contact_fields.first || create_contact_field(cf_params(type: "date", field_type: "custom_date", label: Faker::Name.name, editable_in_signup: "true"))
    contact_form.reload

    date = Time.zone.today
    model_hash = {
      name: Faker::Name.name,
      email: Faker::Internet.email,
      custom_field: {
        "#{@checkbox_field.name}": false,
        "#{@date_field.name}": date.to_s,
      }
    }

    status, _imported_model_id, imported_model = module_handler.import(nil, Faker::Lorem.word, model_hash)
    expect(status).to eql(InstanceManagement::ConfigSetItem.statuses[:completed])
    expect(imported_model.send(@date_field.name)).to eq(date)
    expect(imported_model.send(@checkbox_field.name)).to eq(false)
  end

  it 'should return internal url for dynamic model' do
    user = new_model_data_from_source
    instance_config = Account.current.instance_configurations.find_by(entity_api_name: user.api_name, module_type: 'UserConfiguration')
    internal_url = described_class.new.internal_url(instance_config)
    expect(internal_url).to be_eql("/itil/requesters/#{user.id}")
  end

  it 'should raise error if config is not sent' do
    expect { described_class.new.internal_url(nil) }.to raise_error(InstanceManagement::Exceptions::CustomException)
  end

  it 'should have parent_id in the export hash' do
    user1 = new_model_data_from_source
    user2 = new_model_data_from_source
    user2.parent_id = user1.id
    user2.save!
    model_hash = InstanceManagement::Modules::UserConfiguration.new.export(user2)
    expect(model_hash[:parent_id]).to be_eql(user1.api_name)
  ensure
    user1.destroy
    user2.destroy
  end

  it 'should raise error if entity_type is not sent' do
    field = new_model_data_from_source
    instance_config = Account.current.instance_configurations.find_by(entity_api_name: field.api_name, module_type: 'UserConfiguration')
    instance_config.entity_type = nil
    instance_config.save(validate: false)
    expect { described_class.new.internal_url(instance_config) }.to raise_error(InstanceManagement::Exceptions::CustomException)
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

  it 'should pre process tags to create newly added tags' do
    tags = [Faker::Lorem.characters(number: 10), Faker::Lorem.characters(number: 10)].join(', ')
    expect_any_instance_of(Account).to receive(:clear_tags_from_cache).twice
    expect do
      InstanceManagement::Modules::UserConfiguration.preprocess_tags(tags)
    end.not_to raise_error

    Account.any_instance.unstub(:clear_tags_from_cache)

    tags = [Faker::Lorem.characters(number: 10), Faker::Lorem.characters(number: 10)].join(', ')
    expect(Helpdesk::Tag).to receive(:import!).and_raise(StandardError)
    expect do
      InstanceManagement::Modules::UserConfiguration.preprocess_tags(tags)
    end.not_to raise_error
  end

  it 'validate secondary_email_params' do
    user = add_new_user(Account.current)
    email = "#{Time.now.to_i}#{Faker::Internet.email}"
    UserEmail.create({ email: email, primary_role: 0, user_id: user.id, account_id: Account.current.id })
    model_hash = {
      user: {
        name: Faker::Name.name,
        email: email
      }
    }
    module_handler.safe_send(:secondary_email_params, user, model_hash[:user])
  end

  private

  def successful_import_model
    Account.current.users.last
  end

  def expected_keys
    %i[work_schedule first_name last_name email job_title time_zone language vip_user address time_format custom_field helpdesk_agent deleted phone mobile
      description secondary_emails tag_names department_head change_department_head location departments reporting_manager external_id blocked single_access_token parent_id work_schedule api_key_enabled]
  end

  def update_attribute_value
    [:last_name, Faker::Lorem.characters(number: 3)]
  end

  def new_model_data_from_source
    add_new_user(Account.current)
  end

  def model_for_api_name(email = nil)
    add_new_user(Account.current, {email: email, create_new: true})
  end

  def model_scoper
    User.all
  end

  def mock_api_name
    unique_test_email
  end

  def update_api_name_attribute(model)
    model.update(email: mock_api_name)
  end

  def api_name_attribute
    :email
  end

  def model_with_same_name(source_name)
    expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordInvalid, /Email has already been taken/)
  end

  # def model_dependency_list
  #   ['Itil::Department', 'Itil::Department', 'Cmdb::Location', 'Agent']
  # end

  # def new_model_data_with_dependency
  #   agent = add_test_agent(Account.current)
  #   location = create_location
  #   dep1 = create_department
  #   dep2 = create_department
  #   new_user = FactoryBot.build(:user,
  #                                name: 'Dummy user',
  #                                email: Faker::Internet.email,
  #                                time_zone: 'Chennai',
  #                                delta: 1,
  #                                deleted: 0,
  #                                blocked: 0,
  #                                language: 'en')
  #   new_user.location_id = location.id
  #   new_user.user_role = nil
  #   new_user.helpdesk_agent = false
  #   new_user.department_ids = [dep1.id, dep2.id]
  #   new_user.reporting_manager_id = agent.id
  #   new_user.save
  #   new_user
  # end

  # it 'should check dependencies for the model' do
  #   Sidekiq::Testing.inline! do
  #     model = new_model_data_with_dependency
  #     location = create_location
  #     dep1 = create_dummy_department
  #     model.location_id = location.id
  #     model.save
  #     model.department_ids = [dep1.id]
  #     model.save
  #     if model
  #       instance_config = Account.current.instance_configurations.find_by(entity_api_name: model.api_name, entity_type: model.class.name, entity_id: model.id)
  #       dependency_types = instance_config.dependent_configurations.collect(&:entity_type)
  #       expect(dependency_types).to match_array(['Cmdb::Location', 'Agent', 'Itil::Department', 'Itil::Department'])
  #     end
  #   end
  # end

  # def create_dummy_department
  #   dep1 = FactoryBot.build(:itil_department, account_id: Account.current.id)
  #   dep1.api_name = dep1.name
  #   dep1.save(validate: false)
  #   dep1
  # end
end
