# frozen_string_literal: true

module Task
  class EntityTaskActionService < ApplicationService
    def initialize(payload, action = :create, task = nil)
      @payload = payload.to_h
      @action = action
      @task = task
    end

    def call
      case @action
      when :create
        parent_obj = create_parent_object(@payload[:entity], @payload[:it_task][:taskable_type])
        ActiveRecord::Base.transaction do
          @task = create_task(@payload[:it_task], parent_obj)
          return @task if @task.errors.present?

          create_task_form(@payload[:form], @task.id) if @payload[:form].present? && @task.errors.blank?
          @task.reload
          set_journey_taskable_if_needed(@task)
        end
        @task
      when :update
        update
      else
        raise 'Invalid action'
      end
    end

    def update
      set_task_source
      # Journey is tableless; polymorphic taskable is never loaded from DB. Set it explicitly
      # before validation so ApiTasksDelegator#closed_parent? (task.taskable.closed?) does not see nil.
      set_journey_taskable_if_needed(@task)

      Task::TaskUpdateService.call(
        item: @task,
        task_params: @payload[:it_task].except(:id, :source, :manual_override),
        parent_obj: create_parent_object({id: @task.taskable_id}, @task.taskable_type),
        skip_validation: false,
        options: { journey_validator: true }
      ).item
    end

    def set_task_source
      source = @payload[:it_task]&.[](:source) || :none
      @task.source = source.to_sym
    end

    private

    def create_parent_object(entity_params, parent_type)
      parent_type.downcase.camelize.constantize.new(entity_params)
    end

    def set_journey_taskable_if_needed(task)
      Task::Service::JourneyTaskableLoader.call(task)
    end

    def create_task(it_task_params, parent_obj)
      Task::TaskCreateService.call(
        task_params: it_task_params,
        skip_validation: false,
        parent_obj: parent_obj,
        options: { total_tasks: 0 }
      ).item
    end

    def create_task_form(form_params, task_id)
      task_form_params = form_params.clone
      task_form_params[:service_form_id] = task_form_params[:id]
      task_form_params[:task_id] = task_id
      task_form_params.delete(:id)
      TaskForm.new(
        task_form_params
      ).save!
    end
  end
end
