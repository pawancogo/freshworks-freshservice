# frozen_string_literal: true

require 'spec_helper'

describe Support::Catalog::RequestedItemsController do

  include TicketHelper
  include RolesHelper
  include Itil::RequesterGroupHelper
  include GroupHelper
  include MobileHelper
  include APIAuthHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Catalog::ItemHelper
  include Itil::ApprovalHelper

  setup :activate_authlogic

  before(:each) do
    login_admin
  end

  before_all do
    @category = create_service_category
    @group = @account.groups.first
    @user = add_new_user(@account)
    @group_role = create_ticket_group_role
    group_role_arr = [{ role_id: @group_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]
    @group_agent = add_test_agent(@account, {user_roles_attributes: group_role_arr, group_id: @group.id})
    @restricted_role = create_ticket_restricted_role
    @restricted_agent = add_test_agent(@account, {role: @restricted_role.id})
    @admin_agent = get_admin
    @requester_group = create_requester_group(@account)
    @requester_group_user = add_new_user(@account, requester_group_ids: [@requester_group.id])
    @requester_group_item = create_service_item(@category.id, group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {group_id: @requester_group.id})
  end

  let(:item) { create_service_item(@category.id) }

  let(:service_request) { create_service_request }

  describe '#edit' do
    it 'should fetch requested items' do
      req_item = create_catalog_requested_item(service_request.id, item.id, 1)
      create_service_request_approval(approvable: service_request, member_id: 1, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
      get :edit, params: { requested_item_id: "#{req_item.id}",
      service_request_id: "#{service_request.id}", id: "#{service_request.display_id}" }, format: :html
      expect(response).to be_successful
      response.should render_template 'catalog/shared/_support_requested_item_edit_form'
      response.body.should =~ /service_request_id=#{service_request.id}/
    end

    it 'should fetch requested items with bo' do
      item = create_service_item_with_lookup_fields(@category.id, {with_conditions: true})
      req_item = create_catalog_requested_item(service_request.id, item.id, 1)
      create_service_request_approval(approvable: service_request, member_id: 1, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
      get :edit, params: { requested_item_id: "#{req_item.id}",
      service_request_id: "#{service_request.id}", id: "#{service_request.display_id}" }, format: :html
      expect(response).to be_successful
      response.should render_template 'catalog/shared/_support_requested_item_edit_form'
      response.body.should =~ /service_request_id=#{service_request.id}/
    end

    it 'should fetch requested items with bo hash conditions' do
      item = create_service_item_with_lookup_fields_condition_hash(@category.id, {with_conditions: true})
      req_item = create_catalog_requested_item(service_request.id, item.id, 1)
      create_service_request_approval(approvable: service_request, member_id: 1, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
      get :edit, params: { requested_item_id: "#{req_item.id}",
      service_request_id: "#{service_request.id}", id: "#{service_request.display_id}" }, format: :html
      expect(response).to be_successful
      response.should render_template 'catalog/shared/_support_requested_item_edit_form'
      response.body.should =~ /service_request_id=#{service_request.id}/
    end

  end

  describe '#update' do

    it 'should update requested item' do
      req_item = requested_item_value(item, service_request)
      update_field = item.fields.first
      create_service_request_approval(approvable: service_request, member_id: 1, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
      put :update, params: { catalog_requested_item: { stage: '1', requested_item_value_attributes: { update_field.name => 'Changed Text' } },
      commit:'Update', _: '', requested_item_id: "#{req_item.id}", service_request_id: "#{service_request.id}", id: "#{service_request.display_id}" }
      expect(response).to be_successful
      @account.catalog_items.find(item.id).requested_items.find(req_item.id).requested_item_values[update_field.label].should == 'Changed Text'
      response.should render_template 'catalog/request_items/_catalog_fields_show'
    end

    it 'should not update the requested item if not allowed to update' do
      req_item = requested_item_value(item, service_request)
      item.update(deleted: true)
      update_field = item.fields.first
      create_service_request_approval(approvable: service_request, member_id: 1, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
      put :update, params: { catalog_requested_item: { requested_item_value_attributes: { update_field.name => 'Changed Text' } },
      commit:'Update', _: '', requested_item_id: "#{req_item.id}",
      service_request_id: "#{service_request.id}", id: "#{service_request.display_id}" }
      item.update(deleted: false)
      response.should render_template(partial: 'catalog/request_items/_catalog_fields_show')
      @account.catalog_items.find(item.id).requested_items.find(req_item.id).requested_item_values[update_field.label].should == 'Existing Text'
    end

    it 'should show error if update failed' do
      req_item = requested_item_value(item, service_request)
      update_field = item.fields.first
      create_service_request_approval(approvable: service_request, member_id: 1, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
      allow_any_instance_of(Catalog::RequestedItem).to receive(:update).and_return(false)
      put :update, params: {  catalog_requested_item: { requested_item_value_attributes: { update_field.name => Faker::Lorem.characters(number: 5) } },
      commit: 'Update', _: '', requested_item_id: req_item.id, service_request_id: service_request.id, id: service_request.display_id }
      response.should render_template(partial: 'catalog/request_items/_catalog_fields_show')
      response.body.to_s =~ /is available for this time period/
    end
  end

end
