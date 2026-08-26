# frozen_string_literal: true
module InstanceManagement
  module Modules
    class PurchaseOrderEmailNotificationConfiguration < InstanceManagement::Core::Configuration
      include InstanceManagement::Modules::Concerns::EmailNotificationConcern

      private

      def module_name
        'purchase_order'
      end
    end
  end
end
