# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.describe 'Offboarding requester sync with ticket requester', type: :request do
  include Integration::Offboarding::OffboardingRequesterSyncHelper

  let(:headers) { offboarding_sync_api_headers }

  before_all do
    @account = Account.itsm.first
    host! @account.full_domain
    @account.make_current
    @admin_user = @account.users.joins(:agent).find_by!(email: 'sample@freshservice.com')
    prepare_offboarding_requester_sync!(account: @account, agent: @admin_user)
  end

  before do
    host! @account.full_domain
    @account.make_current
    Workspace.primary_workspace&.make_current
    @offboarding_sync_api_headers = headers
    stub_offboarding_api_lookup_rendering!
  end

  describe 'PUT /api/v2/tickets/:id' do
    before do
      @account.enable_support_v2 unless @account.support_v2_enabled?
      allow_any_instance_of(::Offboarding::Api::RequestsController).to receive(:valid_eof_setup?)
      # Stub skips valid_requester?, which normally sets @requester for show/index guards.
      allow_any_instance_of(::Offboarding::Api::RequestsController).to receive(:can_raise_request?) do |controller|
        controller.instance_variable_set(:@requester, controller.api_current_user)
      end
    end

    it 'reflects updated ticket requester on the offboarding request initiator',
       testID: 'TC-61828122' do
      user_a = create_sync_requester!(account: @account, label: 'UserA')
      user_b = create_sync_requester!(account: @account, label: 'UserB')
      parent_ticket = build_parent_ticket_for_sync!(requester: user_a, api_headers: headers)
      seed = seed_offboarding_with_parent_ticket!(
        account: @account,
        initiator: user_a,
        ticket: parent_ticket,
        agent: @admin_user
      )

      update_ticket(ticket_id: seed[:ticket_display_id], headers: headers, requester_id: user_a.id)
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')
      restore_offboarding_sync_context!(account: @account)
      expect(offboarding_requester_id(seed[:offboarding_display_id])).to eq(user_a.id)
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')

      update_ticket(ticket_id: seed[:ticket_display_id], headers: headers, requester_id: user_b.id)
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')
      restore_offboarding_sync_context!(account: @account)
      expect(offboarding_requester_id(seed[:offboarding_display_id])).to eq(user_b.id)
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')
    end

    it 'retains the original offboarding initiator when ticket requester is unchanged',
       testID: 'TC-61828123' do
      user_a = create_sync_requester!(account: @account, label: 'UserA')
      parent_ticket = build_parent_ticket_for_sync!(requester: user_a, api_headers: headers)
      seed = seed_offboarding_with_parent_ticket!(
        account: @account,
        initiator: user_a,
        ticket: parent_ticket,
        agent: @admin_user
      )

      update_ticket(ticket_id: seed[:ticket_display_id], headers: headers, requester_id: user_a.id)
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')
      restore_offboarding_sync_context!(account: @account)
      expect(offboarding_requester_id(seed[:offboarding_display_id])).to eq(user_a.id)
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')

      update_ticket(
        ticket_id: seed[:ticket_display_id],
        headers: headers,
        subject: "Offboarding sync subject #{SecureRandom.hex(4)}"
      )
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')
      restore_offboarding_sync_context!(account: @account)
      expect(offboarding_requester_id(seed[:offboarding_display_id])).to eq(user_a.id)
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')
    end
  end

  describe 'Offboarding requester lifecycle display parity with onboarding' do
    it 'shows deactivated state when requester is deactivated', testID: 'TC-61828182' do
      requester = create_sync_requester!(account: @account, label: 'Deactivate')
      parent_ticket = build_parent_ticket_for_sync!(requester: requester, api_headers: headers)
      seed = seed_offboarding_with_parent_ticket!(
        account: @account,
        initiator: requester,
        ticket: parent_ticket,
        agent: @admin_user
      )

      requester.update!(active: false, deleted: true)

      initiator = offboarding_request_initiator(seed[:offboarding_display_id])
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')
      expect(initiator).to be_present
      expect(initiator['deleted']).to eq(true)
    end

    it 'shows forgotten user when requester is forgotten', testID: 'TC-61828183' do
      requester = create_sync_requester!(account: @account, label: 'Forget')
      parent_ticket = build_parent_ticket_for_sync!(requester: requester, api_headers: headers)
      seed = seed_offboarding_with_parent_ticket!(
        account: @account,
        initiator: requester,
        ticket: parent_ticket,
        agent: @admin_user
      )

      requester.update!(forgotten: true, deleted: true)

      initiator = offboarding_request_initiator(seed[:offboarding_display_id])
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')
      expect(initiator).to be_present
      expect(initiator['forgotten']).to eq(true)
    end

    it 'shows agent state when requester is converted to agent', testID: 'TC-61828184' do
      requester = create_sync_requester!(account: @account, label: 'ConvertAgent')
      parent_ticket = build_parent_ticket_for_sync!(requester: requester, api_headers: headers)
      seed = seed_offboarding_with_parent_ticket!(
        account: @account,
        initiator: requester,
        ticket: parent_ticket,
        agent: @admin_user
      )

      requester.update!(helpdesk_agent: true)

      initiator = offboarding_request_initiator(seed[:offboarding_display_id])
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')
      expect(initiator).to be_present
      expect(initiator['helpdesk_agent']).to eq(true)
    end
  end
end
