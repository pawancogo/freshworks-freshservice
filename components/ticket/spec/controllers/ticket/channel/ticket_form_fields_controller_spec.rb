# frozen_string_literal: true
require_relative '../../../spec_helper'
require 'spec_helper'

module Ticket
  module Channel
    RSpec.describe TicketFormFieldsController, type: :controller, v2_controller: true do
      routes { Ticket::Engine.routes }
      include ::WorkspaceHelper

      before do
        setup
        common_setup
      end

      def common_setup
        @primary_ws = @account.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      end

      it 'should fetch the ticket_fields - primary ws fields' do
        create_ticket_field_mapping(@account.id, { workspace_id: @primary_ws.display_id })
        get(:api_form_fields, controller_params(workspace_id: @primary_ws.display_id, type: 'ticket', version: 'channel'))
        expect(response).to have_http_status(:ok)
        ticket_fields.each do |field_key|
          expect(parsed_response['ticket_fields'].first.keys).to include(field_key)
        end
      end

      private

      def ticket_fields
        %w(id label description field_type created_at updated_at position required_for_closure workspace_id name default_field required_for_agents
          customers_can_edit label_for_customers required_for_customers displayed_to_customers belongs_to_section portal_cc portalcc_to choices nested_fields
          sections export_label content displayed_to_agents lookup_config deleted field_name column_name original_field_type)
      end
    end
  end
end
