# frozen_string_literal: true
class JamfDiscoveryValidation
  def self.create(params, action)
    "JamfDiscoveryValidation::#{action.to_s.classify}".constantize.new(params)
  end

  class  VerifyCredential < ApiValidation
    attr_accessor :credential_id

    validates :credential_id, required: true, custom_numericality: { allow_nil: false, only_integer: true, greater_than: 0, ignore_string: :allow_string_param }

    def initialize(request_params)
      super(request_params, nil, true)
    end
  end

  class Sync < ApiValidation
    attr_accessor :credential_id, :config_id, :overwrite_user_and_department

    validates :credential_id, required: true, custom_numericality: { allow_nil: false, only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
    validates :config_id, required: true, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
    validates :overwrite_user_and_department, data_type: { rules: 'Boolean' }

    def initialize(request_params)
      super(request_params, nil, true)
   end
  end

  class SyncStatus < ApiValidation
    attr_accessor :config_id

    validates :config_id, required: true, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }

    def initialize(request_params)
      super(request_params, nil, true)
    end
  end
end
