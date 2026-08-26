# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::ContractsController, type: :controller do
  include RolesHelper
  include Cmdb::VendorHelper
  include Cmdb::CmdbTestHelper

  setup :activate_authlogic

  before_all do
    @account.reload.make_current
    @ws1 = @account.workspaces.create(
      name: 'Workspace1', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
      template_type: Workspace::TEMPLATE_TYPE[:it]
    )

    @view_role = create_role(privilege_list: ['view_contracts'])
    @manage_role = create_role(privilege_list: ['manage_contracts'])
    @delete_role = create_role(privilege_list: ['delete_contracts'])
  end

  before do
    allow_any_instance_of(Workspace::Path::WebPath).to receive(:matches?).and_return(true)
    @account.reload.make_current
  end

  after(:each) do
    @account.reload.make_current
  end

  it 'should not delete a contract not assigned to the agent with assigned scope' do
    vendor = create_itil_vendor
    contract = create_contract(vendor_id: vendor.id, workspace_id: @ws1.display_id,
      current_data_attributes: {cost: Faker::Number.number(digits: 3), start_date: Time.zone.today.strftime('%Y/%m/%d'),  
      end_date: rand(1.year.to_i).seconds.from_now.strftime('%Y/%m/%d')})

    ws_info = {
      workspace_info: [
        {workspace_id: @ws1.display_id, observer_of: [], member_of: [], roles:[{role_id: @delete_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']}]}
      ]
    }
    user = add_test_esm_agent(@account, ws_info)
    user.make_current
    @user = user
    log_in(user)

    delete :destroy, params: {id: contract.display_id}, format: 'html'

    @account.cmdb_contracts.find_by(name: contract.name).should_not be nil
    expect(response).to have_http_status(302)
    response.should redirect_to cmdb_contract_filter_default_path('active')
  end

  it 'should delete a contract assigned to the agent with assigned scope' do
    ws_info = {
      workspace_info: [
        {workspace_id: @ws1.display_id, observer_of: [], member_of: [], roles:[{role_id: @delete_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']}]}
      ]
    }
    user = add_test_esm_agent(@account, ws_info)
    user.make_current
    @user = user
    log_in(user)

    vendor = create_itil_vendor
    contract = create_contract(vendor_id: vendor.id, workspace_id: @ws1.display_id,
      current_data_attributes: {cost: Faker::Number.number(digits: 3), start_date: Time.zone.today.strftime('%Y/%m/%d'),  
      end_date: rand(1.year.to_i).seconds.from_now.strftime('%Y/%m/%d')})

    delete :destroy, params: {id: contract.display_id}, format: 'html'

    request.flash[:notice].should =~ Regexp.new(I18n.t('cmdb.contract.delete_single'))
    @account.cmdb_contracts.find_by(name: contract.name).should be nil
    response.should redirect_to cmdb_contract_filter_default_path('active')
  end
end
