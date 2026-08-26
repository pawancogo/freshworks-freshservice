require_relative '../../spec_helper'

module Ticket
  RSpec.describe TicketFiltersController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::TicketFiltersTestHelper)
    include(::Ticket::TicketFieldsTestHelper)
    include(::DepartmentsTestHelper)
    include ::WorkspaceHelper
    include GroupHelper
    include ClientHelper
    include Itil::RequesterGroupHelper
    include ControllerTestHelper

    # TicketFilterQueryHash reads query['condition']; blueprint passes stored data_hash without
    # indifferent access. Stringify rows so default get_ticket_filter_params (symbol keys) does not 500 on show.
    def create_ticket_filter(options = {})
      raw_query_hash = options[:query_hash] || get_ticket_filter_params[:query_hash]
      data_hash = Array(raw_query_hash).map do |row|
        h = row.respond_to?(:to_unsafe_h) ? row.to_unsafe_h : row
        h.stringify_keys
      end
      super(options.merge(query_hash: data_hash))
    end

    # TicketFilterQueryHashValidation matches condition against ApiTicketHelper.display_name(field.name);
    # get_ticket_lookup_filter_params uses name.split(account_id) which may not match.
    def ticket_lookup_filter_create_params(lookup_field)
      get_ticket_lookup_filter_params(lookup_field).tap do |params|
        params[:query_hash][0][:condition] = ::Ticket::ApiTicketHelper.display_name(lookup_field.name)
      end
    end

    before { setup }
    def get_user_without_manage_tickets_privilege
      role = create_role(:name => Faker::Name.name, :privilege_list => (["publish_solution", "delete_solution"]), :modules_scope => ({ "solutions_scope" => "15" }))
      add_agent(@account, :name => Faker::Name.name, :active => 1, :role_ids => ([role.id]))
    end
    it("get list of all ticket filter views") do
      get(:index, controller_params({}))
      assert_response(200)
      result = parse_response(response.body).deep_symbolize_keys
      all_db_filter_names = get_db_ticket_filter_names(@agent)
      all_response_filter_names = result[:ticket_filters].map { |filter| filter[:name] }
      expect((all_response_filter_names - all_db_filter_names)).to(be_empty)
      expect(result[:meta].class).to(eq(Hash))
      expect(result[:meta].keys).to(eq([:editable_filter_ids]))
    end
    it("get list of all ticket filter views esm") do
      begin
        get(:index, controller_params({}))
        assert_response(200)
        result = parse_response(response.body).deep_symbolize_keys
        all_db_filter_names = get_db_ticket_filter_names(@agent)
        all_response_filter_names = result[:ticket_filters].map { |filter| filter[:name] }
        expect((all_response_filter_names - all_db_filter_names)).to(be_empty)
        expect(result[:meta].class).to(eq(Hash))
        expect(result[:meta].keys).to(eq([:editable_filter_ids]))
      end
    end
    it("get list of all ticket filter with logged in by manage tickets privilege user") do
      role = create_role(:name => Faker::Name.name, :privilege_list => (["manage_tickets"]), :modules_scope => ({ "tickets_scope" => "0" }))
      user = add_agent(@account, :name => Faker::Name.name, :active => 1, :role_ids => ([role.id]))
      filter = create_ticket_filter(:user_id => user.id)
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, "X")
      get(:index, controller_params({}))
      assert_response(200)
      result = parse_response(response.body).deep_symbolize_keys
      all_db_filter_names = get_db_ticket_filter_names(user)
      all_response_filter_names = result[:ticket_filters].map { |filter| filter[:name] }
      expect((all_response_filter_names - all_db_filter_names)).to(be_empty)
      expect(result[:meta].class).to(eq(Hash))
      expect(result[:meta][:editable_filter_ids].class).to(eq(Array))
      expect(result[:meta].keys).to(eq([:editable_filter_ids]))
    end
    it("show filter with invalid filter id") do
      get(:show, controller_params(:id => 999999))
      assert_response(404)
    end
    it("show filter without filter visibility") do
      filter = create_ticket_filter
      user = add_test_agent
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, "X")
      get(:show, controller_params(:id => filter.id))
      assert_response(403)
    end
    it("show filter with filter visibility") do
      filter = create_ticket_filter
      get(:show, controller_params(:id => filter.id))
      assert_response(200)
      match_json(ticket_filter_pattern(filter))
    end

    it('show advanced filter') do
      filter = create_advanced_ticket_filter
      get(:show, controller_params(id: filter.id))
      assert_response(200)
    ensure
    end

    it("show filter with default filter id") do
      id = "all_tickets"
      get(:show, controller_params(:id => id))
      assert_response(200)
      result = parse_response(response.body).deep_symbolize_keys
      result = result[:ticket_filter]
      expect(result[:id]).to(eq(id))
      expect(result[:name]).to(eq("All Tickets"))
      expect(result[:default]).to(eq(true))
      expect(result.key?(:hidden)).to(eq(false))
      expect(result[:query_hash].first.values).to(eq(Helpdesk::Filters::CustomTicketFilter::DEFAULT_FILTERS[id].last.values))
      expect(result[:order_by]).to(eq("created_at"))
      expect(result[:order_type]).to(eq("desc"))
    end
    ::Ticket::TicketsFilter::MY_DASHBOARD_HIDDEN_FILTERS.each do |id|
      define_method("test_show_filter_with_default_hidden_filter_id_#{id}") do
        get(:show, controller_params(:id => id))
        assert_response(200)
        result = parse_response(response.body).deep_symbolize_keys
        result = result[:ticket_filter]
        expect(result[:id]).to(eq(id))
        expect(result[:name]).to(eq(I18n.t("helpdesk.tickets.views.#{id}")))
        expect(result[:default]).to(eq(true))
        expect(result[:hidden]).to(eq(true))
        expect(result[:order_by]).to(eq("created_at"))
        expect(result[:order_type]).to(eq("desc"))
        expect(result[:query_hash]).to(eq(get_expected_result(id)))
      end
    end
    describe 'workspace condition for on_hold and monitored_by filters' do
      %w[on_hold monitored_by].each do |filter_id|
        it "verifies filter #{filter_id} workspace condition is applied when multi-workspace mode is enabled" do
          allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
          get(:show, controller_params(id: filter_id))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          query_conditions = parsed_response.dig('ticket_filter', 'query_hash')
          workspace_clause = query_conditions.find { |c| c['condition'] == 'workspace_id' }&.symbolize_keys
          expect(workspace_clause).to eq(
            condition: 'workspace_id',
            operator: 'is',
            value: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s,
            type: 'default'
          )
        end

        it "verifies filter #{filter_id} workspace condition is NOT applied when multi-workspace mode is disabled" do
          allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
          get(:show, controller_params(id: filter_id))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          query_conditions = parsed_response.dig('ticket_filter', 'query_hash')
          workspace_clause = query_conditions.find { |c| c['condition'] == 'workspace_id' }
          expect(workspace_clause).to be_nil
        end
      end
    end
    it("show default custom filter") do
      filter = @account.ticket_filters.find_by(:name => "My Open and Pending Tickets")
      get(:show, controller_params(:id => filter.id))
      assert_response(200)
      result = parse_response(response.body).deep_symbolize_keys
      result = result[:ticket_filter]
      expect(result[:id]).to(eq(filter.id))
      expect(result[:name]).to(eq(filter.name))
      expected_result = filter.data[:data_hash].select do |q|
        unless Ticket::TicketFilterConstants.excluded_conditions.include?(q["condition"]) then
          q["type"] = "default"
          q["value"] = q["value"].is_a?(String) ? (q["value"].split(",")) : ([q["value"]])
        end
      end
      expect(result[:query_hash]).to(eq(expected_result.map(&:symbolize_keys)))
    end
    it("show filter and if filter got created via legacy with comma separated value") do
      begin
        (tkt_dropdown_field = create_custom_field_dropdown("fssampletest", ["Chennai, Tamil Nadu", "Indore, Madhya Pradesh", "Bangalore, Karnataka"])
        params = get_ticket_filter_params
        params[:query_hash] = [{ :condition => ("flexifields.#{tkt_dropdown_field.flexifield_def_entry.flexifield_name}"), :operator => "is_in", :ff_name => "fssampletest_1", :value => "Chennai$$$ Tamil Nadu,Bangalore$$$ Karnataka" }, { :condition => "helpdesk_tags.name", :operator => "is_in", :value => "Chennai$$$Tamil Nadu,Bangalore$$$Karnataka", :ff_name => "default" }]
        filter = create_ticket_filter(ActionController::Parameters.new(params))
        get(:show, controller_params(:id => filter.id))
        assert_response(200)
        result = parse_response(response.body).deep_symbolize_keys
        result = result[:ticket_filter]
        expect(result[:id]).to(eq(filter.id))
        expected_result = [{ :condition => "fssampletest", :operator => "is_in", :value => (["Chennai, Tamil Nadu", "Bangalore, Karnataka"]), :type => "custom_field" }, { :condition => "tags", :operator => "is_in", :value => (["Chennai,Tamil Nadu", "Bangalore,Karnataka"]), :type => "default" }]
        expect(result[:query_hash]).to(eq(expected_result)))
      ensure
        tkt_dropdown_field.destroy
      end
    end
    it("ticket filter if flexifield name missing in any case") do
      begin
        uniq = SecureRandom.hex(4)
        tkt_dropdown_field = create_custom_field_dropdown("flt_dd_ffname_#{uniq}", %w[choice1 choice2 choice3])
        field_name = ::Ticket::ApiTicketHelper.display_name(tkt_dropdown_field.name)
        params = get_ticket_filter_params
        params[:query_hash] = [{ :condition => ("#{field_name}"), :operator => "is_in", :type => "custom_field", :value => (["choice1", "choice2"]) }]
        post(:create, construct_params(params))
        assert_response(201)
        filter = Helpdesk::Filters::CustomTicketFilter.where(:account_id => @account.id).last
        filter.data[:data_hash].first.delete(:ff_name)
        filter.update_columns(data: filter.data)
        original_wrapper = controller.class._wrapper_options
        controller.class.wrap_parameters false
        get(:show, controller_params(id: filter.id))
        controller.class._wrapper_options = original_wrapper
        match_json(ticket_filter_pattern(filter.reload))
      ensure
        tkt_dropdown_field.destroy
      end
    end

    it 'Check whether custom field is removed from the filter when the field is destroyed' do
      Account.current.ticket_fields_only.all_custom_fields.destroy_all
      allow_any_instance_of(Account).to receive(:mee_tfs_custom_fields?).and_return(true)
      allow(Config).to receive(:ml_tfs).and_return(
        double(
          config: {
            threshold: 'high',
            enabled: true
          },
          save: true # Stub the save method to avoid errors
        )
      )
      uniq = SecureRandom.hex(4)
      checkbox_field = create_custom_field("flt_rm_cb_#{uniq}", 'checkbox')
      date_field = create_custom_field("flt_rm_dt_#{uniq}", 'date')
      global_dropdown_field = create_global_custom_field_dropdown("flt_rm_gl_#{uniq}", ['Get Smart', 'Pursuit of Happiness', 'Armaggedon'], false)
      checkbox_field_column_name = "flexifields.#{checkbox_field.reload.column_name}"
      checkbox_field_name = ::Ticket::ApiTicketHelper.display_name(checkbox_field.name)
      date_field_column_name = "flexifields.#{date_field.reload.column_name}"
      date_field_name = ::Ticket::ApiTicketHelper.display_name(date_field.name)
      global_dropdown_field_column_name = "helpdesk_ticket_additional_data.#{global_dropdown_field.reload.prefered_ff_col}"
      global_dropdown_field_name = ::Ticket::ApiTicketHelper.display_name(global_dropdown_field.name)
      number_field = create_custom_field("flt_rm_num_#{uniq}", 'number')
      query_hash = [{ 'condition' => checkbox_field_column_name, 'operator' => 'is', 'value' => false, 'ff_name' => checkbox_field.name }, { 'condition' => date_field_column_name, 'operator' => 'is_greater_than', 'value' => 'tomorrow', 'ff_name' => date_field.name }, { 'condition' => global_dropdown_field_column_name, 'operator' => 'is', 'value' => 'Armaggedon', 'ff_name' => global_dropdown_field.name }]
      filter = create_ticket_filter({query_hash: query_hash, visibility: 1})
      get :show, controller_params(id: filter.id)
      resp = JSON.parse(response.body)
      expect(resp['ticket_filter']['query_hash'].detect { |field| field['condition'] == checkbox_field_name }).to be_present
      expect(resp['ticket_filter']['query_hash'].detect { |field| field['condition'] == date_field_name }).to be_present
      expect(resp['ticket_filter']['query_hash'].detect { |field| field['condition'] == global_dropdown_field_name }).to be_present
      checkbox_field.update(deleted: true)
      date_field.update(deleted: true)
      global_dropdown_field.update(deleted: true)
      number_field.update(deleted: true)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Ticket::UpdateTicketFieldValuesSidekiq, {custom_field_ids: [checkbox_field.id, date_field.id, global_dropdown_field.id, number_field.id], workspace_id: Workspace.current.try(:display_id) })
      end
      get :show, controller_params(id: filter.id)
      resp = JSON.parse(response.body)
      expect(resp['ticket_filter']['query_hash'].detect { |field| field['condition'] == checkbox_field_name }).not_to be_present
      expect(resp['ticket_filter']['query_hash'].detect { |field| field['condition'] == date_field_name }).not_to be_present
      expect(resp['ticket_filter']['query_hash'].detect { |field| field['condition'] == global_dropdown_field_name }).not_to be_present
    end

    it("ticket filter for backward compatibility hacks") do
      begin
        custom_status_nested_field = create_dependent_custom_field('status')
        id = "new_and_my_open"
        get(:show, controller_params(id: id))
        assert_response(200)
        result = parse_response(response.body).deep_symbolize_keys[:ticket_filter]
        expect(result[:id]).to(eq(id))
        expect(result[:default]).to(be_truthy)
        expect(result[:query_hash]).to(eq(get_expected_result(id)))
        status_hash = result[:query_hash].detect { |hsh| (hsh[:condition] == "status") }
        expect(status_hash[:operator]).to(eq("is_in"))
        expect(status_hash[:value]).to(be_instance_of(Array))
      ensure
        custom_status_nested_field.destroy
      end
    end
    it("ticket filter for backward compatibility hacks with category") do
      begin
        custom_status_nested_field = create_dependent_custom_field('status')
        query_hash = get_ticket_filter_params[:query_hash]
        query_hash.push(:condition => "status", :operator => "is_in", :type => "default", :value => ([Helpdesk::TicketStatus::OPEN]))
        query_hash.push(:condition => "category", :operator => "is_in", :ff_name => "category", :value => "Hardware")
        filter = create_ticket_filter(:query_hash => query_hash.as_json)
        get(:show, controller_params(id: filter.id))
        assert_response(200)
        result = parse_response(response.body).deep_symbolize_keys[:ticket_filter]
        expect(result[:id]).to(eq(filter.id))
        expect(result[:default]).to be_falsey
        compare_backward_compatibility_result(result)
      ensure
        custom_status_nested_field.destroy
      end
    end
    it("create filter without params") do
      post(:create, construct_params({}))
      assert_response(400)
      match_json([bad_request_error_pattern(:name, :missing_field), bad_request_error_pattern(:order_by, :missing_field), bad_request_error_pattern(:order_type, :missing_field), bad_request_error_pattern(:visibility, :missing_field)])
    end
    it("create filter with any random params") do
      params = { :test1 => "sample1", :test2 => "sample2" }
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:test1, :invalid_field, :message => "Unexpected/invalid field in request"), bad_request_error_pattern(:test2, :invalid_field, :message => "Unexpected/invalid field in request")])
    end
    it("create filter with unsupported ticket fields") do
      params = { :subject => "sample ticket", :display_id => 1 }
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:subject, :invalid_field, :message => "Unexpected/invalid field in request"), bad_request_error_pattern(:display_id, :invalid_field, :message => "Unexpected/invalid field in request")])
    end
    it("create filter with invalid data type") do
      params = { :name => 12345, :query_hash => "condition: responder_id, operator: is_in, type: default, value: '1,2,3'", :order_by => (["created_at"]), :order_type => 1, :visibility => ([1, 2, 3]), :group_id => -2 }
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:name, :datatype_mismatch, expected_data_type: (String), given_data_type: (Integer), prepend_msg: :input_received), bad_request_error_pattern(:query_hash, :datatype_mismatch, expected_data_type: (Array), given_data_type: (String), prepend_msg: :input_received), bad_request_error_pattern(:order_by, :datatype_mismatch, expected_data_type: (String), given_data_type: (Array), prepend_msg: :input_received), bad_request_error_pattern(:order_type, "It should be one of these values: 'asc,desc,ASC,DESC'"), bad_request_error_pattern(:visibility, :datatype_mismatch, expected_data_type: 'Positive Integer', given_data_type: (Array), prepend_msg: :input_received), bad_request_error_pattern(:group_id, :datatype_mismatch, expected_data_type: 'Positive Integer', code: :invalid_value)])
    end
    it("create filter with extra query hash fields") do
      params = get_ticket_filter_params
      (params[:query_hash] << { :condition => "ticket_type", :operator => "is_in", :type => "default", :value => "Incident", :label => "default", :name => "default" })
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("query_hash[#{3}]", nil, append_msg: 'value: The value provided is of type String.It should be of type Array', code: :invalid_value)])
    end
    it("create filter without query hash condition") do
      params = get_ticket_filter_params
      (params[:query_hash] << { :operator => "is_in", :type => "default", :value => (["1", "2"]) })
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("query_hash[#{3}]", nil, :append_msg => "condition: This field cannot be empty", :code => :invalid_value)])
    end
    it("create filter without query hash operator") do
      params = get_ticket_filter_params
      (params[:query_hash] << { :condition => "responder_id", :type => "default", :value => (["1", "2"]) })
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("query_hash[#{3}]", nil, :append_msg => "operator: This field cannot be empty", :code => :invalid_value)])
    end
    it("create filter without query hash value") do
      params = get_ticket_filter_params
      (params[:query_hash] << { :condition => "responder_id", :operator => "is_in", :type => "default" })
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("query_hash[#{3}]", nil, :append_msg => "value: This field cannot be empty", :code => :invalid_value)])
    end
    it("create filter with invalid query hash condition") do
      params = get_ticket_filter_params
      (params[:query_hash] << { :condition => "subject", :operator => "is_in", :type => "default", :value => (["1", "2"]) })
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("query_hash[#{3}]", nil, :append_msg => "condition: is invalid", :code => :invalid_value)])
    end
    it("create filter with invalid query hash operator") do
      params = get_ticket_filter_params
      (params[:query_hash] << { :condition => "responder_id", :operator => "equal_to", :type => "default", :value => (["1", "2"]) })
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("query_hash[#{3}]", nil, :append_msg => ("operator: It should be one of these values: '#{Ticket::TicketFilterConstants.all_operators.join(",")}'"), :code => :invalid_value)])
    end
    it("create filter with invalid query hash type") do
      params = get_ticket_filter_params
      (params[:query_hash] << { :condition => "responder_id", :operator => "is_in", :type => "default & custom", :value => (["1", "2"]) })
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("query_hash[#{3}]", nil, :append_msg => ("type: It should be one of these values: '#{Ticket::TicketFilterConstants.query_type_options.join(",")}'"), :code => :invalid_value)])
    end
    it("create filter with visibility only me but passing group id also") do
      params = get_ticket_filter_params
      params[:group_id] = @account.groups.last.id
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:group_id, nil, :append_msg => "must be blank", :code => :invalid_value)])
    end
    it("create filter with visibility group agents and invalid group id") do
      params = get_ticket_filter_params
      params[:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents]
      params[:group_id] = 99999999
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:group_id, nil, :append_msg => I18n.t("cmdb.contract.invalid_group_id"), :code => :invalid_value)])
    end
    it("create filter with visibility group agents without group id") do
      params = get_ticket_filter_params
      params[:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents]
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:group_id, :missing_field)])
    end
    it("create filter with invalid visibility and order by and order type") do
      visibility_list = Admin::UserAccess::VISIBILITY_NAMES_BY_KEY.keys.join(",")
      order_type_list = ::Ticket::ApiTicketConstants::ORDER_TYPE.join(",")
      params = get_ticket_filter_params
      params[:visibility] = 4
      params[:order_by] = "modified_at"
      params[:order_type] = "front"
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern('order_type', nil, append_msg: "It should be one of these values: 'asc,desc,ASC,DESC'", code: :invalid_value), bad_request_error_pattern(:order_by, nil, append_msg: 'invalid_order_by', code: :invalid_value)])
    end
    it("create ticket filter without manage tickets privilege") do
      params = get_ticket_filter_params
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(get_user_without_manage_tickets_privilege.single_access_token, "X")
      post(:create, construct_params(params))
      assert_response(403)
    end
    it("create ticket filter") do
      params = get_ticket_filter_params
      post(:create, construct_params(params))
      assert_response(201)
      match_json(ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(:account_id => @account.id).last))
    end

    it 'create ticket filter for published incidents on status page' do
      @account.features.status_page.create
      params = get_ticket_filter_params
      params[:workspace_id] = Workspace.primary_workspace_display_id
      params[:query_hash] << { condition: 'status_page_incident_id', operator: 'is_provided', type: 'default', value: 'is_provided' }
      post :create, params: construct_params(params)[:params]
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      ticket_filter_response_pattern = ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)
      match_json(ticket_filter_response_pattern)
      @account.features.status_page.destroy
    end

    it 'create ticket filter for not published incidents on status page' do
      @account.features.status_page.create
      params = get_ticket_filter_params
      params[:workspace_id] = Workspace.primary_workspace_display_id
      params[:query_hash] << { condition: 'status_page_incident_id', operator: 'is_not_provided', type: 'default', value: 'is_not_provided' }
      post :create, params: construct_params(params)[:params]
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      ticket_filter_response_pattern = ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)
      match_json(ticket_filter_response_pattern)
      @account.features.status_page.destroy
    end

    context 'when post incident report filter is present' do
      it 'create ticket filter to get tickets with pir' do
        params = get_ticket_filter_params
        params[:workspace_id] = Workspace.primary_workspace_display_id
        params[:query_hash] << { condition: 'post_incident_report', operator: 'is_provided', type: 'default', value: 'is_provided' }
        post :create, params: construct_params(params)[:params]
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        ticket_filter_response_pattern = ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)
        match_json(ticket_filter_response_pattern)
      end

      it 'create ticket filter to get tickets without pir' do
        params = get_ticket_filter_params
        params[:workspace_id] = Workspace.primary_workspace_display_id
        params[:query_hash] << { condition: 'post_incident_report', operator: 'is_not_provided', type: 'default', value: 'is_not_provided' }
        post :create, params: construct_params(params)[:params]
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        ticket_filter_response_pattern = ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)
        match_json(ticket_filter_response_pattern)
      end
    end

    context 'client/workspace multi select filter' do
      before do
        Account.current.enable_msp_ws_multi_select!
      end

      after do
        Account.current.clear_msp_ws_multi_select!
      end

      let(:workspaces) { Array.new(3) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) } }
      let(:workspace_filter_value) { workspaces.map { |ws| { id: ws.display_id.to_s } } }

      shared_examples 'basic filters' do
        context 'when filter is applied in basic filter' do
          let(:basic_filter_params) do
            get_ticket_filter_params.tap do |params|
              params[:query_hash] = params[:query_hash].map(&:stringify_keys)
              params[:query_hash] << { 'condition' => 'workspace_id', 'operator' => 'is_in', 'type' => 'default', 'value' => workspace_filter_value }
              params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
            end
          end

          context '#create' do
            it 'should create ticket filter', testID: %w(61764675 61764679) do
              post :create, params: construct_params(basic_filter_params)[:params]
              expect(response).to have_http_status(:created)
              ticket_filter_response_pattern = ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)
              match_json(ticket_filter_response_pattern)
            end

            context 'when workspace_id limit exceeds' do
              before do
                stub_const('Ticket::TicketFilterQueryHashValidation::MAX_USER_NEW_LIMIT', 2)
              end

              it 'should throw error' do
                post :create, params: construct_params(basic_filter_params)[:params]
                expect(response).to have_http_status(:bad_request)
                match_json([bad_request_error_pattern('query_hash[3]', nil, append_msg: "value: It should only contain elements that have maximum of #{Ticket::TicketFilterQueryHashValidation::MAX_USER_NEW_LIMIT} key/value pairs", code: :invalid_value)])
              end
            end
          end

          context '#update' do
            context 'when user updates the filter' do
              let(:filter) { create_ticket_filter({ query_hash: basic_filter_params[:query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }) }
              let(:params) { { id: filter.id, name: ("#{filter.name} - #{Time.zone.now} Updated"), query_hash: basic_filter_params[:query_hash].reject { |h| h['condition'] == 'deleted' || h['condition'] == 'spam' }, order_by: filter.data[:wf_order], order_type: filter.data[:wf_order_type], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }

              it 'should update the ticket filter', testID: %w(61764685 61764686) do
                put(:update, construct_params(params))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket_filter']['name']).to eq(params[:name])
              end
            end

            context 'when user updates the filter with visibility' do
              let(:filter) { create_ticket_filter({ query_hash: basic_filter_params[:query_hash], visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }) }
              let(:params) { { id: filter.id, visibility: visibility, order_by: filter.data[:wf_order], order_type: filter.data[:wf_order_type], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }

              context 'when visibility is set to only me' do
                context 'when visibility is updated from all agents to only me' do
                  let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }

                  it 'should update the ticket filter' do
                    put(:update, construct_params(params))
                    expect(response).to have_http_status(:ok)
                    expect(parsed_response['ticket_filter']['visibility']).to eq(visibility)
                  end
                end

                context 'when visibility is updated from multi workspace agent to only me' do
                  let(:create_basic_filter_params) do
                    get_ticket_filter_params.tap do |params|
                      params[:query_hash] = params[:query_hash].map(&:stringify_keys)
                      params[:query_hash] << { 'condition' => 'workspace_id', 'operator' => 'is_in', 'type' => 'default', 'value' => workspaces.map(&:display_id).join(',') }
                      params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                    end
                  end

                  let(:update_basic_filter_params) do
                    get_ticket_filter_params.tap do |params|
                      params[:query_hash] = params[:query_hash].map(&:stringify_keys)
                      params[:query_hash] << { 'condition' => 'workspace_id', 'operator' => 'is_in', 'type' => 'default', 'value' => workspace_filter_value }
                      params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                    end
                  end

                  let(:filter) { create_ticket_filter({ query_hash: create_basic_filter_params[:query_hash], visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }) }
                  let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }
                  let(:params) { { id: filter.id, visibility: visibility, order_by: filter.data[:wf_order], order_type: filter.data[:wf_order_type], query_hash: update_basic_filter_params[:query_hash].reject { |h| h['condition'] == 'deleted' || h['condition'] == 'spam' }, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }

                  it 'should update the ticket filter' do
                    put(:update, construct_params(params))
                    expect(response).to have_http_status(:ok)
                    expect(parsed_response['ticket_filter']['visibility']).to eq(visibility)
                  end
                end
              end

              context 'when visibility is set to group_agents' do
                let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents] }
                before do
                  params[:group_id] = create_group_with_agents(@account, { agent_list: [@agent.id] }).id
                end

                it 'should update the ticket filter' do
                  put(:update, construct_params(params))
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['ticket_filter']['visibility']).to eq(visibility)
                  expect(parsed_response['ticket_filter']['group_id']).to eq(params[:group_id])
                end
              end

              context 'when visibility is set to all_agents' do
                let(:filter) { create_ticket_filter({ query_hash: basic_filter_params[:query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
                let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] }

                it 'should update the ticket filter' do
                  put(:update, construct_params(params))
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['ticket_filter']['visibility']).to eq(visibility)
                end
              end

              context 'when visibility is set to multi_workspace_agents' do
                let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents] }
                let(:params) { { id: filter.id, visibility: visibility, order_by: filter.data[:wf_order], order_type: filter.data[:wf_order_type], query_hash: basic_filter_params[:query_hash].reject { |h| h['condition'] == 'deleted' || h['condition'] == 'spam' }, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }

                it 'should update the ticket filter' do
                  put(:update, construct_params(params))
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['ticket_filter']['visibility']).to eq(visibility)
                end
              end
            end
          end

          context '#show' do
            let(:workspace_filter_value) { workspaces.map(&:display_id).join(',') }

            let(:filter) { create_ticket_filter({ query_hash: basic_filter_params[:query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, visibility: visibility }) }

            context 'when visibility is all_agents' do
              let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] }

              it 'shows filter to logged in user' do
                get :show, controller_params( { id: filter.id } )
                expect(response).to have_http_status(:ok)
              end
            end

            context 'when visibility is group_agents' do
              let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents] }

              context 'when logged in user is in the group' do
                let(:filter) { create_ticket_filter({ query_hash: basic_filter_params[:query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, visibility: visibility, group_id: create_group_with_agents(@account, { agent_list: [@agent.id] }).id }) }

                it 'shows filter' do
                  get :show, controller_params( { id: filter.id } )
                  expect(response).to have_http_status(:ok)
                end
              end

              context 'when logged in user is not in the group' do
                let(:filter) { create_ticket_filter({ query_hash: basic_filter_params[:query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, visibility: visibility, group_id: create_group_with_agents(@account, { agent_list: [] }).id }) }

                it 'does not show filter' do
                  get :show, controller_params( { id: filter.id } )
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end

            context 'when visibility is only_me' do
              let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }
              let(:filter) { create_ticket_filter({ query_hash: basic_filter_params[:query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, visibility: visibility, user_id: user.id }) }
              let(:user) { @agent }

              it 'shows filter' do
                get :show, controller_params( { id: filter.id } )
                expect(response).to have_http_status(:ok)
              end

              context 'when logged in user is not the filter owner' do
                let(:user) { add_test_agent(@account) }

                it 'does not show filter' do
                  get :show, controller_params( { id: filter.id } )
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end

            context 'when visibility is workspace_agents' do
              let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents] }
              let(:basic_filter_params) do
                get_ticket_filter_params.tap do |params|
                  params[:query_hash] = params[:query_hash].map(&:stringify_keys)
                  params[:query_hash] << { 'condition' => 'workspace_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: workspaces.first.display_id }] }
                  params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                end
              end
              let(:filter) { create_ticket_filter({ query_hash: basic_filter_params[:query_hash], workspace_id: workspaces.first.display_id, visibility: visibility }) }

              before do
                filter.accessible.update(workspace_id: workspaces.first.display_id)
                allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).and_return([workspaces.first])
              end

              it 'shows filter' do
                get :show, controller_params( { id: filter.id } )
                expect(response).to have_http_status(:ok)
              end

              context 'when logged in user is not in the workspace' do
                before do
                  allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).and_return([])
                end

                it 'does not show filter' do
                  get :show, controller_params( { id: filter.id } )
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end

            context 'when visibility is multi_workspace_agents' do
              let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents] }

              let(:filter) { create_ticket_filter({ query_hash: basic_filter_params[:query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, visibility: visibility }) }

              before do
                allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).and_return(workspaces)
              end

              it 'shows filter' do
                get :show, controller_params( { id: filter.id } )
                expect(response).to have_http_status(:ok)
              end

              context 'when logged in user is not in the workspace' do
                before do
                  allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).and_return([])
                end

                it 'does not show filter' do
                  get :show, controller_params( { id: filter.id } )
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end
          end
        end
      end

      shared_examples 'advanced filters' do
        context 'when filter is applied in advanced filter' do
          let(:advanced_filter_params) do
            get_ticket_filter_params.tap do |params|
              params.delete(:query_hash)
              params[:advanced_query_hash] = { 'all' => [
                { 'condition' => 'workspace_id', 'operator' => 'is_in', 'type' => 'default', 'value' => workspace_filter_value }
              ] }
              params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
            end
          end

          context '#create' do
            it 'should create ticket filter' do
              post :create, params: construct_params(advanced_filter_params)[:params]
              expect(response).to have_http_status(:created)
              ticket_filter_response_pattern = ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)
              match_json(ticket_filter_response_pattern)
            end

            context 'when workspace_id limit exceeds' do
              before do
                stub_const('Ticket::TicketFilterQueryHashValidation::MAX_USER_NEW_LIMIT', 2)
              end

              it 'should throw error' do
                post :create, params: construct_params(advanced_filter_params)[:params]
                expect(response).to have_http_status(:bad_request)
                match_json([bad_request_error_pattern('advanced_query_hash[all][0]', nil, append_msg: "value: It should only contain elements that have maximum of #{Ticket::TicketFilterQueryHashValidation::MAX_USER_NEW_LIMIT} key/value pairs", code: :invalid_value)])
              end
            end
          end

          context '#update' do
            context 'when user updates the filter' do
              let(:filter) { create_advanced_ticket_filter({ advanced_query_hash: advanced_filter_params[:advanced_query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }) }
              let(:params) { { id: filter.id, name: ("#{filter.name} - #{Time.zone.now} Updated"), advanced_query_hash: advanced_filter_params[:advanced_query_hash].except(:all), query_hash: nil, order_by: filter.data[:wf_order], order_type: filter.data[:wf_order_type], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }

              it 'should update the ticket filter' do
                put(:update, construct_params(params))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket_filter']['name']).to eq(params[:name])
              end
            end

            context 'when user updates the filter with visibility' do
              let(:filter) { create_advanced_ticket_filter({ advanced_query_hash: advanced_filter_params[:advanced_query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] }) }
              let(:params) { { id: filter.id, visibility: visibility, order_by: filter.data[:wf_order], order_type: filter.data[:wf_order_type], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }

              context 'when visibility is set to only me' do
                let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }

                it 'should update the ticket filter' do
                  put(:update, construct_params(params))
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['ticket_filter']['visibility']).to eq(visibility)
                end
              end

              context 'when visibility is set to group_agents' do
                let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents] }
                before do
                  params[:group_id] = create_group_with_agents(@account, { agent_list: [@agent.id] }).id
                end

                it 'should update the ticket filter' do
                  put(:update, construct_params(params))
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['ticket_filter']['visibility']).to eq(visibility)
                  expect(parsed_response['ticket_filter']['group_id']).to eq(params[:group_id])
                end
              end

              context 'when visibility is set to all_agents' do
                let(:filter) { create_advanced_ticket_filter({ advanced_query_hash: advanced_filter_params[:advanced_query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }) }
                let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] }

                it 'should update the ticket filter' do
                  put(:update, construct_params(params))
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['ticket_filter']['visibility']).to eq(visibility)
                end
              end
            end
          end

          context '#show' do
            let(:workspace_filter_value) { workspaces.map(&:display_id).join(',') }
            let(:advanced_filter_params) do
              get_ticket_filter_params.tap do |params|
                params.delete(:query_hash)
                params[:advanced_query_hash] = { 'all' => [
                  { 'condition' => 'workspace_id', 'operator' => 'is_in', 'type' => 'default', 'value' => workspace_filter_value }
                ] }
                params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              end
            end

            let(:filter) { create_advanced_ticket_filter({ advanced_query_hash: advanced_filter_params[:advanced_query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, visibility: visibility }) }

            context 'when visibility is all_agents' do
              let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] }

              it 'shows filter to logged in user' do
                get :show, controller_params( { id: filter.id } )
                expect(response).to have_http_status(:ok)
              end
            end

            context 'when visibility is group_agents' do
              let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents] }

              context 'when logged in user is in the group' do
                let(:filter) { create_advanced_ticket_filter({ advanced_query_hash: advanced_filter_params[:advanced_query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, visibility: visibility, group_id: create_group_with_agents(@account, { agent_list: [@agent.id] }).id }) }

                it 'shows filter' do
                  get :show, controller_params( { id: filter.id } )
                  expect(response).to have_http_status(:ok)
                end
              end

              context 'when logged in user is not in the group' do
                let(:filter) { create_advanced_ticket_filter({ advanced_query_hash: advanced_filter_params[:advanced_query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, visibility: visibility, group_id: create_group_with_agents(@account, { agent_list: [] }).id }) }

                it 'does not show filter' do
                  get :show, controller_params( { id: filter.id } )
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end

            context 'when visibility is only_me' do
              let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me] }
              let(:filter) { create_advanced_ticket_filter({ advanced_query_hash: advanced_filter_params[:advanced_query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, visibility: visibility, user_id: user.id }) }
              let(:user) { @agent }

              it 'shows filter' do
                get :show, controller_params( { id: filter.id } )
                expect(response).to have_http_status(:ok)
              end

              context 'when logged in user is not the filter owner' do
                let(:user) { add_test_agent(@account) }

                it 'does not show filter' do
                  get :show, controller_params( { id: filter.id } )
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end

            context 'when visibility is workspace_agents' do
              let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents] }
              let(:advanced_filter_params) do
                get_ticket_filter_params.tap do |params|
                  params.delete(:query_hash)
                  params[:advanced_query_hash] = { all: [
                    { 'condition' => 'workspace_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: workspaces.first.display_id }] }
                  ] }
                  params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                end
              end
              let(:filter) { create_advanced_ticket_filter({ advanced_query_hash: advanced_filter_params[:advanced_query_hash], workspace_id: workspaces.first.display_id, visibility: visibility }) }

              before do
                filter.accessible.update(workspace_id: workspaces.first.display_id)
                allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).and_return([workspaces.first])
              end

              it 'shows filter' do
                get :show, controller_params( { id: filter.id } )
                expect(response).to have_http_status(:ok)
              end

              context 'when logged in user is not in the workspace' do
                before do
                  allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).and_return([])
                end

                it 'does not show filter' do
                  get :show, controller_params( { id: filter.id } )
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end

            context 'when visibility is multi_workspace_agents' do
              let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents] }

              let(:filter) { create_advanced_ticket_filter({ advanced_query_hash: advanced_filter_params[:advanced_query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, visibility: visibility }) }

              before do
                allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).and_return(workspaces)
              end

              it 'shows filter' do
                get :show, controller_params( { id: filter.id } )
                expect(response).to have_http_status(:ok)
              end

              context 'when logged in user is not in the workspace' do
                before do
                  allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).and_return([])
                end

                it 'does not show filter' do
                  get :show, controller_params( { id: filter.id } )
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end
          end
        end
      end

      context 'when account is in MSP', account_mode: :msp do
        include_examples 'basic filters'
        include_examples 'advanced filters'

        context 'when basic filter with all users custom lookup field is present' do
          # Use an explicit display_id to avoid Redis collision / "Display has already been taken" when save! runs in before
          let(:new_workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it], display_id: 99_001) }
          let(:lookup_field) { create_lookup_field(new_workspace.display_id) }

          context '#create' do
            before do
              @agent.workspace_users.destroy_all
              new_workspace.save! if new_workspace.new_record?
              new_workspace.workspace_users.create(user_id: @agent.id)
            end

            it 'should create ticket filter and return workspace object in meta' do
              filter_params = ticket_lookup_filter_create_params(lookup_field).tap do |params|
                params[:workspace_id] = new_workspace.display_id
              end
              post :create, params: construct_params(filter_params)[:params]
              expect(response).to have_http_status(:created)
              ticket_filter_response_pattern = ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)
              match_json(ticket_filter_response_pattern)
              lookup_meta = parsed_response['ticket_filter']['meta'].values.flatten.first
              expect(lookup_meta['workspace']).not_to be_blank
            end
          end

          context '#show' do
            before do
              new_user.workspace_users.destroy_all
              new_workspace.save! if new_workspace.new_record?
              new_workspace.workspace_users.create(user_id: new_user.id)
            end
            let(:new_user) { add_new_user(@account) }
            let(:construct_query_hash) do
              [
                {'condition' => 'workspace_id', 'operator' => 'is_in', 'type' => 'default', 'value' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s},
                {'condition' => 'created_at', 'operator' => 'is_greater_than', 'type' => 'default', 'value' => 'six_months'},
                {'condition' => 'ticket_type', 'operator' => 'is_in', 'type' => 'default', 'value' => ['Incident']},
                {'condition' => lookup_field.name.split("_#{Account.current.id}").first.to_s, 'operator' => 'is_in', 'type' => 'custom_field', 'value' => new_user.id.to_s, 'datasource' => lookup_field.field_options['data_source'].to_i }
              ]
            end

            let!(:filter) { create_ticket_filter({ query_hash: construct_query_hash, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }) }

            context 'when workspace is archived' do
              it 'should return the selected filter with empty workspace object in meta' do
                new_workspace.update(state: Workspace::WORKSPACE_STATE[:archived])
                get :show, controller_params( { id: filter.id } )
                expect(response).to have_http_status(:ok)
                ticket_filter_response_pattern = ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)
                match_json(ticket_filter_response_pattern)
                lookup_meta = parsed_response['ticket_filter']['meta'][lookup_field.name.split("_#{Account.current.id}").first.to_s].first
                expect(lookup_meta['workspace']).to be_blank
              end
            end

            context 'when workspace is active' do
              it 'should return the selected filter with workspace object in meta' do
                get :show, controller_params( { id: filter.id } )
                expect(response).to have_http_status(:ok)
                ticket_filter_response_pattern = ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)
                match_json(ticket_filter_response_pattern)
                lookup_meta = parsed_response['ticket_filter']['meta'][lookup_field.name.split("_#{Account.current.id}").first.to_s].first
                expect(lookup_meta['workspace']).to be_present
              end
            end

            context 'when the request originates from the mobile application' do
              before do
                @account.enable_msp_ws_multi_select_mbl!
                Current.native_mobile = true
                allow_any_instance_of(Ticket::TicketFiltersController).to receive(:is_native_mobile?).and_return(true)
              end

              context 'when transform_workspace is provided and permitted' do
                it 'returns the selected filter with workspace object in meta' do
                  get :show, controller_params({ id: filter.id, transform_workspace: true })
                  expect(response).to have_http_status(:ok)
                  workspace_clause = parsed_response['ticket_filter']['query_hash'].find { |c| c['condition'] == 'workspace_id' }
                  expect(workspace_clause['operator']).to eq('is_in')
                  expect(workspace_clause['value']).to be_a(Array)
                  expect(workspace_clause['value']).to eq([filter.workspace_id.to_s])
                end
              end

              context 'query hash transformation handling for workspace_id in mobile requests' do
                let(:workspace_filter_params) do
                  get_ticket_filter_params.tap do |params|
                    params[:query_hash] = params[:query_hash].map(&:stringify_keys)
                    params[:query_hash] << { 'condition' => 'workspace_id', 'operator' => 'is_in', 'type' => 'default', 'value' => workspace_ids }
                    params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
                  end
                end
                let(:workspace_filter) do
                  create_ticket_filter({query_hash: workspace_filter_params[:query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
                end

                context 'when transform_workspace is not provided' do
                  context 'with a single workspace_id value' do
                    let(:workspace_ids) { [workspaces.first.display_id.to_s] }

                    it 'converts operator from is_in to is and value from array to string' do
                      get :show, controller_params({ id: workspace_filter.id })
                      expect(response).to have_http_status(:ok)
                      workspace_clause = parsed_response['ticket_filter']['query_hash'].find { |c| c['condition'] == 'workspace_id' }
                      expect(workspace_clause['operator']).to eq('is')
                      expect(workspace_clause['value']).to eq(workspace_ids.first)
                      expect(workspace_clause['value']).to be_a(String)
                    end
                  end

                  context 'with multiple workspace_id values' do
                    let(:workspace_ids) { workspaces.map { |ws| ws.display_id.to_s } }

                    it 'retains operator is_in and value as an array of strings' do
                      get :show, controller_params({ id: workspace_filter.id })
                      expect(response).to have_http_status(:ok)
                      workspace_clause = parsed_response['ticket_filter']['query_hash'].find { |c| c['condition'] == 'workspace_id' }
                      expect(workspace_clause['operator']).to eq('is_in')
                      expect(workspace_clause['value']).to be_a(Array)
                      expect(workspace_clause['value']).to eq(workspace_ids)
                      expect(workspace_clause['value'].length).to eq(workspace_ids.length)
                    end
                  end
                end

                context 'when transform_workspace is true' do
                  context 'with a single workspace_id value' do
                    let(:workspace_ids) { [workspaces.first.display_id.to_s] }

                    it 'retains operator is_in and value as array of strings' do
                      get :show, controller_params({ id: workspace_filter.id, transform_workspace: true })
                      expect(response).to have_http_status(:ok)
                      workspace_clause = parsed_response['ticket_filter']['query_hash'].find { |c| c['condition'] == 'workspace_id' }
                      expect(workspace_clause['operator']).to eq('is_in')
                      expect(workspace_clause['value']).to be_a(Array)
                      expect(workspace_clause['value']).to eq(workspace_ids)
                    end
                  end

                  context 'with multiple workspace_id values' do
                    let(:workspace_ids) { workspaces.map { |ws| ws.display_id.to_s } }

                    it 'retains operator is_in and value as array of strings' do
                      get :show, controller_params({ id: workspace_filter.id, transform_workspace: true })
                      expect(response).to have_http_status(:ok)
                      workspace_clause = parsed_response['ticket_filter']['query_hash'].find { |c| c['condition'] == 'workspace_id' }
                      expect(workspace_clause['operator']).to eq('is_in')
                      expect(workspace_clause['value']).to be_a(Array)
                      expect(workspace_clause['value']).to eq(workspace_ids)
                      expect(workspace_clause['value'].length).to eq(workspace_ids.length)
                    end
                  end
                end

                context 'when transform_workspace is false' do
                  context 'with a single workspace_id value' do
                    let(:workspace_ids) { [workspaces.first.display_id.to_s] }

                    it 'retains operator is_in and value as array of strings' do
                      get :show, controller_params({ id: workspace_filter.id, transform_workspace: false })
                      expect(response).to have_http_status(:ok)
                      workspace_clause = parsed_response['ticket_filter']['query_hash'].find { |c| c['condition'] == 'workspace_id' }
                      expect(workspace_clause['operator']).to eq('is')
                      expect(workspace_clause['value']).to be_a(String)
                      expect(workspace_clause['value']).to eq(workspace_ids.first)
                    end
                  end

                  context 'with multiple workspace_id values' do
                    let(:workspace_ids) { workspaces.map { |ws| ws.display_id.to_s } }

                    it 'retains operator is_in and value as array of strings' do
                      get :show, controller_params({ id: workspace_filter.id, transform_workspace: false })
                      expect(response).to have_http_status(:ok)
                      workspace_clause = parsed_response['ticket_filter']['query_hash'].find { |c| c['condition'] == 'workspace_id' }
                      expect(workspace_clause['operator']).to eq('is_in')
                      expect(workspace_clause['value']).to be_a(Array)
                      expect(workspace_clause['value']).to eq(workspace_ids)
                      expect(workspace_clause['value'].length).to eq(workspace_ids.length)
                    end
                  end
                end

                context 'when transform_workspace is random' do
                  context 'with a single workspace_id value' do
                    let(:workspace_ids) { [workspaces.first.display_id.to_s] }

                    it 'returns bad_request' do
                      get :show, controller_params({ id: workspace_filter.id, transform_workspace: nil })
                      expect(response).to have_http_status(:bad_request)
                      expect(parsed_response).to eq({'code' => 'invalid_value_for_boolean', 'message' => 'Invalid value. transform_workspace must be true/false'})
                    end
                  end

                  context 'with multiple workspace_id values' do
                    let(:workspace_ids) { workspaces.map { |ws| ws.display_id.to_s } }

                    it 'returns bad_request' do
                      get :show, controller_params({ id: workspace_filter.id, transform_workspace: Faker::Name::name })
                      expect(response).to have_http_status(:bad_request)
                      expect(parsed_response).to eq({'code' => 'invalid_value_for_boolean', 'message' => 'Invalid value. transform_workspace must be true/false'})
                    end
                  end
                end
              end
            end

            context 'when the request comes from the web application' do
              context 'when transform_workspace parameter is provided' do
                it 'returns a permit error' do
                  get :show, controller_params({ id: filter.id, transform_workspace: true })
                  expect(response).to have_http_status(:bad_request)
                  match_json([bad_request_error_pattern(:transform_workspace, 'Unexpected/invalid field in request', code: :invalid_field)])
                end
              end
            end
          end
        end

        context 'when basic filter with requester_id field is present' do
          let(:user) { add_test_agent(@account) }
          let(:basic_filter_params) do
            get_ticket_filter_params.tap do |params|
              params[:query_hash] << { condition: 'workspace_id', operator: 'is_in', type: 'default', value: workspace_filter_value }
              params[:query_hash] << { condition: 'requester_id', operator: 'is_in', type: 'default', value: [{ id: user.id, name: user.name }] }
              params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
            end
          end

          it 'should create ticket filter with requester and return workspace obj in meta' do
            post :create, params: construct_params(basic_filter_params)[:params]
            expect(response).to have_http_status(:created)
            match_json(ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last))
          end

          it 'should create ticket filter with requester and does not return workspace obj in meta' do
            post :create, params: construct_params(basic_filter_params)[:params]
            expect(response).to have_http_status(:created)
            match_json(ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last))
          end
        end

        context 'when msp_client_acl flag is enabled' do
          let(:workspace1) { create_workspaces }
          let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets], role_type: Role::ROLE_TYPES[:data]) }

          before do
            allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
          end

          shared_examples 'accessible filter cases' do
            context '#show' do
              context 'when logged in user has access to workspace' do
                it 'shows filter' do
                  get :show, controller_params( { id: filter.id } )
                  expect(response).to have_http_status(:ok)
                end
              end

              context 'when logged in user is not in the workspace' do
                let(:agent1) { add_test_agent(@account) }

                it 'does not show filter' do
                  get :show, controller_params( { id: filter.id } )
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end

            context '#index' do
              context 'when logged in user has access to workspace' do
                it 'should list the filter' do
                  get :index, controller_params({})
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['ticket_filters'].map { |f| f['id'] }).to include(filter.id)
                end
              end

              context 'when logged in user is not in the workspace' do
                let(:workspace_info) do
                  [
                    { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: agent_role.id }] },
                  ]
                end
                let(:agent2) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }], workspace_info: workspace_info }) }

                before do
                  login_as(agent2)
                end

                it 'should not list the filter' do
                  get :index, controller_params({})
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['ticket_filters'].map { |f| f['id'] }).not_to include(filter.id)
                end
              end
            end
          end

          context 'when visibility is workspace_agents' do
            let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents] }
            let(:basic_filter_params) do
              get_ticket_filter_params.tap do |params|
                params[:query_hash] = params[:query_hash].map(&:stringify_keys)
                params[:query_hash] << { 'condition' => 'workspace_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: workspace1.display_id }] }
                params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              end
            end
            let!(:filter) { create_ticket_filter({ query_hash: basic_filter_params[:query_hash], workspace_id: workspace1.display_id, visibility: visibility }) }
            let(:agent1) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, workspace_id: workspace1.display_id }] }) }

            before do
              login_as(agent1)
            end

            include_examples 'accessible filter cases'
          end

          context 'when visibility is multi_workspace_agents' do
            let(:workspace2) { create_workspaces }
            let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents] }
            let(:basic_filter_params) do
              get_ticket_filter_params.tap do |params|
                params[:query_hash] = params[:query_hash].map(&:stringify_keys)
                params[:query_hash] << { 'condition' => 'workspace_id', 'operator' => 'is_in', 'type' => 'default', 'value' => "#{workspace1.display_id}, #{workspace2.display_id}" }
              end
            end
            let!(:filter) { create_ticket_filter({ query_hash: basic_filter_params[:query_hash], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, visibility: visibility }) }
            let(:agent1) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, workspace_id: workspace1.display_id }] }) }

            before do
              login_as(agent1)
            end

            include_examples 'accessible filter cases'
          end
        end
      end

      context 'when account is in ITSM' do
        include_examples 'basic filters'
        include_examples 'advanced filters'

        context 'when basic filter with all users custom lookup field is present' do
          let(:lookup_field) { create_lookup_field(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
          let(:new_workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) }

          it 'should create ticket filter and should not return workspace object in meta' do
            Workspace.first.workspace_users.create(user_id: @agent.id)
            post :create, params: construct_params(ticket_lookup_filter_create_params(lookup_field))[:params]
            expect(response).to have_http_status(:created)
            ticket_filter_response_pattern = ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)
            match_json(ticket_filter_response_pattern)
            lookup_meta = parsed_response['ticket_filter']['meta'].values.flatten.first
            expect(lookup_meta['workspace']).to be_nil
          end
        end
      end
    end

    context 'Filter query hash', account_mode: :msp do
      let(:client1) { create_client(@account, state: Workspace::WORKSPACE_STATE[:published]) }
      let(:client2) { create_client(@account, state: Workspace::WORKSPACE_STATE[:published]) }
      let(:requester1) { add_new_user(@account, { workspace_id: client1.display_id }) }
      let(:requester2) { add_new_user(@account, { workspace_id: client2.display_id }) }
      let(:dept1) { @account.departments.create(name: 'Dept 1', workspace_id: client1.display_id) }
      let(:dept2) { @account.departments.create(name: 'Dept 2', workspace_id: client2.display_id) }
      let(:rg1) { create_requester_group(@account, { workspace_id: client1.display_id }) }
      let(:rg2) { create_requester_group(@account, { workspace_id: client2.display_id }) }
      let(:location1) { @account.cmdb_locations.create(name: 'Location 1', workspace_id: client1.display_id) }
      let(:location2) { @account.cmdb_locations.create(name: 'Location 2', workspace_id: client2.display_id) }
      let(:it_supervisor_role) { @account.roles.find_by(name: Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME) }
      let(:user) { add_agent(@account, { role: it_supervisor_role.id, user_roles_attributes: user_role_attributes_all }) }

      before do
        login_as(user)
        user.make_current
        @account.enable_msp_ws_multi_select!
        allow(@account).to receive(:department_search_enabled?).and_return(true)
        allow(WorkspaceStrategies::Helpers::Ticket).to receive(:fetch).with(:requester_location_autocomplete?).and_return(true)
      end

      after do
        @account.clear_msp_ws_multi_select!
      end

      context 'when account is MSP with client ACL enabled' do
        before do
          @account.enable_msp_client_acl!
        end

        after do
          @account.clear_msp_client_acl!
        end

        context 'when user has access to all workspaces' do
          let(:user_role_attributes_all) do
            [
              { role_id: it_supervisor_role.id, workspace_id: [client1.display_id, client2.display_id], assignment_scope: 'entire_helpdesk' }
            ]
          end

          context 'when workspace_id filter query hash is provided' do
            let(:basic_filter_params) do
              get_ticket_filter_params.tap do |params|
                params[:query_hash] = params[:query_hash].map(&:stringify_keys)
                params[:query_hash] << { 'condition' => 'workspace_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: client1.display_id.to_s }, { id: client2.display_id.to_s }] }
                params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              end
            end

            it 'should create ticket filter and return all workspaces in meta hash' do
              post :create, params: construct_params(basic_filter_params)[:params]
              expect(response).to have_http_status(:created)
              workspace_meta = get_presentable_query_hash(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)[:meta]['workspace_id']
              expect(workspace_meta.size).to eq(2)
              expect(workspace_meta.map { |r| r[:id] }).to match_array([client1.display_id, client2.display_id])
            end
          end

          context 'when requester_id filter query hash is provided' do
            let(:basic_filter_params) do
              get_ticket_filter_params.tap do |params|
                params[:query_hash] = params[:query_hash].map(&:stringify_keys)
                params[:query_hash] << { 'condition' => 'requester_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: requester1.id.to_s }, { id: requester2.id.to_s }] }
                params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              end
            end

            it 'should create ticket filter and return all requesters in meta hash' do
              post :create, params: construct_params(basic_filter_params)[:params]
              expect(response).to have_http_status(:created)
              requester_id_meta = get_presentable_query_hash(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)[:meta]['requester_id']
              expect(requester_id_meta.size).to eq(2)
              expect(requester_id_meta.map { |r| r[:id] }).to eq([requester1.id, requester2.id])
            end
          end

          context 'when department_id filter query hash is provided' do
            let(:basic_filter_params) do
              get_ticket_filter_params.tap do |params|
                params[:query_hash] = params[:query_hash].map(&:stringify_keys)
                params[:query_hash] << { 'condition' => 'department_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: dept1.id.to_s }, { id: dept2.id.to_s }] }
                params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              end
            end

            it 'should create ticket filter and return all departments in meta hash' do
              post :create, params: construct_params(basic_filter_params)[:params]
              expect(response).to have_http_status(:created)
              department_meta = get_presentable_query_hash(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)[:meta]['department_id']
              expect(department_meta.size).to eq(2)
              expect(department_meta.map { |r| r[:id] }).to eq([dept1.id, dept2.id])
            end
          end

          context 'when requester_requester_group_ids filter query hash is provided' do
            let(:advanced_filter_params) do
              get_ticket_filter_params.tap do |params|
                params.delete(:query_hash)
                params[:advanced_query_hash] = { 'all' => [
                  { 'condition' => 'requester_requester_group_ids', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: rg1.id.to_s }, { id: rg2.id.to_s }] }
                ] }
                params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              end
            end

            it 'should create ticket filter and return all requester groups in meta hash' do
              post :create, params: construct_params(advanced_filter_params)[:params]
              expect(response).to have_http_status(:created)
              rg_meta = get_presentable_query_hash( Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)[:meta]['requester_requester_group_ids']
              expect(rg_meta.size).to eq(2)
              expect(rg_meta.map { |r| r[:id] }).to eq([rg1.id, rg2.id])
            end
          end

          context 'when location_id filter query hash is provided' do
            let(:advanced_filter_params) do
              get_ticket_filter_params.tap do |params|
                params.delete(:query_hash)
                params[:advanced_query_hash] = { 'all' => [
                  { 'condition' => 'requester_location_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: location1.id.to_s }, { id: location2.id.to_s }] }
                ] }
                params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              end
            end

            it 'should create ticket filter and return all locations in meta hash' do
              post :create, params: construct_params(advanced_filter_params)[:params]
              expect(response).to have_http_status(:created)
              location_meta = get_presentable_query_hash(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)[:meta]['requester_location_id']
              expect(location_meta.size).to eq(2)
              expect(location_meta.map { |r| r[:id] }).to eq([location1.id, location2.id])
            end
          end
        end

        context 'when user has access to specific workspaces' do
          let(:user_role_attributes_all) do
            [
              { role_id: it_supervisor_role.id, workspace_id: client1.display_id, assignment_scope: 'entire_helpdesk' }
            ]
          end

          context 'when workspace_id filter query hash is provided' do
            let(:basic_filter_params) do
              get_ticket_filter_params.tap do |params|
                params[:query_hash] = params[:query_hash].map(&:stringify_keys)
                params[:query_hash] << { 'condition' => 'workspace_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: client1.display_id.to_s }, { id: client2.display_id.to_s }] }
                params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              end
            end

            it 'should create ticket filter and return specific workspaces in meta hash' do
              post :create, params: construct_params(basic_filter_params)[:params]
              expect(response).to have_http_status(:created)
              workspace_meta = get_presentable_query_hash(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)[:meta]['workspace_id']
              expect(workspace_meta.size).to eq(1)
              expect(workspace_meta.map { |r| r[:id] }).to eq([client1.display_id])
            end
          end

          context 'when requester_id filter query hash is provided' do
            let(:basic_filter_params) do
              get_ticket_filter_params.tap do |params|
                params[:query_hash] = params[:query_hash].map(&:stringify_keys)
                params[:query_hash] << { 'condition' => 'requester_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: requester1.id.to_s }, { id: requester2.id.to_s }] }
                params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              end
            end

            it 'should create ticket filter and return specific requesters in meta hash' do
              post :create, params: construct_params(basic_filter_params)[:params]
              expect(response).to have_http_status(:created)
              requester_id_meta = get_presentable_query_hash(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)[:meta]['requester_id']
              expect(requester_id_meta.size).to eq(1)
              expect(requester_id_meta.map { |r| r[:id] }).to eq([requester1.id])
            end
          end

          context 'when department_id filter query hash is provided' do
            let(:basic_filter_params) do
              get_ticket_filter_params.tap do |params|
                params[:query_hash] = params[:query_hash].map(&:stringify_keys)
                params[:query_hash] << { 'condition' => 'department_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: dept1.id.to_s }, { id: dept2.id.to_s }] }
                params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              end
            end

            it 'should create ticket filter and return specific departments in meta hash' do
              post :create, params: construct_params(basic_filter_params)[:params]
              expect(response).to have_http_status(:created)
              department_meta = get_presentable_query_hash(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)[:meta]['department_id']
              expect(department_meta.size).to eq(1)
              expect(department_meta.map { |r| r[:id] }).to eq([dept1.id])
            end
          end

          context 'when requester_requester_group_ids filter query hash is provided' do
            let(:advanced_filter_params) do
              get_ticket_filter_params.tap do |params|
                params.delete(:query_hash)
                params[:advanced_query_hash] = { 'all' => [
                  { 'condition' => 'requester_requester_group_ids', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: rg1.id.to_s }, { id: rg2.id.to_s }] }
                ] }
                params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              end
            end

            it 'should create ticket filter and return specific requester groups in meta hash' do
              post :create, params: construct_params(advanced_filter_params)[:params]
              expect(response).to have_http_status(:created)
              rg_meta = get_presentable_query_hash( Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)[:meta]['requester_requester_group_ids']
              expect(rg_meta.size).to eq(1)
              expect(rg_meta.map { |r| r[:id] }).to eq([rg1.id])
            end
          end

          context 'when location_id filter query hash is provided' do
            let(:advanced_filter_params) do
              get_ticket_filter_params.tap do |params|
                params.delete(:query_hash)
                params[:advanced_query_hash] = { 'all' => [
                  { 'condition' => 'requester_location_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: location1.id.to_s }, { id: location2.id.to_s }] }
                ] }
                params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              end
            end

            it 'should create ticket filter and return specific locations in meta hash' do
              post :create, params: construct_params(advanced_filter_params)[:params]
              expect(response).to have_http_status(:created)
              location_meta = get_presentable_query_hash(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)[:meta]['requester_location_id']
              expect(location_meta.size).to eq(1)
              expect(location_meta.map { |r| r[:id] }).to eq([location1.id])
            end
          end
        end
      end

      context 'when client ACL flag is disabled' do
        context 'when user has access to a specific workspace' do
          let(:user_role_attributes_all) do
            [
              { role_id: it_supervisor_role.id, workspace_id: client1.display_id, assignment_scope: 'entire_helpdesk' }
            ]
          end

          context 'when workspace_id filter query hash is provided' do
            let(:basic_filter_params) do
              get_ticket_filter_params.tap do |params|
                params[:query_hash] = params[:query_hash].map(&:stringify_keys)
                params[:query_hash] << { 'condition' => 'workspace_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: client1.display_id.to_s }, { id: client2.display_id.to_s }] }
                params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              end
            end

            it 'should create ticket filter and return all workspaces in meta hash' do
              post :create, params: construct_params(basic_filter_params)[:params]
              expect(response).to have_http_status(:created)
              workspace_meta = get_presentable_query_hash(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)[:meta]['workspace_id']
              expect(workspace_meta.size).to eq(2)
              expect(workspace_meta.map { |r| r[:id] }).to match_array([client1.display_id, client2.display_id])
            end
          end

          context 'when requester_id filter query hash is provided' do
            let(:basic_filter_params) do
              get_ticket_filter_params.tap do |params|
                params[:query_hash] = params[:query_hash].map(&:stringify_keys)
                params[:query_hash] << { 'condition' => 'requester_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: requester1.id.to_s }, { id: requester2.id.to_s }] }
                params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              end
            end

            it 'should create ticket filter and return all requesters in meta hash' do
              post :create, params: construct_params(basic_filter_params)[:params]
              expect(response).to have_http_status(:created)
              requester_id_meta = get_presentable_query_hash(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)[:meta]['requester_id']
              expect(requester_id_meta.size).to eq(2)
              expect(requester_id_meta.map { |r| r[:id] }).to eq([requester1.id, requester2.id])
            end
          end

          context 'when department_id filter query hash is provided' do
            let(:basic_filter_params) do
              get_ticket_filter_params.tap do |params|
                params[:query_hash] = params[:query_hash].map(&:stringify_keys)
                params[:query_hash] << { 'condition' => 'department_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: dept1.id.to_s }, { id: dept2.id.to_s }] }
                params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              end
            end

            it 'should create ticket filter and return all departments in meta hash' do
              post :create, params: construct_params(basic_filter_params)[:params]
              expect(response).to have_http_status(:created)
              department_meta = get_presentable_query_hash(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)[:meta]['department_id']
              expect(department_meta.size).to eq(2)
              expect(department_meta.map { |r| r[:id] }).to eq([dept1.id, dept2.id])
            end
          end

          context 'when requester_requester_group_ids filter query hash is provided' do
            let(:advanced_filter_params) do
              get_ticket_filter_params.tap do |params|
                params.delete(:query_hash)
                params[:advanced_query_hash] = { 'all' => [
                  { 'condition' => 'requester_requester_group_ids', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: rg1.id.to_s }, { id: rg2.id.to_s }] }
                ] }
                params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              end
            end

            it 'should create ticket filter and return all requester groups in meta hash' do
              post :create, params: construct_params(advanced_filter_params)[:params]
              expect(response).to have_http_status(:created)
              rg_meta = get_presentable_query_hash( Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)[:meta]['requester_requester_group_ids']
              expect(rg_meta.size).to eq(2)
              expect(rg_meta.map { |r| r[:id] }).to eq([rg1.id, rg2.id])
            end
          end

          context 'when location_id filter query hash is provided' do
            let(:advanced_filter_params) do
              get_ticket_filter_params.tap do |params|
                params.delete(:query_hash)
                params[:advanced_query_hash] = { 'all' => [
                  { 'condition' => 'requester_location_id', 'operator' => 'is_in', 'type' => 'default', 'value' => [{ id: location1.id.to_s }, { id: location2.id.to_s }] }
                ] }
                params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              end
            end

            it 'should create ticket filter and return all locations in meta hash' do
              post :create, params: construct_params(advanced_filter_params)[:params]
              expect(response).to have_http_status(:created)
              location_meta = get_presentable_query_hash(Helpdesk::Filters::CustomTicketFilter.where(account_id: @account.id).last)[:meta]['requester_location_id']
              expect(location_meta.size).to eq(2)
              expect(location_meta.map { |r| r[:id] }).to eq([location1.id, location2.id])
            end
          end
        end
      end
    end

    it('create ticket filter with association filters in advanced') do
      params = get_ticket_filter_params
      params.delete(:query_hash)
      params[:advanced_query_hash] = { all: [
        {condition: 'requester_requester_group_ids', operator: 'is_in', type: 'default', value: [{ id: Account.current.requester_groups.sample.id }], evaluate_on: 'requester'},
        {condition: 'associated_assets', operator: 'is_in', type: 'default', value: [{ id: Account.current.config_items.sample.id }], evaluate_on: 'associated_assets'},
        {condition: 'catalog_item_ids', operator: 'is_in', type: 'default', value: [{ id: Account.current.catalog_items.sample.id }], evaluate_on: 'service_item'}
      ] }
      post(:create, construct_params(params))
      assert_response(201)
    ensure
    end

    it('create ticket filter with advanced filter nested fields') do
      params = get_ticket_filter_params
      params.delete(:query_hash)
      params[:advanced_query_hash] = { any: [
        { condition: 'category', operator: 'is_in', type: 'default', value: ['Hardware'], nested_fields: [{ condition: 'sub_category', operator: 'is_in', type: 'default', value: ['Computer'] }, { condition: 'item_category', operator: 'is_in', type: 'default', value: ['Mac'] }]}]}
      post(:create, construct_params(params))
      assert_response(201)
    ensure
    end

    it('create ticket filter with advanced filter nested fields with invalid condition should throw 400') do
      params = get_ticket_filter_params
      params.delete(:query_hash)
      params[:advanced_query_hash] = { any: [
        { condition: 'category', operator: 'is_in', type: 'default', value: ['Hardware'], nested_fields: [{ condition: 'sub_cat', operator: 'is_in', type: 'default', value: ['Computer'] }, { condition: 'item_cat', operator: 'is_in', type: 'default', value: ['Mac'] }]}]}
      post(:create, construct_params(params))
      assert_response(400)
    ensure
    end

    it("create ticket filter name transform") do
      depts = []
      (depts << create_department)
      (depts << create_department)
      dept_ids = depts.map(&:id).map(&:to_s)
      params = get_ticket_filter_params
      params[:query_hash] = [{ :condition => "department_id", :operator => "is_in", :type => "default", :value => dept_ids }]
      post(:create, construct_params(params))
      assert_response(201)
      filter = Helpdesk::Filters::CustomTicketFilter.where(:account_id => @account.id).last
      match_json(ticket_filter_pattern(filter))
      dept_condition = filter.data[:data_hash].detect do |f|
        f["condition"].eql?("department_id_value")
      end
      expect(dept_ids.join(",")).to(eq(dept_condition["value"]))
    end
    it("create ticket filter with custom field and selected time period") do
      begin
        uniq = SecureRandom.hex(4)
        (tkt_dropdown_field = create_custom_field_dropdown("flt_dd_time_#{uniq}", %w[choice1 choice2 choice3])
        field_name = ::Ticket::ApiTicketHelper.display_name(tkt_dropdown_field.name)
        params = get_ticket_filter_params
        params[:query_hash] = [{ :condition => ("#{field_name}"), :operator => "is_in", :type => "custom_field", :value => %w[choice1 choice2] }, { :condition => "created_at", :operator => "is_greater_than", :type => "default", :value => ({ :from => "01 Oct, 2020", :to => "27 Jan, 2021" }) }]
        post(:create, construct_params(params))
        assert_response(201)
        match_json(ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(:account_id => @account.id).last)))
      ensure
        tkt_dropdown_field.destroy
      end
    end
    it("create ticket filter with custom field and choices with comma separated value") do
      begin
        (tkt_dropdown_field = create_custom_field_dropdown("fstest", ["Chennai, Tamil Nadu", "Indore, Madhya Pradesh", "Bangalore, Karnataka"])
        params = get_ticket_filter_params
        (params[:query_hash] << { :condition => "fstest", :operator => "is_in", :type => "custom_field", :value => (["Chennai, Tamil Nadu", "Bangalore, Karnataka"]) })
        (params[:query_hash] << { :condition => "tags", :operator => "is_in", :type => "default", :value => (["Chennai,Tamil Nadu", "Bangalore,Karnataka"]) })
        post(:create, construct_params(params))
        assert_response(201)
        tf = Helpdesk::Filters::CustomTicketFilter.where(:account_id => @account.id).last
        h1 = tf.data[:data_hash].select do |h|
          if (h["condition"] == "flexifields.#{tkt_dropdown_field.flexifield_def_entry.flexifield_name}") then
            h
          end
        end.first
        h2 = tf.data[:data_hash].select do |h|
          h if (h["condition"] == "helpdesk_tags.name")
        end.first
        expect("Chennai$$$ Tamil Nadu,Bangalore$$$ Karnataka").to(eq(h1["value"]))
        expect("Chennai$$$Tamil Nadu,Bangalore$$$Karnataka").to(eq(h2["value"]))
        match_json(ticket_filter_pattern(tf)))
      ensure
        tkt_dropdown_field.destroy
      end
    end
    it("create ticket filter with requester autocomplete and invalid query hash") do
      params = get_ticket_filter_params
      params[:query_hash] = [{ :condition => "requester_id", :operator => "is_in", :type => "default", :value => (["1", "2", "3"]) }]
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("query_hash[#{0}]", nil, append_msg: 'value: It should be of type key/value pair', code: :invalid_value)])
    end
    it("create ticket filter with unsupported autocomplete field") do
      params = get_ticket_filter_params
      params[:query_hash] = [{ :condition => "responder_id", :operator => "is_in", :type => "default", :value => ([{ :id => 1, :name => "Responder1" }, { :id => 2, :name => "Responder2" }]) }]
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("query_hash[#{0}]", nil, append_msg: 'value: It should be of type String', code: :invalid_value)])
    end
    it 'create ticket filter with requester autocomplete and more than 25 requesters' do
      params = get_ticket_filter_params
      requesters_arr = 26.times.map { |num| {id: num, name: "Requester_#{num}"} }
      params[:query_hash] = [{ condition: 'requester_id', operator: 'is_in', type: 'default', value: requesters_arr }]
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("query_hash[#{0}]", nil, append_msg: 'value: It should only contain elements that have maximum of 25 key/value pairs', code: :invalid_value)])
    end
    it("create ticket filter with requester autocomplete and extra keys") do
      params = get_ticket_filter_params
      params[:query_hash] = [{ :condition => "requester_id", :operator => "is_in", :type => "default", :value => ([{ :id => 1, :name => "Requester1", :extra_key => "extra info" }, { :id => 2, :name => "Requester2", :extra_key => "extra info" }]) }]
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("query_hash[#{0}]", nil, :append_msg => "value: invalid keys", :code => :invalid_value)])
    end
    it("create ticket filter with requester autocomplete") do
      params = get_ticket_filter_params
      params[:query_hash] = [{ :condition => "requester_id", :operator => "is_in", :type => "default", :value => (@account.all_users.limit(3).map { |u| { :id => u.id, :name => u.name } }) }]
      post(:create, construct_params(params))
      assert_response(201)
      match_json(ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(:account_id => @account.id).last))
    end
    it("create ticket filter with requester autocomplete with max 25 requesters") do
      params = get_ticket_filter_params
      params[:query_hash] = [{ :condition => "requester_id", :operator => "is_in", :type => "default", :value => (@account.all_users.limit(25).map { |u| { :id => u.id, :name => u.name } }) }]
      post(:create, construct_params(params))
      assert_response(201)
      match_json(ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(:account_id => @account.id).last))
    end
    it("create ticket filter with requester autocomplete and morethan 25 requesters") do
      params = get_ticket_filter_params
      requester_arr = []
      26.times { |i| (requester_arr << { id: i, name: ("Requester#{i}") }) }
      params[:query_hash] = [{ :condition => "requester_id", :operator => "is_in", :type => "default", :value => requester_arr }]
      post(:create, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("query_hash[#{0}]", nil, :append_msg => "value: It should only contain elements that have maximum of 25 key/value pairs", :code => :invalid_value)])
    end
    it("create ticket filter with department autocomplete") do
      begin
        (depts = []
        (depts << create_department)
        (depts << create_department)
        params = get_ticket_filter_params
        @account.features.department_search.create
        params[:query_hash] = [{ :condition => "department_id", :operator => "is_in", :type => "default", :value => (depts.map { |dept| { :id => dept.id, :name => dept.name } }) }]
        post(:create, construct_params(params))
        assert_response(201)
        match_json(ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(:account_id => @account.id).last)))
      ensure
        @account.features.department_search.destroy
      end
    end
    it('create ticket filter with created by autocomplete') do
      params = get_ticket_filter_params
      params[:query_hash] = [{ condition: 'created_by', operator: 'is_in', type: 'default', value: (@account.all_users.limit(3).map { |u| { id: u.id, name: u.name } }) }]
      @account.enable_created_by_field!
      post(:create, construct_params(params))
      @account.clear_created_by_field!
      assert_response(201)
    end
    it('create ticket filter with created by autocomplete and morethan three created by users') do
      params = get_ticket_filter_params
      params[:query_hash] = [{ condition: 'created_by', operator: 'is_in', type: 'default', value: ([{ id: 1, name: 'Requester1' }, { id: 2, name: 'Requester2' }, { id: 3, name: 'Requester3' }]) }]
      @account.enable_created_by_field!
      post(:create, construct_params(params))
      @account.clear_created_by_field!
      assert_response(201)
    end
    it('create ticket filter with created by autocomplete and extra keys') do
      params = get_ticket_filter_params
      params[:query_hash] = [{ condition: 'created_by', operator: 'is_in', type: 'default', value: ([{ id: 1, name: 'Requester1', extra_key: 'extra info' }, { id:2, name: 'Requester2', extra_key: 'extra info' }]) }]
      @account.enable_created_by_field!
      post(:create, construct_params(params))
      @account.clear_created_by_field!
      assert_response(400)
    end
    it 'Custom ticket filter with created by custom field' do
      tkt_dropdown_field = create_custom_field_dropdown('created_by',  %w(choice1 choice2 choice3))
      field_name = ::Ticket::ApiTicketHelper.display_name(tkt_dropdown_field.name)
      params = get_ticket_filter_params
      params[:query_hash] = [{ condition: "#{field_name}", operator: 'is_in', type: 'custom_field', value: (['choice1'])}]
      @account.enable_created_by_field!
      post(:create, construct_params(params))
      @account.clear_created_by_field!
      assert_response(201)
    end
    it 'Custom ticket filter with created by custom field & created_by default field' do
      tkt_dropdown_field = create_custom_field_dropdown('created_by',  %w(choice1 choice2 choice3))
      field_name = ::Ticket::ApiTicketHelper.display_name(tkt_dropdown_field.name)
      params = get_ticket_filter_params
      params[:query_hash] = [{ condition: "#{field_name}", operator: 'is_in', type: 'custom_field', value: (['choice1'])}, { condition: 'created_by', operator: 'is_in', type: 'default', value: ([{ id: 1, name: 'Requester1' }])} ]
      @account.enable_created_by_field!
      post(:create, construct_params(params))
      @account.clear_created_by_field!
      assert_response(201)
    end
    it 'Custom ticket filter with default & custom field without created by field' do
      begin
        depts = []
        (depts << create_department)
        (depts << create_department)
        uniq = SecureRandom.hex(4)
        tkt_dropdown_field = create_custom_field_dropdown("flt_dd_dept_#{uniq}", %w(choice1 choice2 choice3))
        field_name = ::Ticket::ApiTicketHelper.display_name(tkt_dropdown_field.name)
        @account.features.department_search.create
        params = get_ticket_filter_params
        params[:query_hash] = [{ condition: "#{field_name}", operator: 'is_in', type: 'custom_field', value: (['choice1'])}, { condition: 'department_id', operator: 'is_in', type: 'default', value: (depts.map { |dept| { id: dept.id, name: dept.name } }) } ]
        @account.enable_created_by_field!
        @account.clear_all_ticket_custom_fields
        post(:create, construct_params(params))
        @account.clear_created_by_field!
        assert_response(201)
      ensure
        @account.features.department_search.destroy
      end
    end
    it("create ticket filter empty query hash") do
      params = get_ticket_filter_params
      params[:query_hash] = []
      post(:create, construct_params(params))
      assert_response(201)
      match_json(ticket_filter_pattern(Helpdesk::Filters::CustomTicketFilter.where(:account_id => @account.id).last))
    end
    it("update ticket filter with invalid filter id") do
      put(:update, construct_params(:id => 99999999))
      assert_response(404)
    end
    it("update default filter") do
      params = get_ticket_filter_params
      params[:id] = "all_tickets"
      put(:update, construct_params(params))
      assert_response(403)
    end
    it("update ticket filter name with missing fields") do
      params = { :id => get_ticket_filter.id, :name => "Test Filter" }
      put(:update, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:order_by, :missing_field), bad_request_error_pattern(:order_type, :missing_field)])
    end
    it("update ticket filter without manage tickets privilege") do
      filter = get_ticket_filter
      @request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(get_user_without_manage_tickets_privilege.single_access_token, "X")
      params = { :id => filter.id, :name => ("#{filter.name} - #{Time.zone.now} Updated"), :query_hash => filter.data[:data_hash], :order_by => filter.data[:wf_order], :order_type => filter.data[:wf_order_type] }
      put(:update, construct_params(params))
      assert_response(403)
    end
    it('update ticket filter name that created by someother user and without manage_agents privilege') do
      filter = create_ticket_filter
      user = add_test_agent(@account)
      accessible = filter.accessible
      accessible.user_id = user.id
      accessible.save(validate: false)
      allow_any_instance_of(Ticket::TicketFiltersController).to(receive(:privilege?).with(:manage_agents).and_return(false))
      params = { id: filter.id, name: ("#{filter.name} - #{Time.zone.now} Updated"), query_hash: get_presentable_query_hash(filter)[:query_hash], order_by: filter.data[:wf_order], order_type: filter.data[:wf_order_type] }
      put(:update, construct_params(params))
      assert_response(403)
    end
    it('update ticket filter name that created by someother user and with manage_agents privilege') do
      filter = create_ticket_filter(:visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
      user = add_test_agent(@account)
      filter.accessible.user_id = user.id
      filter.accessible.save(validate: false)
      params = { :id => filter.id, :name => ("#{filter.name} - #{Time.zone.now} Updated"), :query_hash => get_presentable_query_hash(filter)[:query_hash], :order_by => filter.data[:wf_order], :order_type => filter.data[:wf_order_type] }
      put(:update, construct_params(params))
      assert_response(200)
      result = parse_response(response.body).deep_symbolize_keys
      expect(result[:ticket_filter][:name]).to(eq(params[:name]))
    end
    it("update ticket filter name") do
      filter = create_ticket_filter
      params = { :id => filter.id, :name => ("#{filter.name} - #{Time.zone.now} Updated"), :query_hash => get_presentable_query_hash(filter)[:query_hash], :order_by => filter.data[:wf_order], :order_type => filter.data[:wf_order_type] }
      put(:update, construct_params(params))
      assert_response(200)
      result = parse_response(response.body).deep_symbolize_keys
      expect(result[:ticket_filter][:name]).to(eq(params[:name]))
    end
    it("update ticket filter visibility from only me to group agents") do
      filter = create_ticket_filter
      params = { :id => filter.id, :query_hash => get_presentable_query_hash(filter)[:query_hash], :order_by => filter.data[:wf_order], :order_type => filter.data[:wf_order_type], :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], :group_id => @account.groups.last.id }
      put(:update, construct_params(params))
      assert_response(200)
      result = parse_response(response.body).deep_symbolize_keys
      expect(result[:ticket_filter][:id]).to(eq(params[:id]))
      expect(result[:ticket_filter][:visibility]).to(eq(params[:visibility]))
      expect(result[:ticket_filter][:group_id]).to(eq(params[:group_id]))
    end
    it("update ticket filter query hash condition") do
      filter = create_ticket_filter
      old_query_hash = get_presentable_query_hash(filter)[:query_hash]
      new_query_hash = old_query_hash.concat([{ :condition => "priority", :operator => "is_in", :type => "default", :value => (["2", "3", "4"]) }, { :condition => "urgency", :operator => "is_in", :type => "default", :value => (["1", "2", "3"]) }])
      params = { :id => filter.id, :query_hash => new_query_hash, :order_by => filter.data[:wf_order], :order_type => filter.data[:wf_order_type] }
      put(:update, construct_params(params))
      assert_response(200)
      result = parse_response(response.body).deep_symbolize_keys
      expect(result[:ticket_filter][:id]).to(eq(params[:id]))
      expect((new_query_hash.map { |f| f[:condition] } - result[:ticket_filter][:query_hash].map { |f| f[:condition] }.uniq)).to(be_empty)
    end
    it("delete ticket filter with invalid filter id") do
      delete(:destroy, construct_params(:id => 99999999))
      assert_response(404)
    end
    it("delete default filter") do
      delete(:destroy, construct_params(:id => "all_tickets"))
      assert_response(403)
    end
    it('delete ticket filter that created by someother user and without manage_agents privilege') do
      user = add_test_agent(@account)
      filter = create_ticket_filter(user_id: user.id)
      allow_any_instance_of(Ticket::TicketFiltersController).to(receive(:privilege?).with(:manage_agents).and_return(false))
      delete(:destroy, construct_params(id: filter.id))
      assert_response(403)
    end
    it('delete ticket filter that created by someother user and with manage_agents privilege') do
      user = add_test_agent(@account)
      filter = create_ticket_filter(:user_id => user.id, :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
      delete(:destroy, construct_params(:id => filter.id))
      assert_response(204)
      expect(Helpdesk::Filters::CustomTicketFilter.find_by(:id => filter.id)).to(be_nil)
    end
    it("delete ticket filter") do
      filter = create_ticket_filter
      delete(:destroy, construct_params(:id => filter.id))
      assert_response(204)
      expect(Helpdesk::Filters::CustomTicketFilter.find_by(:id => filter.id)).to(be_nil)
    end
    it("make sure star filter preference is empty array for any new user") do
      user = add_test_agent(@account, :name => Faker::Name.name)
      expect(user.starred_ticket_filters).to(eq([]))
    end
    it("make star filter with invalid filter id") do
      put(:star, controller_params(:id => 999999))
      assert_response(404)
    end
    it("make star filter without filter visibility") do
      user = add_test_agent(@account)
      filter = create_ticket_filter(:user_id => user.id)
      put(:star, controller_params(:id => filter.id))
      assert_response(403)
    end
    it("do not starred hidden filter") do
      put(:star, controller_params(:id => "on_hold"))
      assert_response(400)
      match_json(request_error_pattern(:invalid_filter))
    end
    it("make star filter with default filter id") do
      old_star_filters = @agent.starred_ticket_filters
      put(:star, controller_params(:id => "all_tickets"))
      assert_response(200)
      new_star_filters = (old_star_filters << "all_tickets")
      result = parse_response(response.body).symbolize_keys
      expect((new_star_filters - result[:starred_ticket_filters])).to(be_empty)
      expect((new_star_filters - @agent.reload.starred_ticket_filters)).to(be_empty)
    end
    it("make star filter with valid filter id") do
      old_star_filters = @agent.starred_ticket_filters
      filter = get_ticket_filter
      put(:star, controller_params(:id => filter.id))
      assert_response(200)
      new_star_filters = (old_star_filters << filter.id)
      result = parse_response(response.body).symbolize_keys
      expect((new_star_filters - result[:starred_ticket_filters])).to(be_empty)
      expect((new_star_filters - @agent.reload.starred_ticket_filters)).to(be_empty)
    end
    it("make unstar filter with invalid filter id") do
      put(:unstar, controller_params(:id => 999999))
      assert_response(404)
    end
    it("make unstar filter without filter visibility") do
      user = add_test_agent(@account)
      filter = create_ticket_filter(:user_id => user.id)
      put(:unstar, controller_params(:id => filter.id))
      assert_response(403)
    end
    it("make unstar filter with default filter id") do
      old_star_filters = @agent.starred_ticket_filters
      @agent.starred_ticket_filters = (old_star_filters << "requested_by_me")
      @agent.save(validate: false)
      put(:unstar, controller_params(:id => "requested_by_me"))
      assert_response(200)
      result = parse_response(response.body).symbolize_keys
      expect(@agent.reload.starred_ticket_filters).not_to include('requested_by_me')
      expect((@agent.starred_ticket_filters - result[:starred_ticket_filters])).to(be_empty)
    end
    it("make unstar filter with valid filter id") do
      filter = create_ticket_filter
      old_star_filters = @agent.starred_ticket_filters
      @agent.starred_ticket_filters = (old_star_filters << filter.id)
      @agent.save(validate: false)
      put(:unstar, controller_params(:id => filter.id))
      assert_response(200)
      result = parse_response(response.body).symbolize_keys
      expect(@agent.reload.starred_ticket_filters).not_to include(filter.id)
      expect(result[:starred_ticket_filters]).to(eq(@agent.starred_ticket_filters))
    end
    it("should remove deleted filter ids if any from user preference before make star") do
      filter1 = create_ticket_filter
      filter2 = create_ticket_filter
      filter3 = create_ticket_filter
      filter4 = create_ticket_filter
      old_star_filters = @agent.starred_ticket_filters.dup
      new_star_filters = (((old_star_filters << filter1.id) << filter2.id) << filter3.id)
      @agent.starred_ticket_filters = new_star_filters
      @agent.save(validate: false)
      expect(@agent.reload.starred_ticket_filters).to(eq(new_star_filters))
      filter1.destroy
      filter3.destroy
      put(:star, controller_params(:id => filter4.id))
      assert_response(200)
      result = parse_response(response.body).symbolize_keys
      @agent.reload
      assert_includes(result[:starred_ticket_filters], filter4.id)
      assert_includes(@agent.starred_ticket_filters, filter2.id)
      expect(@agent.starred_ticket_filters).not_to include(filter1.id)
      expect(@agent.starred_ticket_filters).not_to include(filter3.id)
    end
    it("should remove deleted filter ids if any from user preference before make unstar") do
      filter1 = create_ticket_filter
      filter2 = create_ticket_filter
      filter3 = create_ticket_filter
      old_star_filters = @agent.starred_ticket_filters.dup
      new_star_filters = (((old_star_filters << filter1.id) << filter2.id) << filter3.id)
      @agent.starred_ticket_filters = new_star_filters
      @agent.save(validate: false)
      expect(@agent.reload.starred_ticket_filters).to(eq(new_star_filters))
      filter1.destroy
      filter2.destroy
      put(:unstar, controller_params(:id => filter3.id))
      assert_response(200)
      result = parse_response(response.body).symbolize_keys
      @agent.reload
      expect(@agent.starred_ticket_filters).not_to include(filter1.id)
      expect(@agent.starred_ticket_filters).not_to include(filter2.id)
      expect(@agent.starred_ticket_filters).not_to include(filter3.id)
      expect(result[:starred_ticket_filters]).to(eq(@agent.starred_ticket_filters))
    end
    it("create ticket filter with custom lookup field") do
      begin
        lookup_field = create_lookup_field
        post(:create, construct_params(ticket_lookup_filter_create_params(lookup_field)))
        assert_response(201)
      ensure
        lookup_field.destroy
      end
    end
    it("custom lookup field filter query hash") do
      begin
        lookup_field = create_lookup_field
        lookup_value = User.where(active: 1).first
        post(:create, construct_params(ticket_lookup_filter_create_params(lookup_field)))
        result = parse_response(response.body)
        expect(result['ticket_filter']['query_hash']).to(eq(
          [{
            'condition' => ::Ticket::ApiTicketHelper.display_name(lookup_field.name),
            'operator' => 'is_in',
            'value' => [lookup_value.id.to_s],
            'datasource' => lookup_field.field_options['data_source'].to_i,
            'type' => 'custom_field'
          }]
        ))
      ensure
        lookup_field.destroy
      end
    end

    it('custom lookup field filter query hash with unassigned filter') do
      begin
        allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
        test_bo = @account.business_objects.new.tap do |business_object|
          business_object.lego_entity_id = Faker::Number.number(digits: 6)
          business_object.title = Faker::Lorem.characters(number: 10)
          business_object.id_field = true
          business_object.last_updated_user_id = @account.users.first.id
          business_object.workspace_id = Workspace.primary_workspace_display_id
          business_object.save
        end
        bo_id = test_bo.id
        lookup_field = create_lookup_field(Workspace.primary_workspace_display_id, "bo_#{bo_id}", { bo_id: bo_id})
        create_ticket_field_mapping(@account.id, { workspace_id: Workspace.primary_workspace_display_id })
        Workspace.current.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.primary_workspace_display_id)
        Workspace.current.clear_ticket_fields_from_cache
        create_params = get_ticket_filter_params
        create_params[:query_hash] = [{
          condition: ::Ticket::ApiTicketHelper.display_name(lookup_field.name),
          operator: 'is_in', type: 'custom_field',
          value: [{ id: -1, name: '(empty)' }],
          datasource: lookup_field.field_options['data_source']
        },
        {condition: 'workspace_id', operator: 'is', type: 'default', value: '2' },
        {condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months'}]
        create_params[:workspace_id] = Workspace.primary_workspace_display_id
        post(:create, construct_params(create_params))
        assert_response(201)
      ensure
        lookup_field.destroy
      end
    end

    it('custom lookup field filter query hash with lookup filter') do
      begin
        allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
        allow(LookupFields::ViewHandler).to receive(:bo_value).and_return([{id: 1, value: 'lookup'}])
        test_bo = @account.business_objects.new.tap do |business_object|
          business_object.lego_entity_id = Faker::Number.number(digits: 6)
          business_object.title = Faker::Lorem.characters(number: 10)
          business_object.id_field = true
          business_object.last_updated_user_id = @account.users.first.id
          business_object.workspace_id = Workspace.primary_workspace_display_id
          business_object.save
        end
        bo_id = test_bo.id
        lookup_field = create_lookup_field(Workspace.primary_workspace_display_id, "bo_#{bo_id}", { bo_id: bo_id})
        create_ticket_field_mapping(@account.id, { workspace_id: Workspace.primary_workspace_display_id })
        Workspace.current.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.primary_workspace_display_id)
        Workspace.current.clear_ticket_fields_from_cache
        create_params = get_ticket_filter_params
        create_params[:query_hash] = [{
          condition: ::Ticket::ApiTicketHelper.display_name(lookup_field.name),
          operator: 'is_in', type: 'custom_field',
          value: [{ id: 1, name: 'lookup' }],
          datasource: lookup_field.field_options['data_source']
        },
        {condition: 'workspace_id', operator: 'is', type: 'default', value: '2' },
        {condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months'}]
        create_params[:workspace_id] = Workspace.primary_workspace_display_id
        post(:create, construct_params(create_params))
        assert_response(201)
      ensure
        lookup_field.destroy
      end
    end

    it("create ticket filter with custom lookup field invalid query") do
      params = get_ticket_filter_params
      params[:query_hash] = [{ :condition => "field_name", :operator => "is_in", :type => "custom_field", :value => ([{ :id => 1, :value => "sample@freshservice.com" }]), :datasource => 9999 }]
      post(:create, construct_params(params))
      assert_response(400)
    end

    it 'Custom filter save with basic filter and update adv filter with decimal and number fields' do
      Account.current.workspaces.find_by(primary: true).make_current
      params = get_ticket_filter_params
      params[:workspace_id] = Workspace.primary_workspace_display_id
      params[:query_hash] = [{ condition: 'created_at', operator: 'is_greater_than', type: 'default', value: ({ from: '01 Aug, 2023', to: '05 Aug, 2024' }) }]
      post(:create, construct_params(params))
      Account.current.workspaces.find_by(primary: true).make_current
      assert_response(201)
      result = parse_response(response.body)['ticket_filter']
      Account.current.clear_all_ticket_custom_fields
      Workspace.current.clear_all_ticket_custom_fields
      # Deterministic names — Faker collisions can reuse decimal/number ticket_fields and break nested filter validation.
      uniq = SecureRandom.hex(4)
      decimal_field = create_custom_field("flt_dec_#{uniq}", 'decimal')
      number_field = create_custom_field("flt_num_#{uniq}", 'number')
      dependent_field_labels = ["flt_nest_a_#{uniq}", "flt_nest_b_#{uniq}", "flt_nest_c_#{uniq}"]
      custom_nested_field = create_dependent_custom_field(dependent_field_labels)
      decimal_field_name = ::Ticket::ApiTicketHelper.display_name(decimal_field.name)
      number_field_name = ::Ticket::ApiTicketHelper.display_name(number_field.name)
      nested_field_name = Ticket::ApiTicketHelper.display_name(custom_nested_field.name)
      all_ticket_custom_fields_value = Workspace.current.all_ticket_custom_fields.each { |field| field.update(workspace_id: Workspace.current.display_id) }
      allow_any_instance_of(Workspace).to receive(:all_ticket_custom_fields).and_return(all_ticket_custom_fields_value)
      adv_params = {
        name: result['name'],
        order_by: ::Ticket::ApiTicketConstants::ORDER_BY.last,
        order_type: ::Ticket::ApiTicketConstants::ORDER_TYPE.first,
        visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
        advanced_query_hash: { all: [
          { condition: decimal_field_name, operator: 'is_greater_than_or_equal', value: '1', type: 'custom_field' },
          { condition: number_field_name, operator: 'is_greater_than_or_equal', value: '1', type: 'custom_field' },
          { condition: nested_field_name, operator: 'is_in', value: [dependent_field_labels[0]], type: 'custom_field' }
        ]}
      }
      adv_params[:id] = result['id']
      put(:update, construct_params(adv_params))
      assert_response(200)
    end

    private
    def compare_backward_compatibility_result(result)
      status_hash = result[:query_hash].detect { |hsh| (hsh[:condition] == "status") }
      assert_equal("is_in", status_hash[:operator])
      assert_instance_of(Array, status_hash[:value])
      status_hash = result[:query_hash].detect { |hsh| (hsh[:condition] == "category") }
      assert_equal("is", status_hash[:operator])
      assert_instance_of(String, status_hash[:value])
    end
    def get_expected_result(id)
      expected_query_hash = Helpdesk::Filters::CustomTicketFilter.get_query_hash(id)
      Ticket::TicketFilterQueryHash.new(expected_query_hash).to_json.deep_symbolize_keys[:query_hash]
    end
  end
end
