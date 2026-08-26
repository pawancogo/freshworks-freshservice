# frozen_string_literal: true

module Communication
  class CommunicationMessage
    module CentralV2Methods
      extend ActiveSupport::Concern
 
      def push_to_central_v2?
        # Push payload only on create
        transaction_include_any_action?([:create])
      end
    end
  end
end
