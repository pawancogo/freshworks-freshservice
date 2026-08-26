# frozen_string_literal: true
module Task
  class TaskUpdateService < ApplicationService
    include Task::TaskServiceHelper
    attr_accessor :item, :task_params, :skip_validation, :handler, :parent_obj, :options

    def initialize(item:, task_params:, skip_validation: false, parent_obj:, options: {})
      @item = item
      @task_params = task_params
      @skip_validation = skip_validation
      @parent_obj = parent_obj
      @task_parent_mod = "#{parent_obj.class.to_s.demodulize.downcase}_task"
      @options = options
    end

    def call
      update_task
    ensure
      RequestStore.delete(:task_business_rule_dependency_status)
      RequestStore.delete(:si_br_present)
    end

    private

    def update_task
      params_validation_result = params_validation(:update) unless skip_validation
      sanitize_params(:update)
      reset_task_attributes

      if validate_business_rules?
        result = validate_business_rules(:update, params_validation_result)
        return result unless result.success
      else
        return params_validation_result if params_validation_result && !params_validation_result.success
      end

      build_task_obj
      result = delegator_validation(:update)
      return result unless result.success
      save_task_obj
    end

    def save_task_obj
      if task_update_success?
        result = build_response(success: true, item: @item)
        result.options[:update_skipped_fields] = options[:update_skipped_fields] if options.key?(:update_skipped_fields)
        result
      else
        build_response(success: false, item: @item)
      end
    end

    def build_task_obj
      set_manual_ola
      @item.assign_attributes(task_params)
      set_task_default_values if !(@item.is_dependent_task && only_stack_rank_update?)
    end

    def set_task_default_values
      @item.set_base_values(options.merge({add_to_google: @params_validator&.add_to_google, action: :update}))
    end

    def set_manual_ola
      task_params[:manual_ola] = true if set_manual_ola?
    end

    def task_update_success?
      if only_stack_rank_update?
        @item.save!(touch: false)
      else
        @item.save!
      end
    rescue ActiveRecord::RecordInvalid => e
      # Validation failed - return false so error response is sent
      Rails.logger.error("Task update validation failed: #{e.message}")
      false
    end

    def only_stack_rank_update?
      @item.changes.key?(:stack_rank) && @item.changes.except(:stack_rank).blank?
    end

    def reset_task_attributes
      # discards unsaved changes made to the task
      @item.restore_attributes
    end
  end
end
