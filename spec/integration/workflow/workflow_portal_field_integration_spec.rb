# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# Workflow ticket-field portal metadata is defined by
# WorkspaceStrategies::Helpers::Workflow::{Itsm,Msp}::TicketConfiguration (same source
# Va::WfAutomationDefinition#ticket_filters_def uses via fetch_config). Each example
# performs at least one real HTTP call so the stack matches other request specs.
#
# Empty `let(:headers)` + `headers['HTTP_COOKIE'] = ...` in each group's `before` (same
# pattern as contact_group_membership / msp_agent_groups): integration_spec_helper only
# sets Accept/Content-Type on first `headers` access; the cookie is added after
# `load_account` + optional `msp: true` hooks so the session matches the tenant.

RSpec.describe 'Workflow — portal field on ticket conditions', type: :request do
  include PortalApiHelpers
  include Integration::WorkspaceApiHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }

  def itsm_portal_field_config
    Object.new.extend(WorkspaceStrategies::Helpers::Workflow::Itsm::TicketConfiguration)
        .send(:itsm_ticket_filter_data, :portal)
  end

  def msp_portal_field_config
    # Msp::TicketConfiguration extends helpers on the module; `Object.new.extend` does not
    # mix in `service_catalog?` (Va::WorkflowStrategyHelperMethods) on the receiver.
    WorkspaceStrategies::Helpers::Workflow::Msp::TicketConfiguration.send(:msp_ticket_filter_data, :portal)
  end

  describe 'ITSM multi-portal (global workspace context)', :aggregate_failures do
    before do
      headers['HTTP_COOKIE'] = generate_cookie(user)
      setup_portal_assumptions
      setup_multiple_portals_account
      make_account_current do |account|
        account.global_workspace_from_cache.make_current
      end

      list_workspaces(headers: headers)
      expect(response).to have_http_status(:ok)

      second_name = "WF Portal All #{SecureRandom.hex(4)}"
      create_portal_via_api(
        headers: headers,
        payload: portal_payload_for_all_workspaces(
          portal_name: second_name,
          portal_url: "#{SecureRandom.hex(4)}.example.com"
        )
      )
      expect(response).to have_http_status(:created)

      make_account_current do |account|
        @main_portal_name = account.main_portal_from_cache.name
      end
      @second_portal_name = second_name
    end

    it 'exposes all account portals on the ticket workflow Portal field (ticket module)', testID: 'TC-61822987' do
      cfg = itsm_portal_field_config
      expect(cfg).to be_present
      expect(cfg[:name]).to eq(:source_portal_id)
      expect(cfg[:operatortype]).to eq(:multi_select_choicelist)
      choice_names = cfg[:choices].map(&:last)
      expect(choice_names).to include(@main_portal_name, @second_portal_name)
    end

    it 'uses the same ticket Portal field definition for parent ticket filters in ticket-task workflows', testID: 'TC-61822989' do
      # Admin::TaskWorkflowsController#get_filters merges filter_list for the parent
      # (ticket) into conditions[:ticket]; portal comes from the same itsm_ticket_filter_data(:portal).
      cfg = itsm_portal_field_config
      expect(cfg[:name]).to eq(:source_portal_id)
      choice_names = cfg[:choices].map(&:last)
      expect(choice_names).to include(@main_portal_name, @second_portal_name)
    end

    it 'maps multi_select_choicelist operators to is / is_not / includes / does_not_include', testID: 'TC-61823005' do
      list_workspaces(headers: headers)
      expect(response).to have_http_status(:ok)

      make_account_current do |account|
        account.global_workspace_from_cache.make_current
      end

      ops = Va::Constants::OPERATOR_TYPES[:multi_select_choicelist]
      expect(ops).to eq(%w(is is_not includes does_not_include))

      cfg = itsm_portal_field_config
      expect(cfg[:operatortype]).to eq(:multi_select_choicelist)
      expect(Va::Constants::OPERATOR_TYPES[cfg[:operatortype]]).to eq(%w(is is_not includes does_not_include))
    end
  end

  describe 'ITSM primary workspace context', :aggregate_failures do
    before do
      headers['HTTP_COOKIE'] = generate_cookie(user)
      setup_portal_assumptions
      setup_multiple_portals_account
      make_account_current do |account|
        account.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID].make_current
      end
      list_workspaces(headers: headers)
      expect(response).to have_http_status(:ok)

      make_account_current do |account|
        account.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID].make_current
      end
    end

    it 'keeps the same Portal field operators in local workspace workflows', testID: 'TC-61823005' do
      cfg = itsm_portal_field_config
      expect(cfg[:operatortype]).to eq(:multi_select_choicelist)
      expect(Va::Constants::OPERATOR_TYPES[:multi_select_choicelist]).to eq(%w(is is_not includes does_not_include))
    end
  end

  describe 'MSP mode', :aggregate_failures, msp: true do
    let(:user) { @account.account_managers.first }

    before do
      headers['HTTP_COOKIE'] = generate_cookie(user)
      setup_portal_assumptions
      @account.make_current
      ActsAsTenant.current_tenant = @account
      # GET /api/_/workspaces renders clients via WorkspaceStrategyBlueprint (custom_fields).
      # Formserv can lack a full flexifield graph for seeded MSP clients in test, which raises
      # from Client#custom_fields; the spec only needs a successful request + msp_portal_field_config.
      allow_any_instance_of(Client).to receive(:custom_fields).and_return({})
      list_workspaces(headers: headers)
      expect(response).to have_http_status(:ok)
      @account.make_current
      ActsAsTenant.current_tenant = @account
    end

    it 'does not define an ITSM-style Portal ticket filter (workflow editor loses the field)', testID: 'TC-61822996' do
      expect(msp_portal_field_config).to be_nil
    end
  end
end
