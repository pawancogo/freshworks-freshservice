# frozen_string_literal: true

module Itam
  class TicketCiAssociationsController < Itam::ApplicationController
    include Constants
    include ::Ticket::TicketObjectLoader
    include ::UtilityConcerns::StrongParameters
    include ::Itam::ItilCiAssociationsControllerResponder
    include ::Itam::CiAssociationsHelpers

    before_action :validate_itam_powered_from_device42, prepend: true
    before_action :permit_params, :load_object, :after_load_object, :validate_ci_association_params, only: [:associate, :associated_cis, :disassociate, :find_replacement]
    before_action :validate_is_loaner_service_request, :set_params_required_to_find_replacement, only: [:find_replacement]
    before_action :validate_ticket_type, only: [:associate]
    before_action :load_itam_cmdb_requests, only: [:associated_cis]
    before_action :load_itam_cmdb_request, only: [:disassociate]
    before_action :ci_associations_delegator_validation, only: [:associate, :disassociate]

    def associate
      asset_params = {
        device42_cmdb_requests_attributes: {
          asset_ids: @itil_cis_delegator.asset_ids,
          device_ids: @itil_cis_delegator.device_ids,
          resource_ids: @itil_cis_delegator.resource_ids,
          businessapp_ids: @itil_cis_delegator.businessapp_ids,
          added_by: Itam::Cmdb::Request::ADDED_BY[:user]
        }
      }
      @item.update(asset_params)
      render_itil_ci_response({}, @itil_cis_delegator.invalid_ids, @itil_cis_delegator.all_empty)
    end

    def associated_cis
      data_retriever = Itam::AssociatedCisAndServicesDataRetriever.new(@cmdb_requests, params[:association_type])
      @cmdb_requests = data_retriever.call
      render_base_error(:internal_error, 500, {prepend_msg: 'The response from Device42 is an empty hash, '}) and return if data_retriever.parsed_response.blank?
      render_itil_ci_response(get_response(@cmdb_requests, @cmdb_requests_total_entries), data_retriever.invalid_ids)
    end

    def disassociate
      @cmdb_request.destroy
      head :no_content
    end

    def find_replacement
      data_retriever = Itam::FindReplacementDataRetriever.new(params, @catalog_item, @requested_catalog_item)
      devices = data_retriever.call
      meta = request_meta(data_retriever.meta['total_count']) if data_retriever.meta.present?
      @json_response = { devices: devices, meta: meta }.to_json
      render '/json_response', status: :ok
    end

    private

    def validate_itam_powered_from_device42
      log_and_render_404 unless Account.current.itam_powered_from_device42?
    end

    def validate_is_loaner_service_request
      render_request_error(:invalid_parent_ticket, 400, id: params[:id]) and return unless @item.loaner_service_request?
    end

    def validate_ticket_type
      access_denied if @item.loaner_service_request?
    end

    def set_params_required_to_find_replacement
      @requested_catalog_item = @item.requested_catalog_items.first
      @catalog_item = @requested_catalog_item.item
    end

    def accessible_permit_keys
      case action
      when :associate
        Itam::Constants::ALLOWED_ITAM_QUERY_FIELD_NAMES
      when :disassociate
        Itam::Constants::ALLOWED_DISASSICIATE_FIELDS
      when :find_replacement
        Itam::Constants::ALLOWED_FIND_REPLACEMENT_FIELDS
      end
    end

    # returns the catalog_requested_item in case of loaner service request or else returns the helpdesk_ticket itself
    def get_item
      # Need to handle for Impacted Services if required in future
      item = @item.requested_catalog_items.first if @item && @item.loaner_service_request?
      item || @item
    end

    def load_itam_cmdb_requests
      params[:page] ||= ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page]
      params[:per_page] ||= ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
      @cmdb_requests, @cmdb_requests_total_entries = attached_cmdb_requests(get_item, params[:association_type], params[:page], params[:per_page])
    end

    def load_itam_cmdb_request
      @cmdb_request = get_item.cmdb_requests.find_by(id: params[:itam_cmdb_request_id])
      render_request_error(:invalid_id, :bad_request, id: params[:itam_cmdb_request_id]) and return if @cmdb_request.blank?
      @delegation_params = { Itam::Constants::CI_CATEGORY_VS_QUERY_FIELD_NAME_MAPPING[@cmdb_request.item_type_name] => [@cmdb_request.item_id] }
    end

    def load_archive_supported_actions
      [:associated_cis]
    end
  end
end
