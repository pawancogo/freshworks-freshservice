# frozen_string_literal: true
module Support
  module Itam
    module CiValidationChecks
      extend ActiveSupport::Concern
      include ::Itam::CiAssociationsHelpers

      private

      def ci_validation_required?
        Account.current.ham_enabled? && Account.current.itam_powered_from_device42?
      end
      # This method runs CI validation checks for the helpdesk ticket or itil change.
      # The current implementation follows the existing system behavior,
      # where the creation of the ticket/change proceeds even if the CI
      # association fails due to invalid CIs. The focus here is to ensure
      # the ticket/change is not blocked because of CI validation issues.
      # I have retained the same logic to maintain consistency.
      def run_ci_validation_checks
        model_key = detect_model_key
        return unless model_key

        itam_ci_params = params.dig(model_key, :device42_cmdb_requests_attributes)
        return if itam_ci_params.blank?

        normalize_itam_attributes_params(model_key)
        @itil_cis_delegator = ::Itil::CiAssociationsDelegator.new(params[model_key][:device42_cmdb_requests_attributes])
        if @itil_cis_delegator.valid?(action)
          params[model_key][:device42_cmdb_requests_attributes] = {
            asset_ids: @itil_cis_delegator.asset_ids,
            device_ids: @itil_cis_delegator.device_ids,
            resource_ids: @itil_cis_delegator.resource_ids,
            businessapp_ids: @itil_cis_delegator.businessapp_ids
          }
        else
          Rails.logger.error "CI Delegation failed for #{model_key} with errors: #{@itil_cis_delegator.errors.full_messages.join(', ')}"
          params[model_key].delete(:device42_cmdb_requests_attributes)
          return
        end
      end

      def detect_model_key
        [:helpdesk_ticket, :itil_change, :itil_form_template].find do |key|
          params[key]&.key?(:device42_cmdb_requests_attributes)
        end
      end

      def normalize_itam_attributes_params(model_key = :helpdesk_ticket)
        params[model_key][:device42_cmdb_requests_attributes] = params[model_key][:device42_cmdb_requests_attributes].permit(*::Itam::Constants::ALLOWED_ITAM_QUERY_FIELD_NAMES)
        params[model_key][:device42_cmdb_requests_attributes].each do |key, value|
          params[model_key][:device42_cmdb_requests_attributes][key] = value.split(',').map(&:strip).map(&:to_i).uniq
        end
      end
    end
  end
end
