# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::ConversationsController, 'reply_template resolved_portal (multiple portals ITSM)', type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include JsonPattern
  include ConversationsTestHelper
  include ControllerTestHelper
  include TicketHelper
  include Ticket::TicketsTestHelper
  include Ticket::TicketsHelper
  include AttachmentHelper
  include NoteTestHelper
  include WorkspacesHelper
  include WorkspaceHelper
  include Catalog::ItemHelper
  include SurveysHelper
  include EmailConfigsHelper
  include ClientHelper

  before { setup }

  before_all do
    @ticket_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
  end

  let(:ticket) { create_ticket(ticket_params_hash) }

  context 'Ticket Conversations public API' do
    before(:example) do
      allow_any_instance_of(User).to receive(:freshid_v2_create_user?).and_return(false)
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(false)
      login_as(@ticket_agent)
    end

    describe 'reply_template resolved_portal (multiple portals ITSM)' do
      before do
        allow_any_instance_of(Ticket::ConversationsController).to receive(:ember_source?).and_return(true)
        allow_any_instance_of(Agent).to receive(:signature_value).and_return("<p>Thanks.</p>\n")
        allow(User).to receive(:current).and_return(@agent)
      end

      it 'does not call resolve_template_metadata and uses main portal when multiple_portals ITSM is disabled' do
        # Account.current can be a different instance inside the request than at example setup; stub any Account.
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:itsm_resolve_template_metadata).and_call_original

        get :reply_template, controller_params(id: ticket.display_id)

        expect(response).to have_http_status(200)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to have_received(:itsm_resolve_template_metadata)
        parsed = JSON.parse(response.body)
        expect(parsed['reply_template']['resolved_portal_url']).to eq(Account.current.main_portal_from_cache.full_url)
      end

      it 'invokes PlaceholderMethods.fetch for resolve_template_metadata when multiple_portals ITSM is enabled' do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        # itsm_resolve_template_metadata returns {} when portals.count == 1 (see PlaceholderMethods).
        main_portal = Account.current.main_portal_from_cache
        allow_any_instance_of(Account).to receive(:portals).and_return([main_portal, double('ExtraPortal')])
        # Liquid::TemplateWrapper also calls fetch('service_desk_name', ...); allow all keys, then assert metadata.
        allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_call_original

        get :reply_template, controller_params(id: ticket.display_id)

        expect(response).to have_http_status(200)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to have_received(:fetch).with(
          'resolve_template_metadata',
          anything,
          hash_including(
            resolution_type: :requester,
            workspace: ticket.workspace,
            source_portal: ticket.try(:source_portal)
          )
        ).at_least(:once)
      end

      it 'falls back to main portal when resolve_template_metadata has no resolved_portal in registers' do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        main_portal = Account.current.main_portal_from_cache
        allow_any_instance_of(Account).to receive(:portals).and_return([main_portal, double('ExtraPortal')])
        allow(::Email::PortalResolver).to receive(:resolve).and_return(nil)

        get :reply_template, controller_params(id: ticket.display_id)

        expect(JSON.parse(response.body)['reply_template']['resolved_portal_url']).to eq(Account.current.main_portal_from_cache.full_url)
      end
    end
  end
end
