# frozen_string_literal: true
module Task
  class TaskDeleteService < ApplicationService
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
      result = delegator_validation(:delete)
      return result unless result.success
      delete_task
    end

    private

    def delete_task
      build_task_obj
      save_task_obj
    end

    def save_task_obj
      if @item.save
        build_response(success: true, item: @item)
      else
        build_response(success: false, item: @item)
      end
    end

    def build_task_obj
      update_params = {deleted: true}
      update_params.merge!(task_params.extract!(:is_dependent_task, :has_dependent_tasks))
      @item.assign_attributes(update_params)
    end
  end
end
