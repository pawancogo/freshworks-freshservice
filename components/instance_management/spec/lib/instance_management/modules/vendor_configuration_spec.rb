# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::VendorConfiguration, instance_management: true do

  include_examples :ConfigurationActions, { module_name: 'VendorConfiguration', _partial_status: false, _dependencies: false, global: true }

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it "imports when vendor has date and checkbox custom fields" do
    @target_account.make_current
    @target_workspace = @target_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
    vendor_form = Account.current.vendor_form
    @checkbox_field = vendor_form.custom_fields.select { |c| c.field_type == :custom_checkbox }.first || vendor_form.create_field(field_data(:custom_checkbox), true)
    @date_field = vendor_form.custom_fields.select { |cf| cf.field_type == :custom_date }.first || vendor_form.create_field(field_data(:custom_date), true)
    vendor_form.reload

    date = Time.zone.today
    model_hash = {
      name: Faker::Name.name,
      custom_field: {
        "#{@checkbox_field.name}": false,
        "#{@date_field.name}": date.to_s,
      }
    }
    status, _imported_model_id, imported_model = import_config_item_in_target(InstanceManagement::Modules::VendorConfiguration.new, Faker::Lorem.word, model_hash)
    expect(status).to eql(InstanceManagement::ConfigSetItem.statuses[:completed])
    expect(imported_model.send(@checkbox_field.name)).to eq(false)
    expect(imported_model.send(@date_field.name).to_date.to_s).to eq(date.to_s)
  end

  private

  def model_for_api_name(name = nil)
    allow_any_instance_of(Itil::Vendor).to receive(:custom_field).and_return([])
    vendor = FactoryBot.build(:itil_vendor, account_id: Account.current.id)
    vendor.name = name || Faker::Name.name
    vendor.skip_mandatory_field_check = true
    vendor.save
    vendor
  end

  def model_scoper
    Itil::Vendor.all
  end

  def successful_import_model
    Account.current.itil_vendors.last
  end

  def expected_keys
    %i[name description vendor_type contact_name email phone mobile custom_field address]
  end

  def update_attribute_value
    [:description, Faker::Lorem.sentence]
  end

  def new_model_data_from_source
    vendor = FactoryBot.build(:itil_vendor, account_id: Account.current.id)
    vendor.skip_mandatory_field_check = true
    vendor.save
    vendor
  end

  def field_data(field_type)
    {
      label: Faker::Name.name,
      type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[field_type],
      default: false,
      deleted: false,
      required: false,
      visible: true,
      choices: []
    }
  end
end