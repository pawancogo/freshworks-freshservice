# frozen_string_literal: true

module Itam
  class ContractCiAssociationsController < Itam::ApplicationController
    include ::UtilityConcerns::StrongParameters
    include ::Itam::ItilCiAssociationsControllerResponder
    include ::Itam::CiAssociationsHelpers

    before_action :permit_params, :load_object, :validate_ci_association_params, :ci_associations_delegator_validation, only: [:associate]

    # TODO: Implement associate endpoint
    def associate
      contract_items_attributes = {
        asset_ids: @itil_cis_delegator.asset_ids,
        device_ids: @itil_cis_delegator.device_ids,
        resource_ids: @itil_cis_delegator.resource_ids
      }
      @item.contract_items_attributes = contract_items_attributes
      @item.save
      render_itil_ci_response({}, @itil_cis_delegator.invalid_ids, @itil_cis_delegator.all_empty)
    end

    private

    def scoper
      current_account.cmdb_contracts
    end

    def load_object
      @item = scoper.joins(:renewals).permissible(current_user).find_by(display_id: params[:id])
      log_and_render_404 unless @item
    end

    def accessible_permit_keys
      Itam::Constants::ALLOWED_QUERY_FIELD_NAMES_CONTRACTS
    end
  end
end
