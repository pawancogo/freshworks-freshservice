# frozen_string_literal: true

module InstanceManagement
  module Modules
    class PurchaseOrderFieldConfiguration < ServiceFormFieldConfiguration
      def export(model)
        Pom::PurchaseOrderFieldBlueprint.render_as_hash(model, view: :config_export)
      end

      private

      def service_form
        Account.current.purchase_order_form
      end

      def construct_hyperlink(model)
        "/admin/purchase_order_fields"
      end
      alias_method :fallback_url, :construct_hyperlink
    end
  end
end
