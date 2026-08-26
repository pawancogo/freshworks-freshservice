
require_relative '../../spec_helper'
require Rails.root.join("spec/support/workspaces_helper.rb")
module Ticket
  RSpec.describe ChangesController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Ticket::TicketsTestHelper)
    include(::Itil::ChangeHelper)
    include(::Ticket::ItilAssociationHelper)
    include(::Ticket::ChangeAssociationHelper)
    include(::WorkspacesHelper)
    include RolesHelper
    include UsersHelper
    before do
      setup
      @agent.make_current
    end

    let_it_be(:service_request) { create_ticket(ticket_type: 'Service Request') }
    let_it_be(:test_change) { create_change }
    let_it_be(:test_ticket) { create_ticket }
    let_it_be(:test_alert) do
      alert = create_ticket(ticket_type: 'Alert')
      alert.save!(:validate => false)
      alert
    end
    let_it_be(:change_cause) { create_change }
    let_it_be(:other_ticket) { create_ticket }

    def wrap_cname(params = {})
      { :change => params }
    end
    def workspace_display_id
      @account.workspaces.primary_workspace.display_id
    end
    def workspace_setup(change_type)
      allow(Workspace).to receive(:current_workspace).and_return(@account.workspaces.primary_workspace)
      add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets], workspace_display_id: workspace_display_id})
      @ws_change = create_change(workspace_id: workspace_display_id)
      @ws_ticket = create_ticket(workspace_id: workspace_display_id, requester_id: @agent.id)
      map_itil_records(@ws_ticket, @ws_change.id, change_type.to_sym, :link)
      User.current.user_roles.each do |user_role|
        RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: workspace_display_id}).call
      end
      User.current.workspace_privileges.create(workspace_id: workspace_display_id)
    end
    it("index for change") do
      begin
        (link_change(test_ticket, test_change)
        get(:index, controller_params(:ticket_id => test_ticket.display_id, :change_type => (Ticket::ChangeConstants::CHANGE_TYPE)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("changes", [test_change])))
      ensure
      end
    end
    it("index for change with workspace") do
      begin
        (
        workspace_setup(Ticket::ChangeConstants::CHANGE_TYPE)
        get(:index, controller_params(:ticket_id => @ws_ticket.display_id, :change_type => (Ticket::ChangeConstants::CHANGE_TYPE)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("changes", [@ws_change])))
      ensure
      end
    end
    it 'should get index with filter list' do
      change_count = @account.itil_changes.permissible(User.current).visible.exclude_archived_ws.size
      has_next = change_count > 30
      get :index, params: controller_params(ticket_id: test_ticket.display_id, filter: 'list', per_page: 30, change_type: (Ticket::ChangeConstants::CHANGE_TYPE))[:params]
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['meta']['has_next'].to_s).to(eq(has_next.to_s))
    end

    it 'should throw 400 with ivalid filter for get index' do
      get :index, params: controller_params(ticket_id: test_ticket.display_id, filter: 'abcd', per_page: 30, change_type: (Ticket::ChangeConstants::CHANGE_TYPE))[:params]
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it("index for change with workspace single mode") do
      begin
        (allow(Workspace).to(receive(:multi_workspace_mode?).and_return(false))

        workspace_setup(Ticket::ChangeConstants::CHANGE_TYPE)
        get(:index, controller_params(:ticket_id => @ws_ticket.display_id, :change_type => (Ticket::ChangeConstants::CHANGE_TYPE)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("changes", [@ws_change])))
      ensure
      end
    end
    it("index for change for alert ticket") do
      begin
        (link_change(test_alert, test_change)
        get(:index, controller_params(:ticket_id => test_alert.display_id, :change_type => (Ticket::ChangeConstants::CHANGE_TYPE)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("changes", [test_change])))
      ensure
      end
    end
    it("index for change for deleted ticket") do
      begin
        (ticket = create_ticket
        ticket.update(:deleted => true)
        link_change(ticket, test_change)
        get(:index, controller_params(:ticket_id => ticket.display_id, :change_type => (Ticket::ChangeConstants::CHANGE_TYPE)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("changes", [test_change])))
      ensure
        (ticket&.destroy)
      end
    end
    it("index for change for spam ticket") do
      begin
        (ticket = create_ticket
        ticket.update(:spam => true)
        link_change(ticket, test_change)
        get(:index, controller_params(:ticket_id => ticket.display_id, :change_type => (Ticket::ChangeConstants::CHANGE_TYPE)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("changes", [test_change])))
      end
    end
    it("index with translations") do
      begin
        (link_change(test_ticket, test_change)
        @agent.language = "fr"
        @agent.save
        get(:index, controller_params(:ticket_id => test_ticket.display_id, :change_type => (Ticket::ChangeConstants::CHANGE_TYPE)))
        assert_response(200)
        expect(:fr).to(eq(I18n.locale))
        index_response = JSON.parse(response.body)["changes"]
        expect(index_response.first["status_name"]).to(be_truthy)
        expect(index_response.first["priority_name"]).to(be_truthy))
      ensure
        (@agent.language = "en"
        @agent.save
        I18n.locale = "en")
      end
    end
    it("index for change cause") do
      begin
        (link_change_cause(test_ticket, change_cause)
        get(:index, controller_params(:ticket_id => test_ticket.display_id, :change_type => (Ticket::ChangeConstants::CHANGE_CAUSE_TYPE)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("changes", [change_cause])))
      end
    end
    it("index for change cause with workspace") do
      begin
        (
        workspace_setup(Ticket::ChangeConstants::CHANGE_CAUSE_TYPE)
        get(:index, controller_params(:ticket_id => @ws_ticket.display_id, :change_type => (Ticket::ChangeConstants::CHANGE_CAUSE_TYPE)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("changes", [@ws_change])))
      ensure
      end
    end
    it("index for change cause with workspace single mode") do
      begin
        (allow(Workspace).to(receive(:multi_workspace_mode?).and_return(false))

        workspace_setup(Ticket::ChangeConstants::CHANGE_CAUSE_TYPE)
        get(:index, controller_params(:ticket_id => @ws_ticket.display_id, :change_type => (Ticket::ChangeConstants::CHANGE_CAUSE_TYPE)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("changes", [@ws_change])))
      ensure
      end
    end
    it("index for change cause for alert ticket") do
      begin
        (link_change_cause(test_alert, change_cause)
        get(:index, controller_params(:ticket_id => test_alert.display_id, :change_type => (Ticket::ChangeConstants::CHANGE_CAUSE_TYPE)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("changes", [change_cause])))
      end
    end
    it("index for change cause for deleted ticket") do
      begin
        (ticket = create_ticket
        ticket.update(:deleted => true)
        link_change_cause(ticket, change_cause)
        get(:index, controller_params(:ticket_id => ticket.display_id, :change_type => (Ticket::ChangeConstants::CHANGE_CAUSE_TYPE)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("changes", [change_cause])))
      ensure
      end
    end
    it("index for change cause for spam ticket") do
      begin
        (ticket = create_ticket
        ticket.update(:spam => true)
        link_change_cause(ticket, change_cause)
        get(:index, controller_params(:ticket_id => ticket.display_id, :change_type => (Ticket::ChangeConstants::CHANGE_CAUSE_TYPE)))
        assert_response(200)
        index_response = JSON.parse(response.body)
        expect(index_response).to match_json_expression(response_pattern("changes", [change_cause])))
      ensure
      end
    end
    it("index with invalid ticket id") do
      begin
        link_change(test_ticket, test_change)
        get(:index, controller_params(:ticket_id => invalid_ticket_display_id, :change_type => (Ticket::ChangeConstants::CHANGE_TYPE)))
        assert_response(400)
        match_json([bad_request_error_pattern("ticket_id", "Ticket does not exist for provided display_id")])
      ensure
      end
    end
    it("update with type link with change") do
      put :update, construct_params({ ticket_id: test_ticket.display_id, id: test_change.display_id }.merge!(link_change_param), link_change_param)
      test_ticket.reload
      assert_response(200)
      expect(test_change.id).to eq test_ticket.changes_attribute_for_getter(skip_multiple: true)
    end
    it('update with type link with change without ticket edit permission') do
      begin
        (allow_any_instance_of(User).to(receive(:privilege?).with(:edit_ticket_properties, test_ticket, {options: {account_level_access: false, workspace_id: nil}}).and_return(false))
         put(:update, construct_params({ ticket_id: test_ticket.display_id, id: test_change.display_id }.merge!(link_change_param), link_change_param))
         test_ticket.reload
         assert_response(403))
      ensure
      end
    end
    it('update with type unlink with change without ticket edit permission') do
      allow_any_instance_of(User).to(receive(:privilege?).with(:edit_ticket_properties, test_ticket, {options: {account_level_access: false, workspace_id: nil}}).and_return(false))
      link_change(test_ticket, test_change)
      params = { type: (Ticket::ChangeConstants::UNLINK), change_type: (Ticket::ChangeConstants::CHANGE_TYPE) }
      put(:update, construct_params({ ticket_id: test_ticket.display_id, id: test_change.display_id }.merge!(params), params))
      test_ticket.reload
      assert_response(403)
    end
    it("update with type unlink with change") do
      link_change(test_ticket, test_change)
      params = { :type => (Ticket::ChangeConstants::UNLINK), :change_type => (Ticket::ChangeConstants::CHANGE_TYPE) }
      put(:update, construct_params({ :ticket_id => test_ticket.display_id, :id => test_change.display_id }.merge!(params), params))
      test_ticket.reload
      assert_response(200)
      expect(nil).to(eq(test_ticket.itil_ticket.change_id))
    end
    it("update with type link with change for alert ticket") do
      put :update, construct_params({ ticket_id: test_alert.display_id, id: test_change.display_id }.merge!(link_change_param), link_change_param)
      test_alert.reload
      assert_response(200)
      expect(test_change.id).to eq test_alert.changes_attribute_for_getter(skip_multiple: true)
    end
    it("update with type unlink with change for alert ticket") do
      link_change(test_alert, test_change)
      params = { :type => (Ticket::ChangeConstants::UNLINK), :change_type => (Ticket::ChangeConstants::CHANGE_TYPE) }
      put(:update, construct_params({ :ticket_id => test_alert.display_id, :id => test_change.display_id }.merge!(params), params))
      test_alert.reload
      assert_response(200)
      expect(nil).to(eq(test_alert.itil_ticket.change_id))
    end
    it("update with type link with change cause") do
      put :update, construct_params({ ticket_id: test_ticket.display_id, id: change_cause.display_id }.merge!(link_change_cause_param), link_change_cause_param)
      test_ticket.reload
      assert_response(200)
      expect(change_cause.id).to eq test_ticket.change_causes_attribute_for_getter(skip_multiple: true)
    end
    it("update with type unlink with change cause") do
      link_change_cause(test_ticket, change_cause)
      params = { :type => (Ticket::ChangeConstants::UNLINK), :change_type => (Ticket::ChangeConstants::CHANGE_CAUSE_TYPE) }
      put(:update, construct_params({ :ticket_id => test_ticket.display_id, :id => change_cause.display_id }.merge!(params), params))
      test_ticket.reload
      assert_response(200)
      expect(nil).to(eq(test_ticket.itil_ticket.change_cause_id))
    end
    it("update with type link with change cause for alert ticket") do
      put :update, construct_params({ ticket_id: test_alert.display_id, id: change_cause.display_id }.merge!(link_change_cause_param), link_change_cause_param)
      test_alert.reload
      assert_response(200)
      expect(change_cause.id).to eq test_alert.change_causes_attribute_for_getter(skip_multiple: true)
    end
    it("update with type unlink with change cause for alert ticket") do
      link_change_cause(test_alert, change_cause)
      params = { :type => (Ticket::ChangeConstants::UNLINK), :change_type => (Ticket::ChangeConstants::CHANGE_CAUSE_TYPE) }
      put(:update, construct_params({ :ticket_id => test_alert.display_id, :id => change_cause.display_id }.merge!(params), params))
      test_alert.reload
      assert_response(200)
      expect(nil).to(eq(test_alert.itil_ticket.change_cause_id))
    end
    it("update unlink change cause with service request") do
      ticket = create_ticket
      link_change_cause(ticket, change_cause)
      ticket.update(ticket_type: 'Service Request')
      params = { :type => (Ticket::ChangeConstants::UNLINK), :change_type => (Ticket::ChangeConstants::CHANGE_CAUSE_TYPE) }
      put(:update, construct_params({ :ticket_id => ticket.display_id, :id => change_cause.display_id }.merge!(params), params))
      ticket.reload
      assert_response(200)
      expect(nil).to(eq(ticket.itil_ticket.change_cause_id))
    end
    it("update with invalid type") do
      type = Faker::Lorem.word
      params = { :type => type, :change_type => (Ticket::ChangeConstants::CHANGE_CAUSE_TYPE) }
      put(:update, construct_params({ :ticket_id => test_ticket.display_id, :id => test_change.display_id }.merge!(params), params))
      assert_response(400)
      match_json([bad_request_error_pattern("type", "#{type} is not a valid type")])
    end
    it("update with invalid change type") do
      change_type = Faker::Lorem.word
      params = { :type => (Ticket::ChangeConstants::LINK), :change_type => change_type }
      put(:update, construct_params({ :ticket_id => test_ticket.display_id, :id => test_change.display_id }.merge!(params), params))
      assert_response(400)
      match_json([bad_request_error_pattern("change_type", "#{change_type} is not a valid change_type")])
    end
    it("update with invalid ticket display id") do
      put(:update, construct_params({ :ticket_id => invalid_ticket_display_id, :id => test_change.display_id }.merge!(link_change_param), link_change_param))
      assert_response(400)
      match_json([bad_request_error_pattern("ticket_id", "Ticket does not exist for provided display_id")])
    end
    it("update with invalid change display id") do
      put(:update, construct_params({ :ticket_id => test_ticket.display_id, :id => invalid_change_display_id }.merge!(link_change_param), link_change_param))
      assert_response(400)
      match_json([bad_request_error_pattern("change_display_id", "The Change does not exist or user not have permission")])
    end
    it("update when change already associated") do
      link_change(test_ticket, test_change)
      put :update, construct_params({ ticket_id: test_ticket.display_id, id: test_change.display_id }.merge!(link_change_param), link_change_param)
      assert_response(400)
      match_json([bad_request_error_pattern('change_display_id', 'Some other Change initiated by the ticket is associated with this ticket')])
    end
    it("update when change cause already associated") do
      link_change_cause(test_ticket, change_cause)
      put :update, construct_params({ ticket_id: test_ticket.display_id, id: change_cause.display_id }.merge!(link_change_cause_param), link_change_cause_param)
      assert_response(400)
      match_json([bad_request_error_pattern('change_display_id', 'Some other Change initiating the ticket is associated with this ticket')])
    end
    it("update when change id same as change cause id") do
      begin
        (link_change_cause(test_ticket, change_cause)
        put(:update, construct_params({ :ticket_id => test_ticket.display_id, :id => change_cause.display_id }.merge!(link_change_param), link_change_param))
        assert_response(400)
        match_json([bad_request_error_pattern("change_display_id", "change initiating the ticket and change initiated by the ticket cannot be same")]))
      ensure
      end
    end
    it("update when change cause id same as change id") do
      begin
        (link_change(test_ticket, test_change)
        put(:update, construct_params({ :ticket_id => test_ticket.display_id, :id => test_change.display_id }.merge!(link_change_cause_param), link_change_cause_param))
        assert_response(400)
        match_json([bad_request_error_pattern("change_display_id", "change initiating the ticket and change initiated by the ticket cannot be same")]))
      ensure
      end
    end
    it("update when change cause with service request") do
      put(:update, construct_params({ :ticket_id => service_request.display_id, :id => change_cause.display_id }.merge!(link_change_cause_param), link_change_cause_param))
      assert_response(400)
      match_json([bad_request_error_pattern("ticket_display_id", "Only incident ticket and Alert can be associated with change initiating the ticket")])
    end
    it("update when change with alert request") do
      other_ticket.assign_attributes(:ticket_type => "New type")
      other_ticket.save(:validate => false)
      put(:update, construct_params({ :ticket_id => other_ticket.display_id, :id => test_change.display_id }.merge!(link_change_param), link_change_param))
      assert_response(400)
      match_json([bad_request_error_pattern("ticket_display_id", "Only incident ticket and Service Request and Alert can be associated with change")])
    end
    it("update without view changes privilege") do
      begin
        (allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        allow_any_instance_of(User).to(receive(:privilege?).with(:view_changes).and_return(false))
        put(:update, construct_params({ :ticket_id => test_ticket.display_id, :id => test_change.display_id }.merge!(link_change_param), link_change_param))
        assert_response(403))
      ensure

      end
    end
    it("index when user cannot view all tickets") do
      begin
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
        get(:index, controller_params(:ticket_id => test_ticket.display_id, :change_type => (Ticket::ChangeConstants::CHANGE_TYPE)))
        assert_response(400)
        match_json([bad_request_error_pattern('ticket_id', 'Ticket does not exist for provided display_id', code: :invalid_value)])
      ensure
        @account.remove_feature(:itil_modules)
      end
    end
    it("index without itil module feature") do
      begin
        (@account.remove_feature(:itil_modules)
        get(:index, controller_params(:ticket_id => test_ticket.display_id, :change_type => (Ticket::ChangeConstants::CHANGE_TYPE)))
        assert_response(403)
        match_json(request_error_pattern("require_feature", :feature => "Itil Modules")))
      ensure
        @account.add_feature(:itil_modules)
      end
    end

    context 'Ember ability to associate multiple changes to ticket' do

      it 'test_associate_multiple_changes_to_the_ticket ' do
        changes_display_ids = []
        5.times do
          change = create_change
          changes_display_ids << change.display_id
        end
        put(:associate , construct_params({ item_ids: changes_display_ids , change_type: (Ticket::ChangeConstants::CHANGE_TYPE) , type: 'link'  , version: 'private' , ticket_id: test_ticket.display_id } ))
        assert_response(200)
        response_data = JSON.parse(response.body)
        expect(response_data['changes'].count).to eq(changes_display_ids.count)
        expect(response_data['changes']).not_to be_empty
        expect(test_ticket.changes_attribute_for_getter(attribute_type: :display_id).sort).to eq(changes_display_ids.sort)
      end

      it 'test_associate_multiple_changes_to_the_ticket without ticket edit permission' do
        allow_any_instance_of(User).to(receive(:privilege?).and_return(true))
        allow_any_instance_of(User).to(receive(:privilege?).with(:edit_ticket_properties, test_ticket, {options: {account_level_access: false, workspace_id: nil}}).and_return(false))
        changes_display_ids = []
        5.times do
          change = create_change
          changes_display_ids << change.display_id
        end
        put(:associate , construct_params({ item_ids: changes_display_ids , change_type: (Ticket::ChangeConstants::CHANGE_TYPE) , type: 'link'  , version: 'private' , ticket_id: test_ticket.display_id } ))
        assert_response(403)
      end

      it 'test_associate_multiple_change_causes_to_the_ticket ' do
        change_causes_display_ids = []
        5.times do
          change = create_change
          change_causes_display_ids << change.display_id
        end
        put(:associate , construct_params({ item_ids: change_causes_display_ids , change_type: (Ticket::ChangeConstants::CHANGE_CAUSE_TYPE) , type: 'link'  , version: 'private' , ticket_id: test_ticket.display_id } ))
        assert_response(200)
        response_data = JSON.parse(response.body)
        expect(response_data['changes'].count).to eq(change_causes_display_ids.count)
        expect(response_data['changes']).not_to be_empty
        expect(test_ticket.change_causes_attribute_for_getter(attribute_type: :display_id).sort).to eq(change_causes_display_ids.sort)
      end

      it 'test_associate_duplicate_change_ids_to_the_ticket' do
        change = create_change
        map_itil_records(test_ticket, change.id, :change, :link)
        put(:associate , construct_params({ item_ids: [ change.display_id ] , change_type: (Ticket::ChangeConstants::CHANGE_TYPE) , type: 'link'  , version: 'private' , ticket_id: test_ticket.display_id } ))
        assert_response(400)
        match_json([bad_request_error_pattern('change_display_id', 'Some other Change initiated by the ticket is associated with this ticket')])
        change_display_ids = test_ticket.changes_attribute_for_getter(attribute_type: :display_id)
        change_cause_display_ids = test_ticket.change_causes_attribute_for_getter(attribute_type: :display_id)
        expect((change_cause_display_ids & change_display_ids).empty?).to eq(true)
      end

      it 'test_associate_duplicate_change_cause_ids_to_the_ticket' do
        change = create_change
        map_itil_records(test_ticket, change.id, :change_cause, :link)
        put(:associate , construct_params({ item_ids: [ change.display_id ] , change_type: (Ticket::ChangeConstants::CHANGE_CAUSE_TYPE) , type: 'link'  , version: 'private' , ticket_id: test_ticket.display_id } ))
        assert_response(400)
        match_json([bad_request_error_pattern('change_display_id', 'Some other Change initiating the ticket is associated with this ticket')])
        change_cause_display_ids = test_ticket.change_causes_attribute_for_getter(attribute_type: :display_id)
        change_display_ids = test_ticket.changes_attribute_for_getter(attribute_type: :display_id)
        expect((change_display_ids & change_cause_display_ids).empty?).to eq(true)
      end

      it 'update when same change is same as change cause' do
        change = create_change
        map_itil_records(test_ticket, change.id, :change, :link)
        put(:associate , construct_params({ item_ids: [ change.display_id ] , change_type: (Ticket::ChangeConstants::CHANGE_CAUSE_TYPE) , type: 'link' , version: 'private' , ticket_id: test_ticket.display_id } ))
        change_display_ids = test_ticket.changes_attribute_for_getter(attribute_type: :display_id)
        change_cause_display_ids = test_ticket.change_causes_attribute_for_getter(attribute_type: :display_id)
        assert_response(400)
        match_json([bad_request_error_pattern('change_display_id', 'change initiating the ticket and change initiated by the ticket cannot be same')])
        expect((change_cause_display_ids & change_display_ids).empty?).to eq(true)
      end

      it 'update when same change_cause is same as change' do
        change = create_change
        map_itil_records(test_ticket, change.id, :change_cause, :link)
        put(:associate , construct_params({ item_ids: [ change.display_id ] , change_type: (Ticket::ChangeConstants::CHANGE_TYPE) , type: 'link' , version: 'private' , ticket_id: test_ticket.display_id } ))
        change_display_ids = test_ticket.changes_attribute_for_getter(attribute_type: :display_id)
        change_cause_display_ids = test_ticket.change_causes_attribute_for_getter(attribute_type: :display_id)
        assert_response(400)
        match_json([bad_request_error_pattern('change_display_id', 'change initiating the ticket and change initiated by the ticket cannot be same')])
        expect((change_cause_display_ids & change_display_ids).empty?).to eq(true)
      end

      it 'test_unlink_change_id_associated_to_the_ticket' do
        change = create_change
        map_itil_records(test_ticket, change.id, :change, :link)
        put(:update , construct_params({ id: change.display_id , change_type: (Ticket::ChangeConstants::CHANGE_TYPE) , type: 'unlink'  , version: 'private' , ticket_id: test_ticket.display_id } ))
        assert_response(200)
        expect(test_ticket.changes_attribute_for_getter(attribute_type: :display_id).empty?).to eq(true)
      end

      it 'test_unlink_change_cause_id_associated_to_the_ticket' do
        change = create_change
        map_itil_records(test_ticket, change.id, :change_cause, :link)
        put(:update , construct_params({ id: change.display_id , change_type: (Ticket::ChangeConstants::CHANGE_CAUSE_TYPE) , type: 'unlink'  , version: 'private' , ticket_id: test_ticket.display_id } ))
        assert_response(200)
        expect(test_ticket.change_causes_attribute_for_getter(attribute_type: :display_id).empty?).to eq(true)
      end

      it 'test_link_invalid_change_to_the_ticket' do
        change = create_change
        invalid_change = 1321544
        map_itil_records(test_ticket, change.id, :change, :link)
        put(:associate , construct_params({ item_ids: [invalid_change] , change_type: (Ticket::ChangeConstants::CHANGE_CAUSE_TYPE) , type: 'link' , version: 'private' , ticket_id: test_ticket.display_id } ))
        assert_response(400)
        error_message = JSON.parse(response.body)['errors'][0]['message']
        expect(error_message).to eq('The Change does not exist or user not have permission')
      end

      it 'associate when query param source is valid' do
        change = create_change
        put(:associate , construct_params({ item_ids: [change.display_id] , change_type: (Ticket::ChangeConstants::CHANGE_TYPE) , type: 'link' , version: 'private' , ticket_id: test_ticket.display_id, source: 'freddy_rca' } ))
        assert_response(200)
        response_data = JSON.parse(response.body)
        expect(response_data['changes'].count).to eq(1)
        expect(response_data['changes']).not_to be_empty
        expect(test_ticket.changes_attribute_for_getter(attribute_type: :display_id).sort).to eq([change.display_id].sort)
      end

      it 'associate when query param source is not valid' do
        change = create_change
        source = Faker::Lorem.word
        put(:associate , construct_params({ item_ids: [change.display_id] , change_type: (Ticket::ChangeConstants::CHANGE_TYPE) , type: 'link' , version: 'private' , ticket_id: test_ticket.display_id, source: source } ))
        assert_response(400)
        match_json([bad_request_error_pattern('source', "#{source} is not a valid source")])
      end
    end
  end
end
