# frozen_string_literal: true

require 'spec_helper'

require Rails.root.join('components/cmdb/spec/helpers/cmdb/asset_association_util_spec_helper.rb')
describe ::Support::V2::TicketsController, type: :controller do
  include TicketHelper
  include APIAuthHelper
  include Catalog::ItemHelper
  include SurveysHelper
  include RolesHelper
  include NoteHelper
  include GroupHelper
  include Cmdb::ProductHelper
  include Cmdb::CmdbTestHelper
  include ConfigHelper
  include Itil::ItilModuleHelper
  include Itil::ApprovalHelper
  include Cmdb::AssetAssociationUtilSpecHelper
  include DateTimeFormatter
  include Itil::BoLegoHelper
  include Ticket::TicketFieldsTestHelper
  include WorkspaceHelper
  include(::WorkspacesHelper)
  include DepartmentsTestHelper
  include WorkspaceTicketTypeHelper
  include Itil::ApprovalsMicroserviceHelper
  include AttachmentHelper
  include ControllerTestHelper
  include ClientHelper

  setup :activate_authlogic

  before_all do
    @account.ticket_fields.where(field_type: 'default_workspace').delete_all
  end

  before(:each) do
    allow_any_instance_of(::Account).to receive(:support_v2?).and_return(true)
  end

  before do
    @user = create_dummy_customer
    @user.make_current
  end

  describe '#enforce_portal_default_workspace_id? and #validate_portal_default_workspace_id!' do
    let(:portal) { double('Portal', id: 1, workspace_display_ids: [1], all_workspaces_mapped?: false, first_mapped_ws_id: 2, first_mapped_ws: double('Workspace', display_id: 2)) }
    let(:main_portal) { portal }

    before do
      @user = create_dummy_customer
      log_in(@user)
      allow(Helpdesk::TicketField).to receive(:show_ws_field?).and_return(false)
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(Portal).to receive(:current).and_return(portal)
      allow(portal).to receive(:config_enabled?).and_return(false)
      allow(WorkspaceStrategies::Helpers::AccountSignup).to receive(:fetch).with('msp_account?').and_return(false)
      allow(Account.current).to receive(:main_portal_from_cache).and_return(main_portal)
    end

    context 'when enforce_portal_default_workspace_id? is true (ITSM, multiple portals, ws field hidden)' do
      it 'returns 422 when workspace_id does not match portal default workspace' do
        post :create, params: {
          helpdesk_ticket: {
            workspace_id: 99,
            subject: 'Test subject',
            email: @user.email,
            description: 'Test description'
          }
        }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(parsed_response['error']['mandatory']).to be_present
      end

      it 'allows create when workspace_id matches portal default workspace' do
        post :create, params: {
          helpdesk_ticket: {
            workspace_id: 2,
            subject: "Test #{Time.now.to_i}",
            email: @user.email,
            description: 'Test description'
          }
        }, format: :json
        expect(response).to have_http_status(:created)
      end
    end

    context 'when account is MSP' do
      before do
        allow(WorkspaceStrategies::Helpers::AccountSignup).to receive(:fetch).with('msp_account?').and_return(true)
      end

      it 'does not enforce portal default workspace_id (enforce_portal_default_workspace_id? is false)' do
        post :create, params: {
          helpdesk_ticket: {
            workspace_id: 2,
            subject: "Test #{Time.now.to_i}",
            email: @user.email,
            description: 'Test description'
          }
        }, format: :json
        expect(response).to have_http_status(:created)
      end
    end
  end
end
