# frozen_string_literal: true

module Itam
  class CmdbRequestsController < Itam::ApplicationController
    include ::Itam::CiAssociationsHelpers

    skip_before_action :load_object
    before_action :validate_itam_powered_from_device42, prepend: true
    before_action :load_itam_cmdb_request, only: [:destroy]
    before_action :ci_associations_delegator_validation, only: [:destroy]

    def destroy
      @cmdb_request.destroy
      head :no_content
    end

    private

    def validate_itam_powered_from_device42
      log_and_render_404 unless Account.current.itam_powered_from_device42?
    end

    def load_itam_cmdb_request
      @cmdb_request = Account.current.cmdb_requests.find_by(id: params[:id])
      render_request_error(:invalid_id, :bad_request, id: params[:id]) and return unless @cmdb_request
      @delegation_params = { Itam::Constants::CI_CATEGORY_VS_QUERY_FIELD_NAME_MAPPING[@cmdb_request.item_type_name] => [@cmdb_request.item_id] }
    end
  end
end
