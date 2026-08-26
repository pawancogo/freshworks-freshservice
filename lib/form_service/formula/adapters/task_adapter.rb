# frozen_string_literal: true

module FormService
  module Formula
    module Adapters
      # Adapter for Itil::ItTask formula field computation.
      # Implements BaseAdapter interface for Task module.
      #
      # Usage:
      #   adapter = TaskAdapter.new(task_form)
      #   FieldHandler.call(adapter: adapter, attributes: custom_field_attrs)
      #
      class TaskAdapter < BaseAdapter
        # @param source [Itil::ItTaskForm] The task form (not the task itself)
        # @param task_params [Hash] The full task params hash (for extracting default operand values)
        def initialize(source, task_params: {})
          super(source)
          @task_params = task_params.with_indifferent_access
        end

        def formula_fields
          @formula_fields ||= source.custom_fields.select(&:formula_field?)
        end

        def features_enabled?
          Account.current.features_included?(:formula_attachment_fields) &&
            Account.current.itsm_task_new_field_types?
        end

        # Extracts default operand values (title, due_date, etc.) from task params.
        # Unlike catalog items where operands come from the model instance,
        # task operands come from the request params since the task may not exist yet.
        def default_operands
          Itil::ItTaskFormField::DEFAULT_FORMULA_OPERANDS.each_with_object({}) do |field_name, hash|
            value = @task_params[field_name]
            hash[field_name] = value unless value.nil?
          end
        end

        def find_field_by_name(field_name)
          fields_by_name[field_name.to_s]
        end

        def account_id
          ''
        end

        private

        def fields_by_name
          @fields_by_name ||= source.custom_fields.index_by(&:name)
        end
      end
    end
  end
end
