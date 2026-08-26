# frozen_string_literal: true

module InstanceManagement
  module Modules
    class VendorFieldConfiguration < ServiceFormFieldConfiguration
      private

      def service_form
        Account.current.vendor_form
      end

      def construct_hyperlink(model)
        "/admin/vendor_fields"
      end
      alias_method :fallback_url, :construct_hyperlink
    end
  end
end
