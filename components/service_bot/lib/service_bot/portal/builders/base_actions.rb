# frozen_string_literal: true
module ServiceBot
  module Portal
    module Builders
      class BaseActions
        def initialize(params:, item: nil)
          @params = params
          @item = item
        end
        def build
          {
            "id": id,
            "text": text,
            "type": type,
            "data": data
          }
        end

        private

        def first_response
          @params[:responses]&.first || {}
        end

        def conversation_id
          @params[:conversation_id]
        end

        def id
          raise NotImplementedError, "Subclasses must define `id`"
        end

        def type
          raise NotImplementedError, "Subclasses must define `type`"
        end

        def text
          raise NotImplementedError, "Subclasses must define `text`"
        end

        def data
          {}
        end
      end
    end
  end
end
