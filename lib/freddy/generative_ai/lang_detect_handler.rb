# frozen_string_literal: true
module Freddy
  module GenerativeAi
    class LangDetectHandler
      def initialize(params:)
        @params = params
      end

      def call
        push_to_rts unless internal
        @params[:messages].each do |message|
          Freddy::GenerativeAi::LangDetect::Updater.new(message: message).call
        end
      end

      private

      def push_to_rts
        Rts::Sender.new(context: @params[:context], message: @params[:freddy]).call
      end

      def internal
        @params[:context][:internal]
      end
    end
  end
end
