# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Board::BoardsController, type: :controller, v2_controller: true do
  include ::Board::CommonBoardMethods
  include ::Board::TicketBoardsTestHelper
  include ::WorkspaceHelper
  include(::Ticket::TicketFieldsTestHelper)

  before do
    setup
    common_setup
  end
  after do
    stub_public_api
  end
  def common_setup
    create_ticket_board
    @account.reload
    stub_private_api
  end

  def get_board(model_class_name)
    @account.boards.where(model_class_name: model_class_name).last
  end
  def get_user_without_manage_tickets_privilege
    role = create_role(name: Faker::Name.name, privilege_list: (%w[publish_solution delete_solution]), modules_scope: ({ 'solutions_scope' => '15' }))
    add_agent(@account, name: Faker::Name.name, active: 1, role_ids: ([role.id]))
  end
  it 'get list of all ticket boards' do
    get(:index, params: controller_params({})[:params])
    assert_response(200)
    result = parse_response(response.body).deep_symbolize_keys
    all_db_board_names = get_db_ticket_board_names(@agent)
    all_response_board_names = result[:boards].map { |board| board[:name] }
    expect((all_response_board_names - all_db_board_names)).to(be_empty)
  end
  it 'get list of all ticket boards with logged in by manage tickets privilege user' do
    role = create_role(name: Faker::Name.name, privilege_list: (['manage_tickets']), modules_scope: ({ 'tickets_scope' => '0' }))
    user = add_agent(@account, name: Faker::Name.name, active: 1, role_ids: ([role.id]))
    create_ticket_board(user_id: user.id)
    @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
    get(:index, params: controller_params({})[:params])
    assert_response(200)
    result = parse_response(response.body).deep_symbolize_keys
    all_db_board_names = get_db_ticket_board_names(user)
    all_response_board_names = result[:boards].map { |board| board[:name] }
    expect((all_response_board_names - all_db_board_names)).to(be_empty)
  end
  it 'show board with invalid board id' do
    get(:show, params: controller_params(id: 999999)[:params])
    assert_response(404)
  end
  it 'show board without board visibility' do
    primary_workspace = Workspace.primary_workspace
    test_role = create_role(name: Faker::Name.name, privilege_list: (['manage_tickets']), modules_scope: ({ 'tickets_scope' => '0' }))
    ws_info = {
      workspace_info: [
        { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] },
        { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    agent = add_test_esm_agent(@account, ws_info)
    log_in(agent)
    board = create_ticket_board
    @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(agent.single_access_token, 'X')
    get(:show, params: controller_params({id: board.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID})[:params])
    assert_response(404)
  end
  it 'show board with board visibility' do
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    board = create_ticket_board.reload
    get(:show, params: controller_params(id: board.id)[:params])
    assert_response(200)
    match_json(ticket_board_pattern(board: board, meta: true))
  end
  it 'show board for default board' do
    id = 'my_board'
    destroy_default_board(id)
    expected_custom_config = default_board_initial_column_config
    get(:show, params: controller_params(id: id)[:params])
    assert_response(200)
    result = parse_response(response.body).deep_symbolize_keys
    result = result[:board]
    expect(result[:id]).to(eq(id))
    expect(result[:name]).to(eq('My Board'))
    expect(result[:default]).to(eq(true))
    expect(result[:query_hash]).to(eq(Board::TicketBoardsTestHelper::DEFAULT_BOARD_QUERY_HASH[id]))
    expect(result[:order_by]).to(eq('created_at'))
    expect(result[:order_type]).to(eq('desc'))
    expect(result[:wip_limit]).to(eq(expected_custom_config[:wip_limit]))
    expect(result[:column_order]).to(eq(expected_custom_config[:column_order]))
    expect(result[:custom_sort]).to(eq(expected_custom_config[:custom_sort]))
  end
  it 'show board with column order set' do
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    column_order = @account.ticket_statuses.select(:status_id).reverse.map { |s| s.status_id }
    board = create_ticket_board(column_order: column_order).reload
    get(:show, params: controller_params(id: board.id)[:params])
    assert_response(200)
    match_json(ticket_board_pattern(board: board, meta: true))
  end
  it 'create board without params' do
    post(:create, params: construct_params({})[:params])
    assert_response(400)
    match_json([bad_request_error_pattern(:name, :missing_field), bad_request_error_pattern(:visibility, :missing_field)])
  end
  it 'create board with any random params' do
    params = { test1: 'sample1', test2: 'sample2' }
    post(:create, params: construct_params(params)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern(:test1, :invalid_field, message: 'Unexpected/invalid field in request'), bad_request_error_pattern(:test2, :invalid_field, message: 'Unexpected/invalid field in request')])
  end
  it 'create board with unsupported ticket fields' do
    params = { subject: 'sample ticket', display_id: 1 }
    post(:create, params: construct_params(params)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern(:subject, :invalid_field, message: 'Unexpected/invalid field in request'), bad_request_error_pattern(:display_id, :invalid_field, message: 'Unexpected/invalid field in request')])
  end
  it 'create board with invalid data type' do
    params = { name: 12345, query_hash: "condition: responder_id, operator: is_in, type: default, value: '1,2,3'", visibility: ([1, 2, 3]), group_id: -2, wip_limit: 3, column_order: 'Desc' }
    post(:create, params: construct_params(params)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern(:name, :datatype_mismatch, expected_data_type: (String), given_data_type: (Integer), prepend_msg: :input_received), bad_request_error_pattern(:query_hash, :datatype_mismatch, expected_data_type: (Array), given_data_type: (String), prepend_msg: :input_received), bad_request_error_pattern(:visibility, :datatype_mismatch, expected_data_type: 'Positive Integer', given_data_type: (Array), prepend_msg: :input_received), bad_request_error_pattern(:group_id, :datatype_mismatch, expected_data_type: 'Positive Integer', code: :invalid_value), bad_request_error_pattern(:wip_limit, :datatype_mismatch, expected_data_type: (Array), given_data_type: (Integer), prepend_msg: :input_received), bad_request_error_pattern(:column_order, :datatype_mismatch, expected_data_type: (Array), given_data_type: (String), prepend_msg: :input_received)])
  end
  it 'create board without query hash condition' do
    params = get_ticket_board_params
    (params[:query_hash] << { operator: 'is_in', type: 'default', value: (%w[1 2]) })
    post(:create, params: construct_params(params)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern("query_hash[#{3}]", nil, append_msg: 'condition: This field cannot be empty', code: :invalid_value)])
  end
  it 'create board without query hash operator' do
    params = get_ticket_board_params
    (params[:query_hash] << { condition: 'responder_id', type: 'default', value: (%w[1 2]) })
    post(:create, params: construct_params(params)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern("query_hash[#{3}]", nil, append_msg: 'operator: This field cannot be empty', code: :invalid_value)])
  end
  it 'create board without query hash value' do
    params = get_ticket_board_params
    (params[:query_hash] << { condition: 'responder_id', operator: 'is_in', type: 'default' })
    post(:create, params: construct_params(params)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern("query_hash[#{3}]", nil, append_msg: 'value: This field cannot be empty', code: :invalid_value)])
  end
  it 'create board with invalid query hash condition' do
    params = get_ticket_board_params
    (params[:query_hash] << { condition: 'subject', operator: 'is_in', type: 'default', value: (%w[1 2]) })
    post(:create, params: construct_params(params)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern("query_hash[#{3}]", nil, append_msg: 'condition: is invalid', code: :invalid_value)])
  end
  it 'create board with invalid query hash operator' do
    params = get_ticket_board_params
    (params[:query_hash] << { condition: 'responder_id', operator: 'equal_to', type: 'default', value: (%w[1 2]) })
    post(:create, params: construct_params(params)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern("query_hash[#{3}]", nil, append_msg: ("operator: It should be one of these values: '#{Ticket::TicketFilterConstants.all_operators.join(",")}'"), code: :invalid_value)])
  end
  it 'create board with invalid query hash type' do
    params = get_ticket_board_params
    (params[:query_hash] << { condition: 'responder_id', operator: 'is_in', type: 'default & custom', value: (%w[1 2]) })
    post(:create, params: construct_params(params)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern("query_hash[#{3}]", nil, append_msg: ("type: It should be one of these values: '#{Ticket::TicketFilterConstants.query_type_options.join(",")}'"), code: :invalid_value)])
  end
  it 'create board with visibility only me but passing group id also' do
    params = get_ticket_board_params
    params[:group_id] = @account.groups.last.id
    post(:create, params: construct_params(params)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern(:group_id, nil, append_msg: 'must be blank', code: :invalid_value)])
  end
  it 'create board with visibility group agents and invalid group id' do
    params = get_ticket_board_params
    params[:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents]
    params[:group_id] = 99999999
    post(:create, params: construct_params(params)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern(:group_id, nil, append_msg: I18n.t('cmdb.contract.invalid_group_id'), code: :invalid_value)])
  end
  it 'create board with visibility group agents without group id' do
    params = get_ticket_board_params
    params[:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents]
    post(:create, params: construct_params(params)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern(:group_id, :missing_field)])
  end
  it 'create board with invalid visibility' do
    visibility_list = Admin::UserAccess::VISIBILITY_NAMES_BY_KEY.keys.join(',')
    params = get_ticket_board_params
    params[:visibility] = (Admin::UserAccess::VISIBILITY_NAMES_BY_KEY.keys.last + 1)
    post(:create, params: construct_params(params)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern(:visibility, :not_included, list: visibility_list, code: :invalid_value)])
  end
  it 'create board with invalid column order' do
    params = get_ticket_board_params
    params[:column_order] = [-1, 0]
    post(:create, params: construct_params(params)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern_with_nested_field(:column_order, '[0]', nil, append_msg: 'It should be of type Positive Integer', code: :invalid_value)])
  end
  it 'create board with invalid wip limit' do
    params = get_ticket_board_params
    params[:wip_limit] = [{ column_id: -2, limit: 100 }, { column_id: 3, limit: 0 }]
    post(:create, params: construct_params(params)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern(:wip_limit, nil, append_msg: 'invalid_wip_limit', code: :invalid_wip_limit)])
  end
  it 'board create errors' do
    begin
      (allow_any_instance_of(Board::TicketBoard).to receive(:save).and_return(false)
       allow_any_instance_of(Board::TicketBoard).to receive(:errors).and_return(id: 'Cannot be negative')
       params = get_ticket_board_params
       post(:create, params: construct_params(params)[:params])
       assert_response(400))
    ensure

    end
  end
  it 'create ticket board without manage tickets privilege' do
    params = get_ticket_board_params
    @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(get_user_without_manage_tickets_privilege.single_access_token, 'X')
    post(:create, params: construct_params(params)[:params])
    assert_response(403)
  end
  it 'create ticket board' do
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    stub_public_api
    create_dropdown_field
    params = get_ticket_board_params
    post(:create, params: construct_params(params)[:params])
    assert_response(201)
    match_json(ticket_board_pattern(board: Account.current.ticket_boards.last))
  end
  it 'create board with extra query hash fields' do
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    params = get_ticket_board_params
    (params[:query_hash] << { condition: 'ticket_type', operator: 'is_in', type: 'default', value: (['Incident']), label: 'default', name: 'default' })
    post(:create, params: construct_params(params)[:params])
    assert_response(201)
    match_json(ticket_board_pattern(board: Account.current.ticket_boards.last, meta: true))
  end
  it 'create ticket board esm' do
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    ws = Workspace.where.not(display_id: (Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)).first.make_current
    workspace_id = ws.display_id
    create_dropdown_field(workspace_id: workspace_id)
    params = get_ticket_board_params
    params.merge!(workspace_id: workspace_id)
    post(:create, params: construct_params(params)[:params])
    assert_response(201)
    match_json(ticket_board_pattern(board: Account.current.ticket_boards.last, meta: true))
  end
  it 'create ticket board with all agents visibility' do
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    params = get_ticket_board_params
    params[:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]
    post(:create, params: construct_params(params)[:params])
    assert_response(201)
    match_json(ticket_board_pattern(board: Account.current.ticket_boards.last, meta: true))
  end
  it 'create ticket board with group agents visibility' do
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    params = get_ticket_board_params
    params[:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents]
    params[:group_id] = @account.groups.sample.id
    agent_role = @account.roles.find_by(name: (SpecConstants::AGENT))
    add_agent(@account, group_id: params[:group_id], role_ids: ([agent_role.id]), privileges: agent_role.privileges)
    post(:create, params: construct_params(params)[:params])
    assert_response(201)
    match_json(ticket_board_pattern(board: Account.current.ticket_boards.last, meta: true))
  end
  it 'create board with parent id' do
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    board = create_ticket_board
    column_id = @account.ticket_statuses.sample.status_id
    tickets = @account.tickets.select(:display_id).limit(10)
    board.columns.create(column_id: column_id, card_order: (tickets.map { |t| t.display_id }))
    params = get_ticket_board_params
    params[:parent_id] = board.id
    post(:create, params: construct_params(params)[:params])
    assert_response(201)
    result = parse_response(response.body)
    match_json(ticket_board_pattern(board: Account.current.ticket_boards.last, meta: true))
    expect(result['board']['custom_sort']).to(eq(true))
  end
  it 'create board with parent id as a default board' do
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    @agent.make_current
    board = (User.current.agent.default_boards.find_by(name: 'my_board') or seed_default_ticket_board('my_board'))
    unless board.columns.any? then
      column_id = @account.ticket_statuses.sample.status_id
      tickets = @account.tickets.select(:display_id).limit(10)
      board.columns.create(column_id: column_id, card_order: (tickets.map { |t| t.display_id }))
    end
    params = get_ticket_board_params
    params[:parent_id] = board.name
    post(:create, params: construct_params(params)[:params])
    assert_response(201)
    result = parse_response(response.body)
    match_json(ticket_board_pattern(board: Account.current.ticket_boards.last, meta: true))
    expect(result['board']['custom_sort']).to(eq(true))
  end
  it 'create ticket board without manage_agents privilege' do
    begin
      (params = get_ticket_board_params
       params[:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]
       allow_any_instance_of(Board::BoardsController).to receive(:privilege?).with(:manage_agents).and_return(false)
       post(:create, params: construct_params(params)[:params])
       expect(Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]).to(eq(JSON.parse(response.body)['board']['visibility'])))
    ensure

    end
  end
  it 'update ticket board with invalid board id' do
    put(:update, params: construct_params(id: 99999999)[:params])
    assert_response(404)
  end
  it 'board update errors' do
    begin
      (allow_any_instance_of(Board::TicketBoard).to receive(:save).and_return(false)
       allow_any_instance_of(Board::TicketBoard).to receive(:errors).and_return(id: 'Cannot be negative')
       board = get_board('Helpdesk::Ticket')
       params = { id: board.id, name: ("#{board.name} - #{Time.zone.now} Updated") }
       put(:update, params: construct_params(params)[:params])
       assert_response(400))
    ensure

    end
  end

  shared_examples 'msp_ws_multi_select' do
    context 'when msp_ws_multi_select is enabled' do
      before do
        @account.enable_msp_ws_multi_select!
      end

      after do
        @account.clear_msp_ws_multi_select!
      end

      describe '#create' do
        let(:params) { get_ticket_board_params }
        let(:workspaces) { Array.new(3) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it]) } }
        let(:workspace_filter_value) { workspaces.map { |w| { id: w.display_id } } }

        before do
          params[:query_hash] = params[:query_hash].map(&:stringify_keys)
          params[:query_hash] << { 'condition' => 'workspace_id', 'operator' => 'is_in', 'type' => 'default', 'value' => workspace_filter_value }
          params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          params[:visibility] = visibility
        end

        context 'when visibility is all_agents' do
          let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] }

          it 'should create the ticket board' do
            post(:create, params: construct_params(params)[:params])
            expect(response).to have_http_status(:created)
            match_json(ticket_board_pattern(board: Account.current.ticket_boards.last, meta: true))
          end
        end

        context 'when visibility is multi_workspace_agents' do
          let(:visibility) { Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents] }

          it 'should create the ticket board' do
            post(:create, params: construct_params(params)[:params])
            expect(response).to have_http_status(:created)
            match_json(ticket_board_pattern(board: Account.current.ticket_boards.last, meta: true))
          end
        end
      end

      describe '#update' do
        let(:board) { create_ticket_board }
        let(:params) { { id: board.id, name: ("#{board.name} - #{Time.zone.now} Updated") } }

        it 'should update the ticket board' do
          put(:update, params: construct_params(params)[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response['board']['name']).to eq(params[:name])
        end
      end
    end
  end

  context 'when account is in ITSM' do
    include_examples 'msp_ws_multi_select'
  end

  context 'when account is in MSP', account_mode: :msp do
    include_examples 'msp_ws_multi_select'
  end

  it 'default board update with restricted params' do
    params = { id: 'my_board', name: 'new_tickets', query_hash: get_ticket_board_params[:query_hash], visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], group_id: @account.groups.sample.id }
    put(:update, params: construct_params(params)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern(:name, :invalid_field, message: 'Unexpected/invalid field in request'), bad_request_error_pattern(:query_hash, :invalid_field, message: 'Unexpected/invalid field in request'), bad_request_error_pattern(:visibility, :invalid_field, message: 'Unexpected/invalid field in request'), bad_request_error_pattern(:group_id, :invalid_field, message: 'Unexpected/invalid field in request')])
  end
  it 'update ticket board without manage tickets privilege' do
    board = get_board('Helpdesk::Ticket')
    @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(get_user_without_manage_tickets_privilege.single_access_token, 'X')
    params = { id: board.id, name: ("#{board.name} - #{Time.zone.now} Updated") }
    put(:update, params: construct_params(params)[:params])
    assert_response(403)
  end
  it 'update ticket board name that created by someother user and without manage_agents privilege' do
    board = get_board('Helpdesk::Ticket')
    user = add_test_agent(@account)
    board.accessible.user_id = user.id
    board.accessible.save(validate: false)
    allow_any_instance_of(User).to receive(:privilege?).with(:manage_tickets, nil, {options: {account_level_access: false, workspace_id: nil}}).and_return(false)
    params = { id: board.id, name: ("#{board.name} - #{Time.zone.now} Updated") }
    put(:update, params: construct_params(params)[:params])
    assert_response(403)
  end
  it 'update ticket board name that created by themselves and without manage_agents privilege' do
    board = create_ticket_board(visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
    user = add_test_agent(@account)
    board.accessible.user_id = user.id
    board.accessible.save(validate: false)
    log_in(user)
    @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
    allow_any_instance_of(User).to receive(:privilege?).with(:manage_tickets, nil, {options: {account_level_access: false, workspace_id: nil}}).and_return(true)
    allow_any_instance_of(User).to(receive(:privilege?).with(:manage_agents, any_args).and_return(true))
    params = { id: board.id, name: ("#{board.name} - #{Time.zone.now} Updated") }
    put(:update, params: construct_params(params)[:params])
    assert_response(200)
  end
  it 'fails to update ticket board name that is not created by themselves and without manage_agents privilege' do
    board = create_ticket_board(visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
    user = add_test_agent(@account)
    accessible = board.accessible
    accessible.user_id = user.id
    accessible.save(validate: false)
    allow_any_instance_of(User).to receive(:privilege?).with(:manage_tickets, nil, {options: {account_level_access: false, workspace_id: nil}}).and_return(true)
    allow_any_instance_of(User).to(receive(:privilege?).with(:manage_agents, any_args).and_return(false))
    params = { id: board.id, name: ("#{board.name} - #{Time.zone.now} Updated") }
    put(:update, params: construct_params(params)[:params])
    assert_response(403)
  end
  it 'update ticket board name that created by someother user and with manage_agents privilege' do
    board = create_ticket_board(visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
    user = add_test_agent(@account)
    board.accessible.user_id = user.id
    board.accessible.save(validate: false)
    params = { id: board.id, name: ("#{board.name} - #{Time.zone.now} Updated") }
    put(:update, params: construct_params(params)[:params])
    assert_response(200)
    result = parse_response(response.body).deep_symbolize_keys
    expect(result[:board][:name]).to(eq(params[:name]))
  end
  it 'update ticket board name' do
    board = get_board('Helpdesk::Ticket')
    params = { id: board.id, name: ("#{board.name} - #{Time.zone.now} Updated") }
    put(:update, params: construct_params(params)[:params])
    assert_response(200)
    result = parse_response(response.body).deep_symbolize_keys
    expect(result[:board][:name]).to(eq(params[:name]))
  end
  it 'update ticket board to default sort' do
    board = create_ticket_board
    column_id = @account.ticket_statuses.sample.status_id
    tickets = @account.tickets.select(:display_id).limit(10)
    board.columns.create(column_id: column_id, card_order: (tickets.map { |t| t.display_id }))
    params = { id: board.id, custom_sort: false }
    put(:update, params: construct_params(params)[:params])
    assert_response(200)
    result = parse_response(response.body).deep_symbolize_keys
    expect(result[:board][:custom_sort]).to(eq(params[:custom_sort]))
  end
  it 'update default ticket board to default sort' do
    @agent.make_current
    board = (User.current.agent.default_boards.find_by(name: 'my_board') or seed_default_ticket_board('my_board'))
    unless board.columns.any? then
      column_id = @account.ticket_statuses.sample.status_id
      tickets = @account.tickets.select(:display_id).limit(10)
      board.columns.create(column_id: column_id, card_order: (tickets.map { |t| t.display_id }))
    end
    params = { id: board.name, custom_sort: false }
    put(:update, params: construct_params(params)[:params])
    assert_response(200)
    result = parse_response(response.body).deep_symbolize_keys
    expect(result[:board][:custom_sort]).to(eq(params[:custom_sort]))
  end
  it 'update ticket board visibility from only me to group agents' do
    board = create_ticket_board
    params = { id: board.id, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], group_id: @account.groups_from_cache.sample.id }
    put(:update, params: construct_params(params)[:params])
    assert_response(200)
    result = parse_response(response.body).deep_symbolize_keys
    expect(result[:board][:id]).to(eq(params[:id]))
    expect(result[:board][:visibility]).to(eq(params[:visibility]))
    expect(result[:board][:group_id]).to(eq(params[:group_id]))
  end
  it 'update ticket board query hash condition' do
    board = create_ticket_board
    old_query_hash = get_presentable_query_hash(board)[:query_hash]
    new_query_hash = old_query_hash.concat([{ condition: 'priority', operator: 'is_in', type: 'default', value: (%w[2 3 4]) }, { condition: 'urgency', operator: 'is_in', type: 'default', value: (%w[1 2 3]) }])
    params = { id: board.id, query_hash: new_query_hash }
    put(:update, params: construct_params(params)[:params])
    assert_response(200)
    result = parse_response(response.body).deep_symbolize_keys
    expect(result[:board][:id]).to(eq(params[:id]))
    expect((new_query_hash.map { |f| f[:condition] } - result[:board][:query_hash].map { |f| f[:condition] }.uniq)).to(be_empty)
  end
  it 'update default ticket board' do
    params = { id: 'my_board', column_order: ([2, 4, 3]), wip_limit: ([{ column_id: 2, limit: 20 }, { column_id: 3, limit: 50 }]) }
    put(:update, params: construct_params(params)[:params])
    assert_response(200)
    result = parse_response(response.body).deep_symbolize_keys
    expect(result[:board][:id]).to(eq(params[:id]))
    expect(result[:board][:column_order]).to(eq(params[:column_order]))
    expect(result[:board][:wip_limit]).to(eq(params.deep_symbolize_keys[:wip_limit]))
  end
  it 'delete ticket board with invalid board id' do
    delete(:destroy, params: construct_params(id: 99999999)[:params])
    assert_response(404)
  end
  it 'delete ticket board that created by someother user and without manage_agents privilege' do
    begin
      (@agent.make_current
       user = add_test_agent(@account)
       board = create_ticket_board(user_id: user.id)
       allow_any_instance_of(Board::BoardsController).to receive(:privilege?).with(:manage_agents).and_return(false)
       delete(:destroy, params: construct_params(id: board.id)[:params])
       assert_response(404))
    ensure

    end
  end
  it 'delete default ticket board' do
    delete(:destroy, params: construct_params(id: 'my_board')[:params])
    assert_response(400)
    match_json([bad_request_error_pattern(:base, :undestroyable, message: 'Undestroyable')])
  end
  it 'board delete errors' do
    begin
      (allow_any_instance_of(Board::TicketBoard).to receive(:destroy).and_return(false)
       allow_any_instance_of(Board::TicketBoard).to receive(:errors).and_return(id: 'Cannot be negative')
       board = create_ticket_board
       delete(:destroy, params: construct_params(id: board.id)[:params])
       assert_response(500))
    ensure

    end
  end
  it 'delete ticket board that created by someother user and with manage_agents privilege' do
    @agent.make_current
    user = add_test_agent(@account)
    board = create_ticket_board(visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], user_id: user.id)
    delete(:destroy, params: construct_params(id: board.id)[:params])
    assert_response(204)
    expect(Wf::Filter.find_by(id: board.id)).to(be_nil)
  end
  it 'delete ticket board' do
    board = create_ticket_board
    delete(:destroy, params: construct_params(id: board.id)[:params])
    assert_response(204)
    expect(Wf::Filter.find_by(id: board.id)).to(be_nil)
  end
  it 'configure column without params' do
    board = get_board('Helpdesk::Ticket')
    post(:configure_column, params: construct_params(id: board.id)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern(:column_id, :missing_field), bad_request_error_pattern(:card_order, :missing_field)])
  end
  it 'configure column with random params' do
    board = get_board('Helpdesk::Ticket')
    post(:configure_column, params: construct_params(id: board.id, test1: 'sample_test', test2: 3)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern(:test1, :invalid_field, message: 'Unexpected/invalid field in request'), bad_request_error_pattern(:test2, :invalid_field, message: 'Unexpected/invalid field in request')])
  end
  it 'configure column with invalid data type' do
    board = get_board('Helpdesk::Ticket')
    post(:configure_column, params: construct_params(id: board.id, column_id: 'sample_test', last_loaded_entity: (['test']), card_order: 3)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern(:column_id, :datatype_mismatch, expected_data_type: 'Positive Integer', given_data_type: (String), prepend_msg: :input_received), bad_request_error_pattern(:last_loaded_entity, :datatype_mismatch, expected_data_type: 'Positive Integer', given_data_type: (Array), prepend_msg: :input_received), bad_request_error_pattern(:card_order, :datatype_mismatch, expected_data_type: (Array), given_data_type: (Integer), prepend_msg: :input_received)])
  end
  it 'configure column with card order size greater than max limit' do
    board = get_board('Helpdesk::Ticket')
    params = get_column_config_params(board)
    params[:card_order] = (1..(Board::Constants::CARD_ORDER_MAX_LIMIT + 1)).map { |n| n }
    post(:configure_column, params: construct_params(params)[:params])
    assert_response(400)
    match_json([bad_request_error_pattern(:card_order, nil, append_msg: ("It should only contain elements that have maximum of #{Board::Constants::CARD_ORDER_MAX_LIMIT} IDs"), code: :invalid_value)])
  end
  it 'configure column errors' do
    board = create_ticket_board
    params, column = get_column_config_params(board), board.columns.new
    allow(column).to receive(:errors).and_return(ActiveModel::Errors.new(column).tap { |e| e.add(:name, 'Cannot be negative') })
    allow_any_instance_of(Board::ColumnUtil).to receive(:set_card_order).and_return(column)
    post(:configure_column, params: construct_params(params)[:params])
    assert_response(400)
  end
  it 'configure column on existing card order errors' do
    board = create_ticket_board
    column_id = @account.ticket_statuses.sample.status_id
    tickets = @account.tickets.select(:display_id).limit(10)
    last_loaded_entity = tickets.last.display_id
    column = board.columns.create(column_id: column_id, card_order: (tickets.map { |t| t.display_id }))
    params = get_column_config_params(board, column_id: column_id, last_loaded_entity: last_loaded_entity)
    allow(column).to receive(:errors).and_return(ActiveModel::Errors.new(column).tap { |e| e.add(:name, 'Cannot be negative') })
    allow_any_instance_of(Board::ColumnUtil).to receive(:set_card_order).and_return(column)
    post(:configure_column, params: construct_params(params)[:params])
    assert_response(400)
  end
  it 'configure column' do
    board = create_ticket_board
    params = get_column_config_params(board)
    post(:configure_column, params: construct_params(params)[:params])
    assert_response(200)
  end
  it 'configure column for default board' do
    @agent.make_current
    board = (User.current.agent.default_boards.find_by(name: 'my_board') or seed_default_ticket_board('my_board'))
    params = get_column_config_params(board)
    params[:id] = board.name
    post(:configure_column, params: construct_params(params)[:params])
    assert_response(200)
  end
  it 'configure column on existing card order' do
    board = create_ticket_board
    column_id = @account.ticket_statuses.sample.status_id
    tickets = @account.tickets.select(:display_id).limit(10)
    last_loaded_entity = tickets.last.display_id
    board.columns.create(column_id: column_id, card_order: (tickets.map { |t| t.display_id }))
    params = get_column_config_params(board, column_id: column_id, last_loaded_entity: last_loaded_entity)
    post(:configure_column, params: construct_params(params)[:params])
    assert_response(200)
  end
  it 'configure column on existing card order without last loaded entity' do
    board = create_ticket_board
    column_id = @account.ticket_statuses.sample.status_id
    tickets = @account.tickets.select(:display_id).limit(10)
    board.columns.create(column_id: column_id, card_order: (tickets.map { |t| t.display_id }))
    params = get_column_config_params(board, column_id: column_id)
    post(:configure_column, params: construct_params(params)[:params])
    assert_response(200)
  end
  it 'configure column on existing card order with new last loaded entity' do
    board = create_ticket_board
    column_id = @account.ticket_statuses.sample.status_id
    tickets = @account.tickets.select(:display_id).limit(11)
    last_loaded_entity = tickets.last.display_id
    board.columns.create(column_id: column_id, card_order: (tickets.first((tickets.size - 1)).map { |t| t.display_id }))
    params = get_column_config_params(board, column_id: column_id, last_loaded_entity: last_loaded_entity)
    post(:configure_column, params: construct_params(params)[:params])
    assert_response(200)
  end
  it 'expect custom field filter to be saved and retrieved' do
    begin
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      Sidekiq::Testing.inline! do
        @ws = create_workspaces
        @ws.make_current
        select_list = 5.times.map { Faker::Lorem.word }
        selected_val = select_list[0]
        create_custom_field_dropdown('fssampletest', select_list, workspace_id: @ws[:display_id])
        board = create_ticket_board
        board[:workspace_id] = @ws[:display_id]
        board.save
        params = {id: board.id, query_hash: [{ value:[selected_val], condition: 'fssampletest', type: 'custom_field', operator: 'is_in' }]}
        put(:update, params: construct_params(params)[:params])
        res = JSON.parse(response.body)
        expect(res['board']['query_hash'][0]['value']).to eql([selected_val])
      end
    ensure
      @ws.destroy
    end
  end

  it 'expect custom field filter to be saved and retrieved using show method' do
    begin
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      Sidekiq::Testing.inline! do
        @ws = create_workspaces
        @ws.make_current
        select_list = 5.times.map { Faker::Lorem.word }
        selected_val = select_list[0]
        create_custom_field_dropdown('fssampletest', select_list, workspace_id: @ws[:display_id])
        board = create_ticket_board
        board[:workspace_id] = @ws[:display_id]
        board.save
        params = {id: board.id, query_hash: [{ value:[selected_val], condition: 'fssampletest', type: 'custom_field', operator: 'is_in' }]}
        put(:update, params: construct_params(params)[:params])

        get(:show, params: construct_params(id: board.id)[:params])
        res = JSON.parse(response.body)
        expect(res['board']['query_hash'][0]['value']).to eql([selected_val])
      end
    ensure
      @ws.destroy
    end
  end
end
