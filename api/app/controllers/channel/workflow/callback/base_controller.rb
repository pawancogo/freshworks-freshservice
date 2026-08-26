# frozen_string_literal: true

module Channel
  module Workflow
    module Callback
      class BaseController < ApiApplicationController
        include Channel::Internal::InternalServicesConcern

        skip_before_action :load_object
        before_action :validate_idempotency

        private

        def validate_idempotency
          raise NotImplementedError
        end

        def allowed_permit_action?
          true
        end
      end
    end
  end
end
