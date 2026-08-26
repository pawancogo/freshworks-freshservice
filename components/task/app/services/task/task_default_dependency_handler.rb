# frozen_string_literal: true
module Task
  class TaskDefaultDependencyHandler
    attr_accessor :parent_obj, :tasks_by_id
    def initialize(parent_obj:)
      @parent_obj = parent_obj
    end

    def get_tasks_by_taskable
      include_array = [:owner, :taskable, :group, :task_state, :flexifield_0, :flexifield_1, integrated_resources: { installed_application: :application }]
      @parent_obj_tasks = Account.current.itil_tasks.where(taskable_id: parent_obj.id, taskable_type: parent_obj.class.name).includes(include_array).order(:stack_rank)
      @tasks_by_position, @tasks_by_id = {}, {}
      construct_tasks_details
    end

    def construct_tasks_details
      dependency_enabled = parent_obj.task_dependency&.finish_to_start_dependency?
      position = 1
      @parent_obj_tasks.each do |task|
        stack_rank = dependency_enabled ? task.stack_rank : position
        @tasks_by_position[stack_rank] ||= []
        @tasks_by_position[stack_rank] << {id: task.id, display_id: task.display_id, taskable_id: task.taskable_id, status: task.status, deleted: task.deleted, stack_rank: task.stack_rank}
        @tasks_by_id[task.id] = task
        position += 1
      end
    end

    def construct_tasks_list
      tasks_list = Task::TaskLinkedList.new
      @tasks_by_position.each do |_position, tasks|
        tasks_list.insert_node(tasks, :tail)
      end
      tasks_list
    end
  end
end
