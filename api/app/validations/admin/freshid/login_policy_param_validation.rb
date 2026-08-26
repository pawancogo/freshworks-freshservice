# frozen_string_literal: true

module Admin
  module Freshid
    class LoginPolicyParamValidation < ApiValidation
      validates :entrypoint_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }, allow_nil: true

      private

      attr_reader :entrypoint_id
    end
  end
end
