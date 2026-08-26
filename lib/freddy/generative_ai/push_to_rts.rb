# frozen_string_literal: true
module Freddy
  module GenerativeAi
    class PushToRts
      def initialize(params:)
        @params = params
      end

      def call
        Rts::Sender.new(context: @params[:context], message: @params).call
      end
    end
  end
end
