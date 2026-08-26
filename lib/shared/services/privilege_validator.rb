# frozen_string_literal: true
module Shared
  module Services
    class PrivilegeValidator
      PRIVILEGE_MAP = {
        problem: :view_problems
      }.freeze

      attr_reader :module_type, :entity

      def initialize(module_type:, entity: nil)
        @module_type = module_type.to_sym
        @entity = entity
      end

      def privilege_present?
        task_module? ? task_privilege? : module_privilege?
      end

      private

      def task_module?
        ::Shared::Services::Constants::TASK_MODULES.include?(module_type)
      end

      def task_privilege?
        ::Task::Services::PrivilegeValidator.view_privilege?(
          module_type: module_type,
          entity: entity
        )
      end

      def module_privilege?
        ::Users::Acl::PublicInterface.privilege?(
          privilege: PRIVILEGE_MAP[module_type],
          entity: entity
        )
      end
    end
  end
end
