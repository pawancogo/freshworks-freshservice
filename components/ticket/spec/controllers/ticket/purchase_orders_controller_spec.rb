require_relative '../../spec_helper'
require(Rails.root.join('components/cmdb/spec/helpers/cmdb/api_products_test_helper.rb'))
require_relative(Rails.root.join("spec/support/workspaces_helper.rb"))
module Ticket
  RSpec.describe PurchaseOrdersController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Ticket::TicketsTestHelper)
    include(::Cmdb::ApiProductsTestHelper)
    include(::Ticket::PoAssociationHelper)
    include(::WorkspacesHelper)
    include RolesHelper
    include UsersHelper
    before do
      setup
      @agent.make_current
      unless @account.features_included?(:purchase_order) then
        @account.add_feature(:purchase_order)
      end
      @service_request = create_ticket(:ticket_type => "Service Request")
      @po_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
      @po_form.save!
      @purchase_order = create_purchase_order(:name => "Purchase order 1", :po_number => "PO-12355")
      unlink_all_purchase_order
    end
    after do
      @purchase_order.destroy!
      @service_request.destroy!
      @po_form.destroy!
    end
    def link_purchase_order(service_request = @service_request)
      Pom::PurchaseOrderAssociation.create!(:module_id => Pom::PurchaseOrderAssociation::MODULE_TYPES[:ticket], :purchase_order_id => @purchase_order.id, :item_id => service_request.id)
    end
    def unlink_all_purchase_order(service_request = @service_request)
      Pom::PurchaseOrderAssociation.where("item_id = ? AND module_id=?", service_request.id, Pom::PurchaseOrderAssociation::MODULE_TYPES[:ticket]).destroy_all
    end
    def create_purchase_order(options = {})
      product = create_itil_product
      vendor = FactoryBot.build(:itil_vendor)
      vendor.save
      purchase_order = Pom::PurchaseOrder.new(:name => options[:name], :po_number => options[:po_number], :vendor_id => vendor.id, :shipping_address => "Chennai India", :billing_same_as_shipping => true, :currency_code => "USD", :account_id => @account.id, :status_id => 20, :user_id => @agent.id, :items_attributes => ([{ :name => product.name, :item_type_id => 1, :item_id => product.id, :description => product.name, :cost => 77.3, :ordered => 2, :tax => 10.5 }]))
      purchase_order.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
      purchase_order.save!
      purchase_order
    end
    def workspace_display_id
      @account.workspaces.primary_workspace.display_id
    end
    def workspace_setup
      allow(Workspace).to receive(:current_workspace).and_return(@account.workspaces.primary_workspace)
      add_agent_to_workspace(@agent, :privilege_list => (["manage_tickets"]), :workspace_display_id => workspace_display_id)
      @ws_service_request = create_ticket(:ticket_type => "Service Request", :workspace_id => workspace_display_id, :requester_id => @agent.id)
      @ws_purchase_order = create_purchase_order(:name => "Purchase order 1", :po_number => "PO-12355", :workspace_id => workspace_display_id)
      Pom::PurchaseOrderAssociation.create!(:module_id => Pom::PurchaseOrderAssociation::MODULE_TYPES[:ticket], :purchase_order_id => @ws_purchase_order.id, :item_id => @ws_service_request.id)
      User.current.user_roles.each do |user_role|
        RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: workspace_display_id}).call
      end
      User.current.workspace_privileges.create(:workspace_id => workspace_display_id)
    end
    it("index") do
      begin
        (link_purchase_order
        get(:index, controller_params(:ticket_id => @service_request.display_id, :page => (::Ticket::PoAssociationHelper::PAGE), :per_page => (::Ticket::PoAssociationHelper::CUSTOM_PER_PAGE)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern([@purchase_order])))
      ensure
        unlink_all_purchase_order
      end
    end
    it("index with workspace id") do
      begin
        (
        workspace_setup
        get(:index, controller_params(:ticket_id => @ws_service_request.display_id, :page => (::Ticket::PoAssociationHelper::PAGE), :per_page => (::Ticket::PoAssociationHelper::CUSTOM_PER_PAGE)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern([@ws_purchase_order])))
      ensure
        (
        unlink_all_purchase_order(@ws_service_request))
      end
    end
    it("index with workspace single mode") do
      begin
        (allow(Workspace).to(receive(:multi_workspace_mode?).and_return(false))

        workspace_setup
        get(:index, controller_params(:ticket_id => @ws_service_request.display_id, :page => (::Ticket::PoAssociationHelper::PAGE), :per_page => (::Ticket::PoAssociationHelper::CUSTOM_PER_PAGE)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern([@ws_purchase_order])))
      ensure
        unlink_all_purchase_order(@ws_service_request)
      end
    end
    it("index for deleted ticket") do
      begin
        service_request = create_ticket({ticket_type: 'Service Request'})
        link_purchase_order(service_request)
        service_request.update(:deleted => true)
        get(:index, controller_params(:ticket_id => service_request.display_id, :page => (::Ticket::PoAssociationHelper::PAGE), :per_page => (::Ticket::PoAssociationHelper::CUSTOM_PER_PAGE)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern([@purchase_order]))
      ensure
        (unlink_all_purchase_order(service_request)
        service_request&.destroy)
      end
    end
    it("index for spam ticket") do
      begin
        allow_any_instance_of(described_class).to receive(:scoper).and_return(Account.current.tickets)
        allow_any_instance_of(described_class).to receive(:verify_permission).and_return(true)
        workspace_setup
        service_request = create_ticket(ticket_type: 'Service Request')
        link_purchase_order(service_request)
        service_request.update(:spam => true)
        get(:index, controller_params(:ticket_id => service_request.display_id, :page => (::Ticket::PoAssociationHelper::PAGE), :per_page => (::Ticket::PoAssociationHelper::CUSTOM_PER_PAGE)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern([@purchase_order]))
      ensure
        (unlink_all_purchase_order(service_request)
        service_request&.destroy)
      end
    end
    it("index with translations") do
      begin
        (link_purchase_order
        @agent.language = "fr"
        @agent.save
        get(:index, controller_params(:ticket_id => @service_request.display_id))
        assert_response(200)
        expect(:fr).to(eq(I18n.locale))
        index_response = JSON.parse(response.body)["purchase_orders"]
        expect(index_response.first["status_name"]).to(be_truthy))
      ensure
        (@agent.language = "en"
        @agent.save
        I18n.locale = "en"
        unlink_all_purchase_order)
      end
    end
    it("index with invalid service request id") do
      begin
        (link_purchase_order
        get(:index, controller_params(:ticket_id => Faker::Number.number(digits: 22).to_i))
        assert_response(400)
        match_json([bad_request_error_pattern("ticket_id", "Ticket does not exist for provided display_id")]))
      ensure
        unlink_all_purchase_order
      end
    end
    it("index when user cannot view all tickets") do
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:view_alerts])
      primary_ws = Workspace.primary_workspace
      ws_info = {
        workspace_info: [
          { workspace_id: primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      allow(controller).to receive(:current_user).and_return(agent)
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      allow_any_instance_of(User).to(receive(:can_view_all_tickets?).and_return(false))
      get(:index, controller_params(ticket_id: @service_request.display_id))
      assert_response(400)
      match_json([bad_request_error_pattern('ticket_id', 'Ticket does not exist for provided display_id', code: :invalid_value)])
    end
    it("index without purchase order feature") do
      begin
        (allow_any_instance_of(PurchaseOrderFeature).to(receive(:seed_data).and_return(true))
        @account.remove_feature(:purchase_order)
        get(:index, controller_params(:ticket_id => @service_request.display_id))
        assert_response(403)
        match_json(request_error_pattern("require_feature", :feature => "Purchase Order")))
      ensure
        @account.add_feature(:purchase_order)

      end
    end
  end
end
