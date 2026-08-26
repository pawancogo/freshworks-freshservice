# frozen_string_literal: true
module Workflow
  module Exceptions
    module Subflow
      class ParentTriggerEventContextNotPresent < Workflow::Exceptions::Base::BaseError; end
      class SubflowDataMismatch < Workflow::Exceptions::Base::BaseError; end
      class SubflowNodeIdNotFound < Workflow::Exceptions::Base::BaseError; end
    end
  end
end
