# frozen_string_literal: true
module Pom
  class PurchaseOrderFilterValidation < FilterValidation
    attr_accessor :workspace_id, :device_id, :part_id

    validates :workspace_id, custom_numericality: { only_integer: true, allow_nil: true, ignore_string: :allow_string_param }
    validates :device_id, custom_numericality: { only_integer: true, allow_nil: true, ignore_string: :allow_string_param }
    validates :part_id, custom_numericality: { only_integer: true, allow_nil: true, ignore_string: :allow_string_param }
  end
end
