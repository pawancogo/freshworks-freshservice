# frozen_string_literal: true

module Rbac
  class RoleValidationError < StandardError
    attr_reader :invalid_permissions

    def initialize(message, invalid_permissions)
      super(message)
      @invalid_permissions = invalid_permissions
    end
  end
end
