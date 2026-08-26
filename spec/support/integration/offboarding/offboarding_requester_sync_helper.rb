# frozen_string_literal: true

require Rails.root.join('components/offboarding/spec/offboarding_helper.rb')
require_relative 'offboarding_requests_api_helper'

module Integration
  module Offboarding
    module OffboardingRequesterSyncHelper
      include ::OffboardingHelper
      include UsersHelper
      include Itil::RequesterGroupHelper
      include Integration::BaseApiHelper
      include Integration::Core::TicketApiHelper
      include Integration::Offboarding::OffboardingRequestsApiHelper

      # OffboardingHelper#create_offboarding_request uses controller helpers (e.g. populate_actors_info).
      def current_account
        @account || Account.current
      end

      def current_user
        User.current
      end

      # Enable offboarding feature, forms, and actors required for requester-sync flows.
      #
      # @param account [Account]
      # @param agent [User] Agent used as current user when parent tickets are created
      def prepare_offboarding_requester_sync!(account:, agent:)
        @account = account
        account.make_current
        agent.make_current
        account.features.offboarding.create unless account.features_included?(:offboarding)
        account.clear_account_features_cache
        account.enable_support_v2 unless account.support_v2_enabled?
        account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
        account.employee_offboarding_form.update_active(true)
        create_v2_fields_and_actors
        load_offboarding_asset_form
        load_offboarding_software_form
        ensure_offboarding_sync_requester_group!(account: account)
      end

      # @param account [Account]
      # @return [Itil::RequesterGroup]
      def ensure_offboarding_sync_requester_group!(account:)
        return @offboarding_sync_requester_group if @offboarding_sync_requester_group

        @offboarding_sync_requester_group = add_manual_requester_group(account, name_prefix: 'offb-sync-')
        update_form_group(account, [@offboarding_sync_requester_group.id])
        @offboarding_sync_requester_group
      end

      # @param label [String] Prefix for the generated email
      # @return [User]
      def create_sync_requester!(account:, label:)
        account.make_current
        group = ensure_offboarding_sync_requester_group!(account: account)
        user = add_new_user(
          account,
          email: "offb-#{label}-#{SecureRandom.hex(4)}@example.com",
          name: label,
          active: true
        )
        mapping = FactoryBot.build(
          :itil_requester_group_mapping,
          requester_id: user.id,
          account_id: account.id,
          group_id: group.id
        )
        mapping.save(validate: false)
        user
      end

      # Create an offboarding request linked to a parent ticket (setup only).
      #
      # @param account [Account]
      # @param initiator [User] Offboarding initiator / requester
      # @param ticket [Helpdesk::Ticket] Parent ticket
      # @param agent [User] Current user while the parent ticket is created
      # @return [Hash] :offboarding_display_id, :ticket_display_id, :initiator_id
      # v2 show runs lookup preload + FieldTransformer; stub both in request specs (see spec before).
      def stub_offboarding_api_lookup_rendering!
        allow_any_instance_of(::Offboarding::Api::RequestsController).to receive(:preload_lookup_fields)
        allow_any_instance_of(::Offboarding::RequestsController).to receive(:preload_lookup_fields)
        allow_any_instance_of(EmployeeOnboarding::FieldTransformer).to receive(:transform) do |_transformer, result_hash, _object, _options|
          result_hash
        end
      end

      def seed_offboarding_with_parent_ticket!(account:, initiator:, ticket:, agent:)
        @account = account
        @user = initiator
        @requester = initiator
        @actor_id = ::Offboarding::Constants::INITIATOR
        account.make_current
        Workspace.primary_workspace&.make_current
        agent.make_current
        form = account.employee_offboarding_form.actor_form(@actor_id)
        form_data = construct_form_data(form.fields)
        create_offboarding_request(form_data.to_json, create_ticket: false)
        offboarding_request = @offboarding_request
        raise "Offboarding request not persisted (errors: #{offboarding_request&.errors&.full_messages})" unless offboarding_request&.persisted?

        ensure_offboarding_initiator_actor_data!(offboarding_request, form_data)
        offboarding_request.reload
        offboarding_request.update!(
          ticket_id: ticket.id,
          status: ::Offboarding::Constants::STATUS[:in_progress]
        )
        {
          offboarding_display_id: offboarding_request.display_id,
          ticket_display_id: ticket.display_id,
          initiator_id: offboarding_request.requester_id
        }
      end

      # @param requester [User]
      # @param api_headers [Hash, nil] When set, creates the parent ticket via PUT/GET-visible v2 API
      def build_parent_ticket_for_sync!(requester:, api_headers: nil)
        return build_parent_ticket_for_sync_via_model!(requester) if api_headers.blank?

        @account.make_current
        Workspace.primary_workspace&.make_current
        ticket_json = create_ticket!(
          headers: api_headers,
          requester_id: requester.id,
          email: requester.email,
          subject: "Offboarding parent #{SecureRandom.hex(4)}",
          description: '<p>Offboarding requester sync integration test</p>',
          status: 2,
          priority: 1,
          source: 2,
          type: 'Service Request',
          workspace_id: Workspace.primary_workspace_display_id
        )
        @account.tickets.find_by!(display_id: ticket_json['id'])
      end

      # Restore account/workspace thread context after API calls clear it.
      def restore_offboarding_sync_context!(account: @account)
        account.make_current
        Workspace.primary_workspace&.make_current
      end

      # @param display_id [Integer] Offboarding request display id
      # @return [Integer] requester_id from GET /api/_/offboarding_requests (private index)
      def offboarding_requester_id(display_id)
        body = list_offboarding_requests(filter_name: 'all', headers: offboarding_sync_api_headers)
        restore_offboarding_sync_context!(account: @account)
        requester_id = find_offboarding_request_in_index(body, display_id)&.dig('requester_id')
        if requester_id.nil?
          raise "GET /api/_/offboarding_requests missing requester_id for display_id #{display_id} " \
                "(status #{response.status}): #{response.body}"
        end
        requester_id.to_i
      end

      # Initiator display fields (deleted, forgotten, helpdesk_agent) are on the private list
      # API (`initiator`); requester_id is on the same index payload.
      #
      # @param display_id [Integer] Offboarding request display id
      # @return [Hash, nil] initiator JSON from GET /api/_/offboarding_requests
      def offboarding_request_initiator(display_id)
        body = list_offboarding_requests(filter_name: 'all', headers: offboarding_sync_api_headers)
        restore_offboarding_sync_context!(account: @account)
        find_offboarding_request_in_index(body, display_id)&.dig('initiator')
      end

      # @return [Hash] JSON API headers for offboarding sync examples
      def offboarding_sync_api_headers
        @offboarding_sync_api_headers ||= json_api_headers(
          @admin_user || @account.users.joins(:agent).find_by!(email: 'sample@freshservice.com'),
          host: @account.full_domain
        )
      end

      # v2 show preloads lookup fields and renders initiator actor data; empty field_data causes 500.
      def ensure_offboarding_initiator_actor_data!(offboarding_request, form_data)
        return if offboarding_request.filled_actor_data(::Offboarding::Constants::INITIATOR).present?

        offboarding_request.actor_data.create!(
          actor_id: ::Offboarding::Constants::INITIATOR,
          field_data: form_data['field_data'] || [],
          asset_data: form_data['asset_data'] || [],
          software_data: form_data['software_data'] || []
        )
      end

      def build_parent_ticket_for_sync_via_model!(requester)
        ticket = FactoryBot.build(
          :ticket,
          subject: "Offboarding parent #{SecureRandom.hex(4)}",
          account_id: @account.id,
          status: 2,
          priority: 1,
          source: 2,
          requester_id: requester.id,
          ticket_type: 'Service Request',
          workspace_id: Workspace.primary_workspace_display_id
        )
        ticket.build_ticket_body(
          description: 'Offboarding requester sync integration test',
          description_html: '<p>Offboarding requester sync integration test</p>'
        )
        ticket.save_ticket
        ticket
      end
    end
  end
end
