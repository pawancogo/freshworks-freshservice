# frozen_string_literal: true
module Shared
  module Services
    class EntityService < ApplicationService
      attr_reader :entity_type, :entity_id
      MODULE_NAME_TO_CLASS_MAP = {
        problem: '::Problem::Services::PublicInterface',
        ticket_task: '::Task::Services::PublicInterface',
        problem_task: '::Task::Services::PublicInterface',
        change_task: '::Task::Services::PublicInterface'
      }
      def initialize(params)
        @entity_type = params[:module_type]
        @entity_id = params[:module_id].to_i
      end

      def entity
        public_interface.new.load_entity(entity_id: entity_id, entity_type: entity_type)
      end

      private

      def public_interface
        Object.const_get(MODULE_NAME_TO_CLASS_MAP[@entity_type.to_sym])
      end
    end
  end
end
