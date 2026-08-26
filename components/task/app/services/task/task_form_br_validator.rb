# frozen_string_literal: true

module Task
  class TaskFormBrValidator
    include Task::BusinessRuleValidationHelper

    attr_reader :item, :task_params, :parent_obj, :options

    def initialize(task:, task_params:, private_api: false)
      @item = task
      @parent_obj = task&.taskable
      @task_parent_mod = @parent_obj ? "#{@parent_obj.class.to_s.demodulize.downcase}_task" : nil
      @task_params = normalize_params(task_params)
      @skip_validation = false
      @options = { private_api?: private_api }
    end

    def validate
      return success_result unless validate_business_rules?

      execute_validation(:update)
    end

    private

    def normalize_params(params)
      hash = case
             when params.respond_to?(:to_unsafe_h) then params.to_unsafe_h
             when params.respond_to?(:to_h) then params.to_h
             else params || {}
      end
      hash.symbolize_keys
    end

    def success_result
      build_response(success: true, item: @item)
    end

    def build_response(success:, item:)
      Task::TaskResponse.new(success, item)
    end

    def execute_validation(action)
      br_validator = build_br_validator(action)
      validation_result = br_validator.validate

      return success_result unless br_error?(validation_result)
      return success_result if validation_result.success?
      return success_result unless validation_result.errors.any?

      failure_response(validation_result)
    end
  end
end
