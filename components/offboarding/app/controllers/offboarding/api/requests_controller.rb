# frozen_string_literal: true
module Offboarding
  module Api
    class RequestsController < Offboarding::ApplicationController
      include OffboardingRequestBuilder
      include SanitizeSerializeValues
      include OffboardingHelper
      include OffboardingInvite
      include OffboardingLookupHelper

      skip_before_action :load_object, :build_object
      around_replica_for(actions: %i[index show form tickets])

      before_action :sanitize_amp_html_params, only: [:create]
      before_action :validate_params, only: [:create, :update]
      before_action :valid_eof_setup?, :can_raise_request?
      before_action :load_request, :requester_accessibility?, only: [:show, :tickets]

      def form
        render_view(ServiceFormFieldBlueprint, @ofb_form.actor_form(INITIATOR).active_fields, :ok, {view: :public_api_show, root: :fields})
      end

      def index
        items = paginate_items(scoper.includes(:actor_data).visible_to_user(@requester, CREATED_BY_ALL))
        preload_lookup_fields(items)
        render_view(OffboardingRequestBlueprint, items, :ok, {view: :skeleton, root: :offboarding_requests})
      end

      def show
        preload_lookup_fields([@request])
        render_view(OffboardingRequestBlueprint, @request, :ok, {view: :summary, root: :offboarding_request, lookup_meta: true})
      end

      def tickets
        @tickets = []
        per_page = (params[:per_page] || 10).to_i
        page = (params[:page] || 1).to_i
        if (parent_ticket = @request.ticket.try(:from_non_archived_ws))&.visible?
          @tickets << parent_ticket if page == 1
          parent_ticket.minor_tickets.includes(:responder, :itil_ticket, :predecessor_tickets_mappings, :successor_tickets_mappings, :offboarding_data).exclude_archived_ws.visible.paginate(per_page: per_page, page: page).each { |c_tkt| @tickets << c_tkt }
        end
        render_view(OffboardingRequestBlueprint, @tickets, :ok, view: :tickets, root: :offboarding_tickets)
      end

      def create
        validate_params
        build_offboarding_request
        if @offboarding_request.save
          render_view(OffboardingRequestBlueprint, @offboarding_request, :created, {view: :summary, root: :offboarding_request, lookup_meta: true})
        else
          render_custom_errors(@offboarding_request)
        end
      end

      private

      def load_request
        @request = scoper.find_by(display_id: params[:id])
        log_and_render_404 unless @request
      end

      def requester_accessibility?
        render_request_error(:access_denied, 403) unless @requester.admin_tasks || (@request.requester_id == @requester.id)
      end

      def validate_params
        @ofb_params = HashWithIndifferentAccess.new({'requester_email' => requester_email,
          'ofb_fields' => construct_fields})
        offboarding_request = Offboarding::RequestValidation.new(@ofb_params)
        render_custom_errors(offboarding_request, true) unless offboarding_request.valid?(action_name.to_sym)
      end

      def construct_fields
        sanitize_value(params[cname]['fields']) || {}
      end

      def set_custom_errors(item)
        item.error_options.symbolize_keys! if item.try(:error_options)
      end

      def asset_enabled?
        asset_form.present? && asset_form.active
      end
    
      def initiator_hash
        initiator_hash = {value: @requester&.id || current_user.id , internal: true}
        initiator_hash.merge!({partially_filled: true}) if asset_enabled? && offboarding_form.form_data[:active_stakeholder_id].eql?(INITIATOR)
        initiator_hash
      end

      def form_name
        'employee_offboarding_form'
      end
    end
  end
end
