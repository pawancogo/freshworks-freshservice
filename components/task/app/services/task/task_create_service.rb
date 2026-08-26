# frozen_string_literal: true
module Task
  class TaskCreateService < ApplicationService
    include Task::TaskServiceHelper
    attr_accessor :task_params, :skip_validation, :parent_obj, :item, :options, :task_parent_mod

    def initialize(item: nil, task_params:, skip_validation: false, parent_obj:, options: {})
      @task_params = task_params
      @skip_validation = skip_validation
      @parent_obj = parent_obj
      @task_parent_mod = "#{parent_obj.class.to_s.demodulize.downcase}_task"
      @options = options
    end

    def call
      create_task
    ensure
      RequestStore.delete(:task_business_rule_dependency_status)
    end

    private

    def create_task
      params_validation_result = params_validation(:create) unless skip_validation
      sanitize_params(:create)

      assign_protected

      if validate_business_rules?
        result = validate_business_rules(:create, params_validation_result)
        return result unless result.success
      else
        return params_validation_result if params_validation_result && !params_validation_result.success
      end

      build_task_obj
      result = delegator_validation(:create)
      return result unless result.success
      save_task_obj
    end

    def save_task_obj
      if @item.save!
        build_response(success: true, item: @item)
      else
        build_response(success: false, item: @item)
      end
    end

    def build_task_obj
      set_task_default_values
      set_system_changes
    end

    def assign_protected
      task_params[:stack_rank] = (parent_obj.itil_tasks.maximum(:stack_rank).to_i + 1) if task_params[:reorder_params].blank? && task_params[:stack_rank].blank?
      @item = Account.current.itil_tasks.build(parent_entity_task_params.merge(task_params))
      set_journey_taskable_if_needed
    end

    def set_journey_taskable_if_needed
      Task::Service::JourneyTaskableLoader.call(@item)
    end

    def set_task_default_values
      @item.set_base_values({add_to_google: @params_validator&.add_to_google, action: :create})
    end

    def set_system_changes
      @item.system_changes = options[:system_changes] if options[:system_changes]
    end
  end
end
