# frozen_string_literal: true
module Task
  class TaskProcessorService < ApplicationService
    include Task::TaskServiceHelper
    attr_accessor :parent_obj, :item, :task_params, :tasks_by_id, :action, :options, :result, :impacted_tasks
    REORDER_HANDLER = {
      default_dependency: Task::TaskDefaultDependencyHandler,
      completed_status_dependency: Task::TaskCompletedDependencyHandler
    }
    def initialize(parent_obj:, item: nil, task_params: {}, action: nil, options: {})
      @parent_obj = parent_obj
      @item = item
      @task_params = task_params
      @action = action
      @options = options
      @reorder_handler = set_reorder_handler(options)
      @task_list_required = construct_task_list_required?(task_params, action)
      load_tasks_list if @task_list_required
    end

    def call
      if @task_list_required
        tasks_list = @reorder_handler.construct_tasks_list
        get_impacted_tasks(tasks_list)
      else
        get_impacted_task
      end

      Rails.logger.info("impacted_tasks are #{impacted_tasks}")
      result
    end

    private

    def load_tasks_list
      @reorder_handler.get_tasks_by_taskable
      @tasks_by_id = @reorder_handler.tasks_by_id
    end

    def set_reorder_handler(options)
      reorder_type = options[:retain_completed_tasks] ? :completed_status_dependency : :default_dependency
      REORDER_HANDLER[reorder_type].new(parent_obj: parent_obj)
    end

    def get_impacted_tasks(tasks_list)
      modified_data = case action
                      when :create
                        insert_task(tasks_list)
                      when :update
                        update_task(tasks_list)
                      when :delete
                        delete_task(tasks_list)
      end
      modified_task, modified_node = modified_data[:task], modified_data[:node] if modified_data
      modify_tasks_list(tasks_list, modified_task, modified_node)
    end

    def get_impacted_task
      self.result = Task::TaskResponse.new(true, @item)
      self.impacted_tasks = [task_params.merge(action: action)]
    end

    def insert_task(tasks_list)
      if task_params[:reorder_params].blank?
        tasks_list.insert_node([task_params], :tail)
      else
        compute_and_reorder_tasks(tasks_list, task_params[:reorder_params], task_params[:stack_rank], task_params)
      end
    end

    def update_task(tasks_list)
      if task_params[:reorder_params].blank? && task_params[:stack_rank].blank?
        tasks_list.find_and_update(item.display_id, task_params)
      else
        task_data = tasks_list.delete_node(item.display_id)[:task]
        task_data = task_data&.merge(action: action)
        compute_and_reorder_tasks(tasks_list, task_params[:reorder_params], task_params[:stack_rank], task_data)
      end
    end

    def delete_task(tasks_list)
      tasks_list.delete_node(item.display_id)
    end

    def set_status_and_position(tasks_list, modified_task)
      all_impacted_tasks = tasks_list.modify_dependent_tasks({dependency_enabled: dependency_enabled?, dependency_toggled: dependency_toggled?})
      all_impacted_tasks << modified_task.merge(action: :delete) if action == :delete
      all_impacted_tasks
    end

    def modify_tasks_list(tasks_list, modified_task, modified_node)
      self.result = validate_task_status(modified_node, task_params, parent_obj, @item, options)
      if result.success
        self.impacted_tasks = set_status_and_position(tasks_list, modified_task)
      else
        self.impacted_tasks = []
      end
    end

    def compute_and_reorder_tasks(tasks_list, reorder_params, stack_rank, task_data)
      predecessor_stack_rank, successor_stack_rank = stackrank_from_input_params(reorder_params, stack_rank)

      if predecessor_stack_rank == nil
        tasks_list.insert_node([task_data], :head)
      elsif successor_stack_rank == nil
        tasks_list.insert_node([task_data], :tail)
      elsif predecessor_stack_rank == successor_stack_rank
        tasks_list.append_data_to_node(task_data, predecessor_stack_rank, reorder_params&.dig(:predecessor, :task_id)&.to_i)
      else
        tasks_list.insert_node([task_data], predecessor_stack_rank, reorder_params&.dig(:predecessor, :task_id)&.to_i)
      end
    end

    def stackrank_from_input_params(reorder_params, stack_rank)
      if reorder_params
        [reorder_params.dig(:predecessor, :stack_rank), reorder_params.dig(:successor, :stack_rank)]
      else
        case stack_rank
        when item.stack_rank - 1 # updating to adjacent predecessor
          [stack_rank, stack_rank]
        when 1 # updating to top
          [nil, stack_rank]
        else
          [stack_rank - 1, stack_rank]
        end
      end
    end
  end
end
