# frozen_string_literal: true

module InstanceManagement
  module Modules
    class SoftwareFieldConfiguration < ServiceFormFieldConfiguration
      private

      def service_form
        Account.current.cmdb_application_form
      end

      def construct_hyperlink(model)
        "/admin/application_fields"
      end
      alias_method :fallback_url, :construct_hyperlink
    end
  end
end
