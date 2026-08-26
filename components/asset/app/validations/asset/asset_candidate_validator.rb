# frozen_string_literal: true
module Asset
  class AssetCandidateValidator
    def self.call(params)
      const_get(params[:action].classify).new(params)
    end

    class Index < FilterValidation
      def initialize(request_params, item = nil, allow_string_param = true)
        super(request_params, item, allow_string_param)
      end

      attr_accessor :trashed, :only
      validates :trashed, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }
      validates :only, custom_inclusion: { in: %w(count) }
    end

    class AssociateAsset < ApiValidation
      attr_accessor :service_id
      validates :service_id, required: true, custom_numericality: { allow_nil: false, only_integer: true, greater_than: 0 }
    end

    class Destroy < ApiValidation
      def initialize(request_params, item = nil, allow_string_param = true)
        super(request_params, item, allow_string_param)
      end

      attr_accessor :source_id
      validates :source_id, required: true, custom_numericality: { allow_nil: false, only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
    end
  end
end
