# frozen_string_literal: true

RSpec.describe 'Priority Matrix for tickets', type: :request do
  include Integration::Core::TicketApiHelper

  let_it_be(:priority_map) { TicketConstants::PRIORITY_KEYS_BY_TOKEN }
  let_it_be(:urgency_map) { TicketConstants::URGENCY_KEYS_BY_TOKEN }
  let_it_be(:impact_map) { TicketConstants::IMPACT_KEYS_BY_TOKEN }

  before_all do
    @account = make_account_current
  end

  let_it_be(:admin_user) { @account.users.joins(:agent).first! }
  let(:headers) { {} }

  let(:api_headers) do
    {
      'Authorization' => generate_authorization_header(admin_user),
      'Content-Type' => 'application/json'
    }
  end

  let(:auth_headers) do
    { 'Authorization' => generate_authorization_header(admin_user) }
  end

  around do |example|
    example.run
  ensure
    @account&.make_current
  end

  before do
    @account.make_current
    Workspace.primary_workspace&.make_current
    @account.clear_account_features_cache
    @account.features.reload
    enable_feature(:priority_matrix)
    enable_priority_matrix_for_workspaces!
  end

  after do
    @account.make_current
    restore_workspace_priority_matrix_state!
    disable_feature(:priority_matrix) if @account.features_included?(:priority_matrix)
  end

  # Tickets derive priority from the workspace priority matrix (see
  # Helpdesk::Ticket#set_priority_matrix), not the account-level record.
  def enable_priority_matrix_for_workspaces!
    @workspace_priority_matrix_prior_state = {}
    @account.workspaces.find_each do |workspace|
      pm = workspace.priority_matrix
      @workspace_priority_matrix_prior_state[workspace.display_id] = {
        existed: pm.present?,
        enabled: pm&.enabled,
        priority_values: pm&.priority_values
      }

      pm ||= PriorityMatrix.create!(
        account_id: @account.id,
        workspace_id: workspace.display_id,
        priority_values: TicketConstants::URGENCY_IMPACT_VALUES,
        enabled: false,
        impact_switch: false
      )

      pm.update!(enabled: true, priority_values: TicketConstants::URGENCY_IMPACT_VALUES)
    end
  end

  def restore_workspace_priority_matrix_state!
    return if @workspace_priority_matrix_prior_state.blank?

    @account.workspaces.find_each do |workspace|
      prior = @workspace_priority_matrix_prior_state[workspace.display_id]
      next if prior.nil?

      pm = workspace.priority_matrix
      if prior[:existed]
        next unless pm
        pm.update!(enabled: prior[:enabled], priority_values: prior[:priority_values])
      else
        pm&.destroy!
      end
    end
    @workspace_priority_matrix_prior_state = nil
  end

  # ════════════════════════════════════════════════════════════════
  #  CREATE — all 9 impact × urgency combinations
  # ════════════════════════════════════════════════════════════════

  describe 'priority derived from impact and urgency on ticket create' do
    #   Urgency\Impact  | high       | medium     | low
    #   high            | urgent (4) | high   (3) | medium (2)
    #   medium          | high   (3) | medium (2) | low    (1)
    #   low             | medium (2) | low    (1) | low    (1)

    # [urgency, impact, expected_priority, testID (optional)]
    [
      [:high,   :high,   :urgent,  '61653000'],
      [:high,   :medium, :high],
      [:high,   :low,    :medium],
      [:medium, :high,   :high],
      [:medium, :medium, :medium],
      [:medium, :low,    :low],
      [:low,    :high,   :medium],
      [:low,    :medium, :low],
      [:low,    :low,    :low,     '61653004']
    ].each do |urgency, impact, expected_priority, test_id|
      metadata = test_id ? { testID: test_id } : {}

      it "assigns #{expected_priority} priority for urgency=#{urgency} and impact=#{impact}",
         **metadata do
        create_ticket(
          subject: "Priority matrix #{urgency}/#{impact} #{SecureRandom.hex(4)}",
          description: '<p>Test ticket for priority matrix</p>',
          email: admin_user.email,
          status: 2,
          priority: priority_map[:low],
          urgency: urgency_map[urgency],
          impact: impact_map[impact],
          headers: api_headers
        )

        expect(response).to have_http_status(:created)

        ticket_id = parse_response_body.dig('ticket', 'id')

        json = get_ticket(ticket_id: ticket_id, headers: auth_headers)
        expect(response).to have_http_status(:ok)
        expect(json.dig('ticket', 'priority')).to eq(priority_map[expected_priority])
      end
    end

    it 'assigns Low priority when impact and urgency are omitted (default to low)',
       testID: '61653004' do
      create_ticket(
        subject: "Priority matrix defaults #{SecureRandom.hex(4)}",
        description: '<p>Ticket without explicit impact/urgency</p>',
        email: admin_user.email,
        status: 2,
        priority: priority_map[:low],
        headers: api_headers
      )

      expect(response).to have_http_status(:created)

      ticket_id = parse_response_body.dig('ticket', 'id')

      json = get_ticket(ticket_id: ticket_id, headers: auth_headers)
      expect(response).to have_http_status(:ok)
      expect(json.dig('ticket', 'priority')).to eq(priority_map[:low])
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  UPDATE — priority recalculated when impact/urgency change
  # ════════════════════════════════════════════════════════════════

  describe 'priority recalculated when impact or urgency is updated' do
    it 'recalculates priority when only impact is updated',
       testID: '61653005' do
      ticket = create_ticket!(
        headers: api_headers,
        email: admin_user.email,
        urgency: urgency_map[:high],
        impact: impact_map[:high]
      )

      expect(ticket['priority']).to eq(priority_map[:urgent])

      update_ticket(ticket_id: ticket['id'], impact: impact_map[:medium], headers: api_headers)
      expect(response).to have_http_status(:ok)

      json = get_ticket(ticket_id: ticket['id'], headers: auth_headers)
      expect(response).to have_http_status(:ok)
      expect(json.dig('ticket', 'priority')).to eq(priority_map[:high])
    end

    it 'recalculates priority when only urgency is updated',
       testID: '61653006' do
      ticket = create_ticket!(
        headers: api_headers,
        email: admin_user.email,
        urgency: urgency_map[:high],
        impact: impact_map[:high]
      )

      expect(ticket['priority']).to eq(priority_map[:urgent])

      update_ticket(ticket_id: ticket['id'], urgency: urgency_map[:medium], headers: api_headers)
      expect(response).to have_http_status(:ok)

      json = get_ticket(ticket_id: ticket['id'], headers: auth_headers)
      expect(response).to have_http_status(:ok)
      expect(json.dig('ticket', 'priority')).to eq(priority_map[:high])
    end

    it 'recalculates priority when both impact and urgency are updated',
       testID: '61653007' do
      ticket = create_ticket!(
        headers: api_headers,
        email: admin_user.email,
        urgency: urgency_map[:high],
        impact: impact_map[:high]
      )

      expect(ticket['priority']).to eq(priority_map[:urgent])

      update_ticket(ticket_id: ticket['id'], impact: impact_map[:low], urgency: urgency_map[:low], headers: api_headers)
      expect(response).to have_http_status(:ok)

      json = get_ticket(ticket_id: ticket['id'], headers: auth_headers)
      expect(response).to have_http_status(:ok)
      expect(json.dig('ticket', 'priority')).to eq(priority_map[:low])
    end

    it 'does not recalculate priority when update has no impact/urgency change',
       testID: '61653010' do
      ticket = create_ticket!(
        headers: api_headers,
        email: admin_user.email,
        urgency: urgency_map[:high],
        impact: impact_map[:high]
      )

      expect(ticket['priority']).to eq(priority_map[:urgent])

      update_ticket(ticket_id: ticket['id'], subject: 'Updated subject only', headers: api_headers)
      expect(response).to have_http_status(:ok)

      json = get_ticket(ticket_id: ticket['id'], headers: auth_headers)
      expect(response).to have_http_status(:ok)
      expect(json.dig('ticket', 'priority')).to eq(priority_map[:urgent])
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  CHILD TICKET — priority matrix applies
  # ════════════════════════════════════════════════════════════════

  describe 'priority matrix applies to child tickets' do
    it 'applies priority matrix when child ticket impact is updated',
       testID: '61653001' do
      parent = create_ticket!(headers: api_headers, email: admin_user.email)

      child_payload = {
        subject: "Child ticket #{SecureRandom.hex(4)}",
        description: '<p>Child for priority matrix test</p>',
        email: admin_user.email,
        status: 2,
        priority: priority_map[:low]
      }

      create_child_ticket(ticket_id: parent['id'], body: child_payload, headers: api_headers)
      expect(response).to have_http_status(:created)
      child = parse_response_body.dig('ticket')

      expect(child['priority']).to eq(priority_map[:low])

      update_ticket(ticket_id: child['id'], impact: impact_map[:high], urgency: urgency_map[:high], headers: api_headers)
      expect(response).to have_http_status(:ok)

      json = get_ticket(ticket_id: child['id'], headers: auth_headers)
      expect(response).to have_http_status(:ok)
      expect(json.dig('ticket', 'priority')).to eq(priority_map[:urgent])
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  SERVICE REQUEST — priority matrix does NOT apply
  # ════════════════════════════════════════════════════════════════

  describe 'priority matrix does NOT apply to service requests' do
    it 'does not override priority for a service request',
       testID: '61653002' do
      ticket = create_ticket!(
        headers: api_headers,
        email: admin_user.email,
        urgency: urgency_map[:high],
        impact: impact_map[:high],
        type: 'Service Request'
      )

      json = get_ticket(ticket_id: ticket['id'], headers: auth_headers)
      expect(response).to have_http_status(:ok)
      expect(json.dig('ticket', 'priority')).to eq(priority_map[:low])
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  HIGH IMPACT CREATE — matrix derives correct priority
  # ════════════════════════════════════════════════════════════════

  describe 'priority matrix derives correct priority for high impact tickets' do
    it 'assigns Urgent priority for high urgency and high impact ticket',
       testID: '61653012' do
      ticket = create_ticket!(
        headers: api_headers,
        email: admin_user.email,
        subject: "impact change #{SecureRandom.hex(4)}",
        urgency: urgency_map[:high],
        impact: impact_map[:high]
      )

      json = get_ticket(ticket_id: ticket['id'], headers: auth_headers)
      expect(response).to have_http_status(:ok)
      expect(json.dig('ticket', 'priority')).to eq(priority_map[:urgent])
    end
  end
end
