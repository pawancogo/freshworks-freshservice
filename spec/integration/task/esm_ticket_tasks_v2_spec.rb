# frozen_string_literal: true

RSpec.describe 'ESM Private API - Ticket Tasks', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentGroupApiHelper
  include Integration::Core::TicketApiHelper

  before_all do
    @account = make_account_current

    Itil::ItTaskForm.where(account_id: @account.id, module_id: 5).delete_all
    @account.reload
    @account.build_ticket_task_form(
      name: 'Ticket Task Form',
      fields: FormService::ItTaskFields.get_default_fields
    ).save!
    @account.reload
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }
  let_it_be(:it_agent_role) { Account.current.roles.find_by!(name: 'IT Agent') }

  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end
  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end
  let(:read_cookie_headers) do
    {
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end

  let(:group_agent) do
    create_and_activate_agent_user(
      headers: cookie_headers,
      email: "agent_#{SecureRandom.hex(6)}@freshservice.com",
      first_name: 'GroupAgent',
      roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
    )
  end

  let(:non_group_agent) do
    create_and_activate_agent_user(
      headers: cookie_headers,
      email: "agent_#{SecureRandom.hex(6)}@freshservice.com",
      first_name: 'NonGroupAgent',
      roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
    )
  end

  let(:group) do
    result = create_agent_group_v2(
      name: "group_#{SecureRandom.hex(4)}",
      members: [group_agent.id],
      headers: headers
    )
    ensure_created!(result, 'group', 'Agent group')
  end

  let(:ticket) do
    result = create_ticket(
      subject: "ticket_#{SecureRandom.hex(4)}",
      description: '<div>Test ticket for tasks</div>',
      email: "requester_#{SecureRandom.hex(4)}@freshservice.com",
      priority: 2,
      status: 2,
      group_id: group['id'],
      responder_id: group_agent.id,
      headers: headers
    )
    ensure_created!(result, 'ticket', 'Ticket')
  end

  let(:task_body) do
    {
      title: "task_#{SecureRandom.hex(4)}",
      description: "Test task description #{SecureRandom.hex(8)}",
      due_date: DateTime.now.strftime('%Y-%m-%dT%H:%M:%S'),
      status: 1,
      notify_before: 900,
      group_id: group['id'],
      owner_id: group_agent.id
    }
  end

  before do
    @account.make_current
  end

  def ensure_created!(result, key, resource_name)
    raise Integration::SetupError, "#{resource_name} creation failed (HTTP #{response.status}): #{response.body}" unless result.is_a?(Hash) && result[key]

    result[key]
  end

  def find_error(json, field_name)
    json['errors']&.find { |e| e['field'] == field_name } || {}
  end

  # ============================================================
  # CREATE
  # ============================================================
  describe 'create task endpoint' do
    it 'creates a task successfully', testID: '61631189' do
      result = create_private_ticket_task(ticket_id: ticket['id'], body: task_body, headers: cookie_headers)

      expect(response).to have_http_status(:created)
      aggregate_failures do
        expect(result.dig('task', 'status')).to eq(task_body[:status])
        expect(result.dig('task', 'due_date')).to be_present
        expect(result.dig('task', 'title')).to eq(task_body[:title])
        expect(result.dig('task', 'human_display_id')).to include("TSK-#{result.dig('task', 'id')}")
        expect(result.dig('task', 'agent', 'id')).to eq(task_body[:owner_id])
        expect(result.dig('task', 'description')).to eq(task_body[:description])
        expect(result.dig('task', 'group', 'id')).to eq(task_body[:group_id])
      end
    end

    it 'returns 400 when due_date format is invalid', testID: '61631190' do
      body = { title: 'Task for Private API', due_date: DateTime.now.strftime('%H-%d-%yT%Ym:%d:%S') }
      create_private_ticket_task(ticket_id: ticket['id'], body: body, headers: cookie_headers)

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      error = find_error(json, 'due_date')
      expect(error['message']).to eq("It should be a valid date in the 'combined date and time ISO8601' format")
      expect(error['code']).to eq('invalid_date_params')
    end

    it 'returns 400 when notify_before value is invalid', testID: '61631191' do
      body = { title: 'Task for Private API', notify_before: 1_234_567_890 }
      create_private_ticket_task(ticket_id: ticket['id'], body: body, headers: cookie_headers)

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      error = find_error(json, 'notify_before')
      expect(error['message']).to eq("It should be one of these values: '0,900,1800,2700,3600,7200'")
      expect(error['code']).to eq('invalid_value')
    end

    it 'returns 400 when status value is invalid', testID: '61631192' do
      body = { title: 'Task for Private API', status: 9 }
      create_private_ticket_task(ticket_id: ticket['id'], body: body, headers: cookie_headers)

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      error = find_error(json, 'status')
      expect(error['message']).to eq("It should be one of these values: '1,2,3,4'")
      expect(error['code']).to eq('invalid_value')
    end

    it 'returns 400 when title is missing', testID: '61631193' do
      body = { description: 'Test task description' }
      create_private_ticket_task(ticket_id: ticket['id'], body: body, headers: cookie_headers)

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      error = find_error(json, 'title')
      expect(error['message']).to eq('This field cannot be empty')
      expect(error['code']).to eq('missing_field')
    end

    it 'returns 404 when ticket_id is invalid', testID: '61631194' do
      create_private_ticket_task(ticket_id: 897_278_766_790_900, body: task_body, headers: cookie_headers)

      expect(response).to have_http_status(:not_found)
    end

    it 'returns 400 when group_id and owner_id are invalid strings', testID: '61631195' do
      body = { title: 'Task for Private API', group_id: 'invalid', owner_id: 'invalid' }
      create_private_ticket_task(ticket_id: ticket['id'], body: body, headers: cookie_headers)

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      aggregate_failures do
        owner_error = find_error(json, 'owner_id')
        expect(owner_error['message']).to eq('The value provided is of type String.It should be of type Positive Integer')
        expect(owner_error['code']).to eq('datatype_mismatch')

        group_error = find_error(json, 'group_id')
        expect(group_error['message']).to eq('The value provided is of type String.It should be of type Positive Integer')
        expect(group_error['code']).to eq('datatype_mismatch')
      end
    end

    it 'returns 400 when owner_id does not belong to group_id', testID: '61631196' do
      body = { title: 'Task for Private API', group_id: group['id'], owner_id: non_group_agent.id }
      create_private_ticket_task(ticket_id: ticket['id'], body: body, headers: cookie_headers)

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      error = find_error(json, 'agent_id_and_group_id')
      expect(error['message']).to eq('Not a valid agent-group combination')
      expect(error['code']).to eq('invalid_value')
    end

    it 'returns 400 when group_id and owner_id do not exist', testID: '61631197' do
      body = { title: 'Task for Private API', group_id: 12_345_678_900, owner_id: 12_345_678_900 }
      create_private_ticket_task(ticket_id: ticket['id'], body: body, headers: cookie_headers)

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      aggregate_failures do
        owner_error = find_error(json, 'owner_id')
        expect(owner_error['message']).to eq('Not a valid Agent ID')
        expect(owner_error['code']).to eq('invalid_value')

        group_error = find_error(json, 'group_id')
        expect(group_error['message']).to eq('Not a valid Group ID.')
        expect(group_error['code']).to eq('invalid_value')
      end
    end

    it 'returns 400 when all fields have mismatched datatypes', testID: '61631198' do
      body = {
        title: 1,
        description: 2,
        due_date: '12345',
        status: 'abcd',
        notify_before: 'efgh',
        group_id: 'ijkl',
        owner_id: 'mnop'
      }
      create_private_ticket_task(ticket_id: ticket['id'], body: body, headers: cookie_headers)

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      aggregate_failures do
        title_err = find_error(json, 'title')
        expect(title_err['message']).to eq('The value provided is of type Integer.It should be of type String')
        expect(title_err['code']).to eq('datatype_mismatch')

        desc_err = find_error(json, 'description')
        expect(desc_err['message']).to eq('The value provided is of type Integer.It should be of type String')
        expect(desc_err['code']).to eq('datatype_mismatch')

        notify_err = find_error(json, 'notify_before')
        expect(notify_err['message']).to eq('The value provided is of type String.It should be of type Positive Number')
        expect(notify_err['code']).to eq('datatype_mismatch')

        owner_err = find_error(json, 'owner_id')
        expect(owner_err['message']).to eq('The value provided is of type String.It should be of type Positive Integer')
        expect(owner_err['code']).to eq('datatype_mismatch')

        group_err = find_error(json, 'group_id')
        expect(group_err['message']).to eq('The value provided is of type String.It should be of type Positive Integer')
        expect(group_err['code']).to eq('datatype_mismatch')

        status_err = find_error(json, 'status')
        expect(status_err['message']).to eq('The value provided is of type String.It should be of type Positive Integer')
        expect(status_err['code']).to eq('datatype_mismatch')

        date_err = find_error(json, 'due_date')
        expect(date_err['message']).to eq("It should be a valid date in the 'combined date and time ISO8601' format")
        expect(date_err['code']).to eq('invalid_date_params')
      end
    end
  end

  # ============================================================
  # LIST
  # ============================================================
  describe 'list tasks endpoint' do
    before do
      @list_ticket = ensure_created!(
        create_ticket(
          subject: "ticket_#{SecureRandom.hex(4)}",
          description: '<div>Test ticket for list</div>',
          email: "requester_#{SecureRandom.hex(4)}@freshservice.com",
          priority: 2, status: 2,
          group_id: group['id'],
          responder_id: group_agent.id,
          headers: headers
        ),
        'ticket', 'Ticket for listing'
      )

      open_task = create_private_ticket_task(
        ticket_id: @list_ticket['id'],
        body: task_body,
        headers: cookie_headers
      )
      @open_task_id = ensure_created!(open_task, 'task', 'Open task')['id']

      in_progress_body = task_body.merge(status: 2)
      ip_task = create_private_ticket_task(
        ticket_id: @list_ticket['id'],
        body: in_progress_body,
        headers: cookie_headers
      )
      @in_progress_task_id = ensure_created!(ip_task, 'task', 'In-progress task')['id']

      closed_body = task_body.merge(status: 3)
      closed_task = create_private_ticket_task(
        ticket_id: @list_ticket['id'],
        body: closed_body,
        headers: cookie_headers
      )
      @closed_task_id = ensure_created!(closed_task, 'task', 'Closed task')['id']
    end

    it 'lists tasks filtered by status', testID: '61631199' do
      open_result = list_private_ticket_tasks(
        ticket_id: @list_ticket['id'],
        status: 'open_or_inprogress',
        per_page: 2, page: 1,
        headers: read_cookie_headers
      )

      expect(response).to have_http_status(:ok)
      open_task_ids = open_result['tasks'].map { |t| t['id'] }
      expect(open_task_ids).to include(@open_task_id)
      expect(open_task_ids).to include(@in_progress_task_id)

      closed_result = list_private_ticket_tasks(
        ticket_id: @list_ticket['id'],
        status: 'closed',
        per_page: 1, page: 1,
        headers: read_cookie_headers
      )

      expect(response).to have_http_status(:ok)
      closed_task_ids = closed_result['tasks'].map { |t| t['id'] }
      expect(closed_task_ids).to include(@closed_task_id)
    end

    it 'returns 400 when status filter value is invalid', testID: '61631200' do
      list_private_ticket_tasks(
        ticket_id: @list_ticket['id'],
        status: 'open',
        per_page: 2, page: 1,
        headers: read_cookie_headers
      )

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      error = find_error(json, 'status')
      expect(error['message']).to eq("It should be one of these values: 'open_or_inprogress,closed,unresolved'")
      expect(error['code']).to eq('invalid_value')
    end

    it 'returns 404 when ticket_id is invalid', testID: '61631201' do
      list_private_ticket_tasks(
        ticket_id: 9_998_787_665_345,
        headers: read_cookie_headers
      )

      expect(response).to have_http_status(:not_found)
    end
  end

  # ============================================================
  # VIEW / SHOW
  # ============================================================
  describe 'view task endpoint' do
    before do
      result = create_private_ticket_task(ticket_id: ticket['id'], body: task_body, headers: cookie_headers)
      @view_task = ensure_created!(result, 'task', 'Task for viewing')
    end

    it 'views a task successfully', testID: '61631202' do
      result = get_private_ticket_task(
        ticket_id: ticket['id'],
        task_id: @view_task['id'],
        headers: read_cookie_headers
      )

      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(result.dig('task', 'status')).to eq(task_body[:status])
        expect(result.dig('task', 'due_date')).to be_present
        expect(result.dig('task', 'title')).to eq(task_body[:title])
        expect(result.dig('task', 'human_display_id')).to include("TSK-#{@view_task['id']}")
        expect(result.dig('task', 'agent', 'id')).to eq(task_body[:owner_id])
        expect(result.dig('task', 'description')).to eq(task_body[:description])
        expect(result.dig('task', 'group', 'id')).to eq(task_body[:group_id])
      end
    end

    it 'returns 404 when ticket_id is invalid', testID: '61631203' do
      get_private_ticket_task(
        ticket_id: 9_998_787_665_345,
        task_id: @view_task['id'],
        headers: read_cookie_headers
      )

      expect(response).to have_http_status(:not_found)
    end

    it 'returns 404 when task_id is invalid', testID: '61631204' do
      get_private_ticket_task(
        ticket_id: ticket['id'],
        task_id: 9_998_989_738_665,
        headers: read_cookie_headers
      )

      expect(response).to have_http_status(:not_found)
    end
  end

  # ============================================================
  # UPDATE
  # ============================================================
  describe 'update task endpoint' do
    it 'updates task status successfully', testID: '61631205' do
      task = ensure_created!(
        create_private_ticket_task(ticket_id: ticket['id'], body: task_body, headers: cookie_headers),
        'task', 'Task for update'
      )

      result = update_private_ticket_task(
        ticket_id: ticket['id'],
        task_id: task['id'],
        body: { status: 2 },
        headers: cookie_headers
      )

      expect(response).to have_http_status(:ok)
      expect(result.dig('task', 'status')).to eq(2)
    end

    it 'returns 400 when description is set to nil', testID: '61631206' do
      task = ensure_created!(
        create_private_ticket_task(ticket_id: ticket['id'], body: task_body, headers: cookie_headers),
        'task', 'Task for nil description update'
      )

      body = {
        title: 'Task for Private API Update',
        description: nil,
        due_date: DateTime.now.strftime('%Y-%m-%dT%H:%M:%S'),
        status: 1,
        notify_before: 900,
        group_id: nil,
        owner_id: nil
      }
      update_private_ticket_task(
        ticket_id: ticket['id'],
        task_id: task['id'],
        body: body,
        headers: cookie_headers
      )

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      error = find_error(json, 'description')
      expect(error['message']).to eq('The value provided is of type Null.It should be of type String')
      expect(error['code']).to eq('datatype_mismatch')
    end

    it 'sets group_id and owner_id to nil when explicitly passed', testID: '61631207' do
      task = ensure_created!(
        create_private_ticket_task(ticket_id: ticket['id'], body: task_body, headers: cookie_headers),
        'task', 'Task for nil owner/group update'
      )

      body = {
        title: 'Task for Private API Update',
        description: "Test task description #{SecureRandom.hex(8)}",
        due_date: DateTime.now.strftime('%Y-%m-%dT%H:%M:%S'),
        status: 1,
        notify_before: 900,
        group_id: nil,
        owner_id: nil
      }
      result = update_private_ticket_task(
        ticket_id: ticket['id'],
        task_id: task['id'],
        body: body,
        headers: cookie_headers
      )

      expect(response).to have_http_status(:ok)
      expect(result.dig('task', 'agent')).to eq({})
      expect(result.dig('task', 'group')).to eq({})
    end

    it 'sets notify_before to default (0) when set to nil', testID: '61631208' do
      task = ensure_created!(
        create_private_ticket_task(ticket_id: ticket['id'], body: task_body, headers: cookie_headers),
        'task', 'Task for nil notify_before update'
      )

      result = update_private_ticket_task(
        ticket_id: ticket['id'],
        task_id: task['id'],
        body: { status: 1, notify_before: nil },
        headers: cookie_headers
      )

      expect(response).to have_http_status(:ok)
      expect(result.dig('task', 'status')).to eq(1)
      expect(result.dig('task', 'notify_before')).to eq(0)
    end

    it 'returns 400 when status is set to nil', testID: '61670167' do
      task = ensure_created!(
        create_private_ticket_task(ticket_id: ticket['id'], body: task_body, headers: cookie_headers),
        'task', 'Task for nil status update'
      )

      update_private_ticket_task(
        ticket_id: ticket['id'],
        task_id: task['id'],
        body: { status: nil },
        headers: cookie_headers
      )

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      error = find_error(json, 'status')
      expect(error['message']).to eq('The value provided is of type Null.It should be of type Positive Integer')
      expect(error['code']).to eq('datatype_mismatch')
    end

    it 'returns 404 when ticket_id is invalid', testID: '61631209' do
      task = ensure_created!(
        create_private_ticket_task(ticket_id: ticket['id'], body: task_body, headers: cookie_headers),
        'task', 'Task for invalid ticket update'
      )

      update_private_ticket_task(
        ticket_id: 9_998_787_665_345,
        task_id: task['id'],
        body: { status: 2 },
        headers: cookie_headers
      )

      expect(response).to have_http_status(:not_found)
    end

    it 'returns 404 when task_id is invalid', testID: '61631210' do
      update_private_ticket_task(
        ticket_id: ticket['id'],
        task_id: 9_998_989_738_665,
        body: { status: 2 },
        headers: cookie_headers
      )

      expect(response).to have_http_status(:not_found)
    end
  end

  # ============================================================
  # DELETE
  # ============================================================
  describe 'delete task endpoint' do
    it 'deletes a task successfully', testID: '61631211' do
      task = ensure_created!(
        create_private_ticket_task(ticket_id: ticket['id'], body: task_body, headers: cookie_headers),
        'task', 'Task for deletion'
      )

      delete_private_ticket_task(ticket_id: ticket['id'], task_id: task['id'], headers: cookie_headers)

      expect(response).to have_http_status(:no_content)
    end

    it 'returns 404 when ticket_id is invalid', testID: '61631212' do
      task = ensure_created!(
        create_private_ticket_task(ticket_id: ticket['id'], body: task_body, headers: cookie_headers),
        'task', 'Task for invalid ticket delete'
      )

      delete_private_ticket_task(ticket_id: 9_998_787_665_345, task_id: task['id'], headers: cookie_headers)

      expect(response).to have_http_status(:not_found)
    end

    it 'returns 404 when task_id is invalid', testID: '61631213' do
      delete_private_ticket_task(ticket_id: ticket['id'], task_id: 9_998_989_738_665, headers: cookie_headers)

      expect(response).to have_http_status(:not_found)
    end
  end
end
