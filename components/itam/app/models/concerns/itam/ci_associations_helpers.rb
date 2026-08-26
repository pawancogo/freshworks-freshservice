# frozen_string_literal: true
module Itam
  module CiAssociationsHelpers
    extend ActiveSupport::Concern

    def validate_ci_association_params
      validation_params = @validation_params || params
      @itil_cis_validation = ::Itil::CiAssociationsValidation.create(validation_params)
      render_errors(@itil_cis_validation.errors, @itil_cis_validation.error_options) unless @itil_cis_validation.valid?(action)
    end

    def ci_associations_delegator_validation
      delegation_params = @delegation_params || params
      @itil_cis_delegator = ::Itil::CiAssociationsDelegator.new(delegation_params)
      render_custom_errors(@itil_cis_delegator, true) unless @itil_cis_delegator.valid?(action)
    end

    # Retrieves CMDB requests associated with the given requestable.
    # It filters the CMDB requests based on the association type and paginates the results.
    # @param requestable [Object] The requestable for which the associated CMDB requests are being fetched.
    # @param association_type [String/Symbol] The type of association(cis, services) to filter the CMDB requests.
    # @return [Array] An array containing the CMDB requests and the total number of entries.
    def attached_cmdb_requests(requestable, association_type, page, per_page)
      cmdb_requests = requestable.cmdb_requests.public_send(association_type).order(:id).paginate(page: page, per_page: per_page)
      # convert to array to avoid multiple db calls while iterating
      [cmdb_requests.to_a, cmdb_requests.total_entries]
    end
  end
end
