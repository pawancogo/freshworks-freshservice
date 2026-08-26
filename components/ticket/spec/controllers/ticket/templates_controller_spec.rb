require_relative '../../spec_helper'
require_relative(Rails.root.join("spec/support/ticket_template_helper"))
require(Rails.root.join("spec/support/workspace_helper.rb"))
require(Rails.root.join("spec/support/workspaces_helper.rb"))
module Ticket
  RSpec.describe TemplatesController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::TicketTemplateHelper)
    include(::Ticket::TicketFieldsTestHelper)
    include(::GroupHelper)
    include(::WorkspaceHelper)
    include(::WorkspacesHelper)
    include ControllerTestHelper
    include ClientHelper

    before do
      setup
      @account.features.form_templates.create
    end

    it("all ticket templates") do
      @account.ticket_templates.destroy_all
      template_ids = []
      5.times { (template_ids << create_tkt_template_with_visibility_all.id) }
      get(:index, controller_params({}))
      assert_response(200)
      result = parse_response(response.body).symbolize_keys
      expect((result[:ticket_templates].map { |t| t["id"] } - template_ids)).to(be_empty)
      expect(@account.ticket_templates.count).to(eq(result[:meta]["max_template_count"]))
    end

    describe 'ticket templates' do
      context 'when account mode is msp', account_mode: :msp do
        context 'when workspace_id is not passed' do
          let!(:global_tkt_template) { create_tkt_template_with_visibility_all(options: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }) }
          let(:inactive_client) { create_workspace(state: Workspace::WORKSPACE_STATE[:inactive]) }
          let(:inactive_client_ticket_template) { create_tkt_template_with_visibility_all(options: { workspace_id: inactive_client.display_id }) }

          before { create_tkt_template_with_visibility_all.id }

          it 'should list all ticket templates from all workspaces even from global workspace' do
            get(:index, controller_params({}))
            expect(response).to have_http_status(:ok)
            expect(parsed_response['ticket_templates'].map { |t| t['id'] }).to include(global_tkt_template.id)
          end

          it 'should not list ticket templates from inactive clients' do
            get(:index, controller_params({}))
            expect(response).to have_http_status(:ok)
            expect(parsed_response['ticket_templates'].map { |t| t['id'] }).not_to include(inactive_client_ticket_template.id)
          end

          context 'when msp_client_acl flag is enabled' do
            let(:client1) { create_client }
            let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets], role_type: Role::ROLE_TYPES[:data]) }
            let(:user) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, workspace_id: client1.display_id }] }) }
            let!(:tkt_template) { create_tkt_template_with_visibility_all(options: { workspace_id: client1.display_id }) }
            let!(:tkt_template2) { create_tkt_template_with_visibility_all(options: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }) }

            before do
              allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
              login_as(user)
            end

            it 'should list ticket templates from global and permissible workspaces' do
              get(:index, controller_params({}))
              expect(response).to have_http_status(:ok)
              response = parsed_response['ticket_templates'].map { |t| t['id'] }
              expect(response).to include(global_tkt_template.id, tkt_template.id)
              expect(response).to_not include(tkt_template2.id)
            end
          end
        end

        context 'when workspace_id is passed' do
          let(:workspace) { create_workspace }
          let!(:tkt_template) { create_tkt_template_with_visibility_all(options: { workspace_id: workspace.display_id }) }

          it 'should list ticket templates from the specified workspace' do
            get(:index, controller_params({ workspace_id: workspace.display_id }))
            expect(response).to have_http_status(:ok)
            expect(parsed_response['ticket_templates'].map { |t| t['id'] }).to include(tkt_template.id)
          end

          context 'when invalid workspace_id is passed' do
            it 'returns an empty list' do
              get(:index, controller_params({ workspace_id: Faker::Number.number(digits: 5) }))
              expect(response).to have_http_status(:ok)
              expect(parsed_response['ticket_templates']).to be_empty
            end
          end

          context 'when msp_client_acl flag is enabled' do
            let(:client1) { create_client }
            let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets], role_type: Role::ROLE_TYPES[:data]) }
            let(:user) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, workspace_id: client1.display_id }] }) }
            let!(:global_tkt_template) { create_tkt_template_with_visibility_all(options: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }) }
            let!(:tkt_template) { create_tkt_template_with_visibility_all(options: { workspace_id: client1.display_id }) }
            let!(:tkt_template2) { create_tkt_template_with_visibility_all(options: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }) }

            before do
              allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
              login_as(user)
            end

            it 'should list ticket templates from global and given workspaces' do
              get(:index, controller_params({ workspace_id: client1.display_id }))
              expect(response).to have_http_status(:ok)
              response = parsed_response['ticket_templates'].map { |t| t['id'] }
              expect(response).to include(global_tkt_template.id, tkt_template.id)
              expect(response).to_not include(tkt_template2.id)
            end
          end
        end
      end

      context 'when account mode is itsm' do
        let!(:global_tkt_template) { create_tkt_template_with_visibility_all(options: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }) }

        before { 2.times { create_tkt_template_with_visibility_all.id } }

        it 'should list all ticket templates from all workspaces except from global workspace' do
          get(:index, controller_params({}))
          expect(response).to have_http_status(:ok)
          expect(parsed_response['ticket_templates'].map { |t| t['id'] }).not_to include(global_tkt_template.id)
        end

        context 'when workspace is in draft' do
          let(:draft_workspace) { create_workspace(state: Workspace::WORKSPACE_STATE[:draft]) }
          let!(:draft_tkt_template) { create_tkt_template_with_visibility_all(options: { workspace_id: draft_workspace.display_id }) }

          it 'should list ticket templates from draft workspace' do
            get(:index, controller_params({}))
            expect(response).to have_http_status(:ok)
            expect(parsed_response['ticket_templates'].map { |t| t['id'] }).to include(draft_tkt_template.id)
          end
        end

        context 'when workspace_id is passed' do
          let!(:tkt_template) { create_tkt_template_with_visibility_all(options: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }) }

          it 'should list ticket templates from the specified workspace' do
            get(:index, controller_params({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }))
            expect(response).to have_http_status(:ok)
            expect(parsed_response['ticket_templates'].map { |t| t['id'] }).to include(tkt_template.id)
          end

          context 'when invalid workspace_id is passed' do
            it 'returns forbidden' do
              get(:index, controller_params({ workspace_id: Faker::Number.number(digits: 5) }))
              expect(response).to have_http_status(:forbidden)
            end
          end
        end
      end
    end

    it("all ticket templates with max count difference") do
      begin
        (@account.ticket_templates.destroy_all
        group = create_group(@account)
        tkt_template = create_tkt_template_with_visibility_groups([group.id])
        template_ids = []
        5.times { (template_ids << create_tkt_template_with_visibility_all.id) }
        get(:index, controller_params({}))
        assert_response(200)
        result = parse_response(response.body).symbolize_keys
        expect((result[:ticket_templates].count < result[:meta]["max_template_count"])).to(be_truthy))
      ensure
        (group.destroy
        tkt_template.destroy)
      end
    end
    it("all ticket templates with special characters") do
      begin
        (options = { :name => ("#{Faker::Name.name} & test") }
        tkt_template = create_tkt_template_with_visibility_all(:options => options)
        get(:index, controller_params({}))
        assert_response(200)
        result = parse_response(response.body)
        response_template = result["ticket_templates"].detect { |t| (t["id"] == tkt_template.id) }
        assert_includes(response_template["name"], options[:name]))
      ensure
        tkt_template.destroy
      end
    end
    it("show ticket template with invalid id") do
      get(:show, controller_params(:id => 999999))
      assert_response(404)
    end
    it("show ticket template without visibility") do
      tkt_template = create_tkt_template_with_visibility_groups([@account.groups.last.id])
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(add_test_agent.single_access_token, "X")
      get(:show, controller_params(:id => tkt_template.id))
      assert_response(403)
    end
    it("show ticket template with default and custom fields") do
      begin
        (create_fields
        options = get_params
        @tkt_template = create_tkt_template(ActionController::Parameters.new(options))
        get(:show, controller_params(:id => @tkt_template.id))
        assert_response(200)
        compare_response(parse_response(response.body).deep_symbolize_keys[:ticket_template], options))
      ensure
        (@custom_num_field.destroy
        @dropdown_tkt_field.destroy
        @ms_tkt_field.destroy
        @dependent_tkt_field.destroy
        @tkt_template.destroy)
      end
    end
    it("show ticket templates with special characters") do
      begin
        (options = { :name => ("#{Faker::Name.name} & test") }
        tkt_template = create_tkt_template_with_visibility_all(:options => options)
        get(:show, controller_params(:id => tkt_template.id))
        assert_response(200)
        result = parse_response(response.body)
        assert_includes(result["ticket_template"]["name"], options[:name]))
      ensure
        tkt_template.destroy
      end
    end
    it('show ticket templates with CI ids when itam_powered_from_device42 is enabled') do
      begin
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        options = { name: "#{Faker::Name.name} & test" }
        tkt_template = create_tkt_template_with_visibility_all(options: options)
        tkt_template.device42_cmdb_requests_attributes = ({asset_ids: '11', device_ids: '22', businessapp_ids: '33', resource_ids: '44'})
        tkt_template.save!
        get(:show, controller_params(id: tkt_template.id))
        assert_response(200)
        body = JSON.parse(response.body)
        data = body.dig('ticket_template', 'template_data')
        expect(data['asset_ids']).to include(11)
        expect(data['device_ids']).to include(22)
        expect(data['businessapp_ids']).to include(33)
        expect(data['resource_ids']).to include(44)
      ensure
        tkt_template.destroy
      end
    end
    it("index with workspace") do
      begin
        (name = "Workspace &amp; Ticket Template"
        template = setup_workspace_for_template(:name => name)
        get(:index, controller_params)
        assert_response(200)
        index_response = JSON.parse(response.body)["ticket_templates"]
        expect(primary_workspace.display_id).to(eq(index_response.first["workspace_id"]))
        expect(CGI.unescapeHTML(template.name)).to(eq(index_response.first["name"])))
      ensure
        (template&.destroy
        )
      end
    end
    it("index with workspace single mode") do
      begin
        (allow(Workspace).to(receive(:multi_workspace_mode?).and_return(false))
        template = setup_workspace_for_template(:name => "Workspace Ticket Template")
        get(:index, controller_params)
        assert_response(200)
        index_response = JSON.parse(response.body)["ticket_templates"]
        index_response.each { |item| expect(item.key?("workspace_id")).to(eq(true)) })
      ensure

        template&.destroy

      end
    end
    private
    def setup_workspace_for_template(options = {})
      @account.ticket_templates.destroy_all

      add_agent_to_workspace(@agent, :privilege_list => (["manage_tickets"]))
      create_tkt_template_with_visibility_all(:options => ({ :name => options[:name], :workspace_id => primary_workspace.display_id }))
    end
    def create_fields
      create_cmdb_request_items
      @department = @account.departments.last
      @custom_num_field = create_custom_field(Faker::Lorem.word, "number")
      @dropdown_tkt_field = create_custom_field_dropdown("tpl_dd_#{SecureRandom.hex(4)}", ['choice 1', 'choice 2', 'choice 3'])
      @ms_tkt_field = create_multiselect_dropdown_field
      @field_choices = @ms_tkt_field.picklist_values
      @dependent_fields = ["test_custom_country", "test_custom_state", "test_custom_city"]
      @dependent_tkt_field = create_dependent_custom_field(@dependent_fields)
    end
    def create_cmdb_request_items
      @item1, @item2 = @account.config_items.first, @account.config_items.last
      @item_ids = [@item1.id, @item2.id]
    end
    def compare_response(result, options)
      compare_id_and_name(result)
      compare_default_fields(options[:template_data], result[:template_data])
      compare_agent_group_department(options[:template_data], result[:template_data])
      compare_default_category(options[:template_data], result[:template_data])
      compare_associations(options, options[:template_data], result[:template_data])
      compare_custom_fields(options[:template_data], result[:template_data][:custom_fields])
    end
    def create_ticket_template_with_lookup_location_field(cmdb_location)
      @lf = create_lookup_field(nil, LookupFields::Constants::DATA_SOURCES[0][0].to_s)
      @lf_field_empty = create_lookup_field(nil, LookupFields::Constants::DATA_SOURCES[0][0].to_s)
      @tkt_template = create_tkt_template(ActionController::Parameters.new(get_params(:template_data => ({ :"#{@lf.name}" => cmdb_location.id.to_s }))))
    end
    def compare_lookup_location_field(cmdb_location, result)
      lookup_field_data = result[:template_data][:custom_fields][@lf.field_display_name.to_sym]
      assert_equal(lookup_field_data[:id], cmdb_location.id)
      assert_equal(lookup_field_data[:name], cmdb_location.name)
    end
    def compare_id_and_name(result)
      assert_equal(@tkt_template.id, result[:id])
      assert_equal(@tkt_template.name, result[:name])
    end
    def compare_default_fields(params, result)
      assert_equal(params[:subject], result[:subject])
      assert_equal(params[:source], result[:source])
      assert_equal(params[:status], result[:status])
      assert_equal(params[:urgency], result[:urgency])
      assert_equal(params[:impact], result[:impact])
      assert_equal(params[:priority], result[:priority])
    end
    def compare_agent_group_department(params, result)
      assert_equal(params[:responder_id], result[:responder_id])
      assert_equal(params[:group_id], result[:group_id])
      assert_equal(params[:department_id], result[:department_id])
      assert_equal(@department.name, result[:department_name])
    end
    def compare_default_category(params, result)
      assert_equal(params[:category], result[:category])
      assert_equal(params[:sub_category], result[:sub_category])
      assert_equal(params[:item_category], result[:item_category])
    end
    def compare_associations(options, params, result)
      compare_tags(params, result)
      compare_attachments(options, result)
      compare_assets(options, result)
    end
    def compare_tags(params, result)
      assert_equal(params[:tags].split(","), result[:tags])
    end
    def compare_attachments(options, result)
      assert_equal(Array, result[:attachments].class)
      assert_equal(options[:attachments].size, result[:attachments].size)
      assert_equal(@tkt_template.attachments.first.id, result[:attachments].first[:id])
      assert_equal([], result[:cloud_files])
    end
    def compare_assets(options, result)
      assert_equal(Array, result[:assets].class)
      assert_equal(options[:cmdb_requests_attributes][:item_ids].size, result[:assets].size)
      expect(result[:assets].map { |h| h[:id] }).to match_array([@item1.display_id, @item2.display_id])
      expect(result[:assets].map { |h| h[:user] }).to match_array([{ id: @item1.user&.id, name: @item1.user&.name }, { id: @item2.user&.id, name: @item2.user&.name }])
    end
    def compare_custom_fields(params, result)
      assert_equal(params["#{@dropdown_tkt_field.name}".to_sym], result[@dropdown_tkt_field.field_display_name.to_sym])
      assert_equal(params["#{@custom_num_field.name}".to_sym].to_s, result[@custom_num_field.field_display_name.to_sym])
      assert_equal(@field_choices.pluck(:value), result[@ms_tkt_field.field_display_name.to_sym])
      compare_dependent_fields(params, result)
    end
    def compare_dependent_fields(params, result)
      assert_equal(params["#{@dependent_fields[0]}_#{@account.id}".to_sym], result[:test_custom_country])
      assert_equal(params["#{@dependent_fields[1]}_#{@account.id}".to_sym], result[:test_custom_state])
      assert_equal(params["#{@dependent_fields[2]}_#{@account.id}".to_sym], result[:test_custom_city])
    end
    def get_params(options = {})
      { :name => "Testing Ticket Template", :account_id => @account.id, :accessible_attributes => ({ :access_type => Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] }), :template_data => ((options[:template_data] or default_template_data)), :attachments => ([{ :resource => fixture_file_upload("/attachment.txt", "text/plain", :binary) }]), :cmdb_requests_attributes => ({ :item_ids => (@item_ids) }) }
    end
    def default_template_data
      { :subject => "Testing Ticket Template - 1", :source => TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone], :status => (Ticket::TicketField::TicketStatus::RESOLVED), :urgency => TicketConstants::URGENCY_KEYS_BY_TOKEN[:medium], :impact => TicketConstants::IMPACT_KEYS_BY_TOKEN[:high], :priority => TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent], :responder_id => @account.agents.last.user_id, :group_id => @account.groups.last.id, :department_id => @department.id, :category => "Hardware", :sub_category => "Computer", :item_category => "Mac", :tags => "tag1,tag2", :"#{@custom_num_field.name}" => 9223372036854775807, :"#{@dropdown_tkt_field.name}" => "choice 2", :"#{@ms_tkt_field.name}" => @field_choices.pluck(:display_id).join(","), :"#{@dependent_fields[0]}_#{@account.id}" => "Australia", :"#{@dependent_fields[1]}_#{@account.id}" => "New South Wales", :"#{@dependent_fields[2]}_#{@account.id}" => "Sydney" }
    end
  end
end
