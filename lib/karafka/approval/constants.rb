# frozen_string_literal: true

module Karafka
  module Approval
    module Constants
      ALL_APPROVAL_PAYLOAD_TYPES = %w[approval_create approval_update approval_destroy approval_set_update approval_set_create].freeze
      APPROVAL_SET_PAYLOAD_TYPES = %w[approval_set_update approval_set_create].freeze
    end
  end
end
