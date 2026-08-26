# frozen_string_literal: true

module ServiceBot
  class PortalResponseBlueprint < Blueprinter::Base
    view :success do
      field :response_code
      field :response_data do |obj|
        {
          success: true,
          actionId: obj.action_id,
          data: obj.data,
          context: obj.context,
          metadata: obj.metadata
        }.compact
      end
    end

    view :failure do
      field :response_code
      field :response_data do |obj|
        {
          success: false,
          actionId: obj.action_id,
          error: obj.error,
          context: obj.context,
          metadata: obj.metadata
        }.compact
      end
    end
  end
end
