# frozen_string_literal: true
module Software
  class SaasDiscoveryValidation
    def self.create(params)
      "Software::SaasDiscoveryValidation::#{params[:action].classify}".constantize.new(params)
    end

    class Index < FilterValidation
      def initialize(request_params, item = nil, allow_string_param = true)
        super(request_params, item, allow_string_param)
      end

      attr_reader :integration, :status

      validates :integration, data_type: { rules: String, allow_nil: true }, custom_inclusion: { in: Software::SaasDiscoveryConstants::FO_APP_IDS }
      validates :status, data_type: { rules: String, allow_nil: true }, custom_inclusion: { in: Software::SaasDiscoveryConstants::STATUS_PARAMS }
    end

    class SyncNow < ApiValidation
      def initialize(request_params, item = nil, allow_string_param = true)
        super(request_params, item, allow_string_param)
      end

      attr_reader :integration, :config_id

      validates :integration, data_type: { rules: String, required: true }, custom_inclusion: { in: Software::SaasDiscoveryConstants::FO_APP_IDS }
      validates :config_id, data_type: { rules: String, required: true }
    end
  end
end
