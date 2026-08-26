# frozen_string_literal: true

module ServiceBot
  module Responses
    class TaskModuleResponse < Response
      attr_accessor :task_action, :task_type, :template, :translations, :values, :message

      def initialize(args)
        @task_action = args[:task_action].to_sym
      end

      def blueprint_view
        template.present? ? :card_response : :text_response
      end
    end
  end
end
