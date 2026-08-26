# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagementEnableFeature, instance_management: true do
  include Cmdb::CmdbTestHelper
  include Catalog::ItemHelper
  include Itil::RequesterGroupHelper
  include ContactFieldsTestHelper
  include Ticket::TicketFieldsTestHelper
  include ItilFieldsHelper

  it 'Should not enable feature if instance_management flag not enabled' do

    allow_any_instance_of(Cmdb::PicklistValue).to receive(:populate_configuration).and_return(false)
    @account.features.instance_management_enable.destroy
    @account.features.instance_management.create
    InstanceManagement::ManageConfigurationWorker.clear
    Sidekiq::Testing.inline! do
      @account.features.instance_management_enable.create
    end
    @account.features.instance_management.create
  end

  it 'Should enable feature only for paid account' do
    allow_any_instance_of(Cmdb::PicklistValue).to receive(:populate_configuration).and_return(false)
    @account.features.instance_management_enable.destroy
    @account.features.instance_management.create
    @account.features.instance_management_enable.create
    @account.features.instance_management_enable?
    expect(@account.reload.features.instance_management_enable?).to eq(false)
    allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
    orginal_state = @account.subscription.state
    @account.subscription.update_columns(state: 'active')
    @account.features.instance_management_enable.create
    expect(@account.reload.features.instance_management_enable?).to eq(true)
    @account.subscription.update_columns(state: orginal_state)
  end

  private

  def instance_configuration_setup
    account_setup
    create_department
    create_location
    create_requester_group(@account)
    ci_type = create_ci_type
    create_nested_custom_field(ci_type_id: ci_type.id)
    catalog_item_data_setup
    field_setup
  end

  def account_setup
    Account.current.features.instance_management.create
    Account.current.clear_workspaces_from_cache
    @workspace = Account.current.workspaces.first.make_current
  end

  def field_setup
    # field = create_custom_field('change')
    # field.workspace_id = @workspace.display_id
    # field.save
    create_multiselect_dropdown_field(Array.new(5) { Faker::Lorem.characters(number: 7) }, @workspace.display_id)
    create_contact_field(cf_params({ type: 'dropdown', field_type: 'custom_dropdown', label: Faker::Lorem.characters(number: 9),
      custom_field_choices_attributes: [ {'value' => 'opt1', 'position' => 1, '_destroy' => 0},
            {'value' => 'opt2', 'position' => 2, '_destroy' => 0},
            {'value' => 'opt3', 'position' => 3, '_destroy' => 0},
            {'value' => 'opt4', 'position' => 4, '_destroy' => 0}]}))
  end

  def catalog_item_data_setup
    source_category = create_service_category(nil, **{account_id: Account.current.id, workspace_id: @workspace.display_id})
    item = create_item_will_all_configs(Account.current.id, {category_id: source_category.id, workspace_id: @workspace.display_id})
    item.save
    create_service_item(source_category.id, {workspace_id: @workspace.display_id})
  end
end
