# frozen_string_literal: true

module Ticket
  class PostIncidentReportTemplatesFilterValidation
    def self.call(params, action)
      const_get(action.classify).new(params)
    end

    class Index < FilterValidation
      def initialize(request_params, item = nil, allow_string_param = true)
        super(request_params, item, allow_string_param)
      end

      validates :ticket_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }, required: true

      private

      attr_accessor :ticket_id
    end
  end
end
