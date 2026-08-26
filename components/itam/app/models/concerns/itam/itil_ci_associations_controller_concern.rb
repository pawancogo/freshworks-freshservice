# frozen_string_literal: true
module Itam
  module ItilCiAssociationsControllerConcern
    extend ActiveSupport::Concern
    include ::Itil::ApiChildObjectHelper
    include ::UtilityConcerns::StrongParameters
    include ::Itam::ItilCiAssociationsControllerResponder
    include ::Itam::CiAssociationsHelpers

    included do
      skip_before_action :load_object
      before_action :validate_itam_powered_from_device42, prepend: true
      before_action :permit_params, :load_parent_meta, :load_parent_object, :check_privilege
      before_action :validate_ci_association_params, only: [:associate, :associated_cis, :disassociate]
      before_action :load_itam_cmdb_requests, only: [:associated_cis]
      before_action :load_itam_cmdb_request, only: [:disassociate]
      before_action :ci_associations_delegator_validation, only: [:associate, :disassociate]
    end

    def associate
      @parent.update(permit_hash({ device42_cmdb_requests_attributes: device42_cmdb_request_values }))
      render_itil_ci_response({}, @itil_cis_delegator.invalid_ids, @itil_cis_delegator.all_empty)
    end

    def associated_cis
      data_retriever = Itam::AssociatedCisAndServicesDataRetriever.new(@cmdb_requests, params[:association_type])
      @cmdb_requests = data_retriever.call
      render_base_error(:internal_error, 500, {prepend_msg: 'The response from Device42 is an empty hash, '}) and return if data_retriever.parsed_response.blank?
      render_itil_ci_response(get_response(@cmdb_requests, @cmdb_requests_total_entries), data_retriever.invalid_ids)
    end

    def disassociate
      @cmdb_request.reanalyse_impacts = true # Triggers re-analysis of impacts upon disassociation
      @cmdb_request.destroy
      head :no_content
    end

    private

    def validate_itam_powered_from_device42
      log_and_render_404 unless Account.current.itam_powered_from_device42?
    end

    def accessible_permit_keys
      case action
      when :associate
        Itam::Constants::ALLOWED_ITAM_QUERY_FIELD_NAMES
      when :disassociate
        Itam::Constants::ALLOWED_DISASSICIATE_FIELDS
      end
    end

    def device42_cmdb_request_values
      {
        asset_ids: @itil_cis_delegator.asset_ids,
        device_ids: @itil_cis_delegator.device_ids,
        resource_ids: @itil_cis_delegator.resource_ids,
        businessapp_ids: @itil_cis_delegator.businessapp_ids,
        added_by: Itam::Cmdb::Request::ADDED_BY[:user]
      }
    end

    def load_itam_cmdb_requests
      params[:page] ||= ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page]
      params[:per_page] ||= ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
      @cmdb_requests, @cmdb_requests_total_entries = attached_cmdb_requests(@parent, params[:association_type], params[:page], params[:per_page])
    end

    def load_itam_cmdb_request
      @cmdb_request = @parent.cmdb_requests.find_by(id: params[:itam_cmdb_request_id])
      render_request_error(:invalid_id, :bad_request, id: params[:itam_cmdb_request_id]) and return unless @cmdb_request
      @delegation_params = { Itam::Constants::CI_CATEGORY_VS_QUERY_FIELD_NAME_MAPPING[@cmdb_request.item_type_name] => [@cmdb_request.item_id] }
    end
  end
end
