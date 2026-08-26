# frozen_string_literal: true
module Contract
  class ContractFilterValidation < FilterValidation
    attr_accessor :workspace_id, :device_id, :resource_id, :asset_id
    validates :workspace_id, custom_numericality: { only_integer: true, allow_nil: true, ignore_string: :allow_string_param }, if: -> { @action.eql?('index') }
    validates :device_id, custom_numericality: { only_integer: true, allow_nil: true, ignore_string: :allow_string_param }, if: -> { Account.current.itam_powered_from_device42? && @action.eql?('index') }
    validates :resource_id, custom_numericality: { only_integer: true, allow_nil: true, ignore_string: :allow_string_param }, if: -> { Account.current.itam_powered_from_device42? && @action.eql?('index') }
    validates :asset_id, custom_numericality: { only_integer: true, allow_nil: true, ignore_string: :allow_string_param }, if: -> { Account.current.itam_powered_from_device42? && @action.eql?('index') }
  end
end
