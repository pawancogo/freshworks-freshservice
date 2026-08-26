# frozen_string_literal: true
module Task
  class TaskLinkedList
    def initialize
      @head = nil
      @tail = nil
    end

    def find_and_update(task_id, new_data)
      task_node = find_task_by_display_id(task_id)
      task, node = task_node[:task], task_node[:node]

      return {} if task.blank?
      task.merge!(new_data.symbolize_keys)

      { task: task, node: node }
    end

    def delete_node(task_id)
      task_node = find_task_by_display_id(task_id)
      task, node = task_node[:task], task_node[:node]

      return {} if task.blank?

      if node.data.count > 1
        remove_data_from_node(task_id)
      elsif (node == @head) && (node == @tail)
        @head = @tail = nil
      elsif node == @tail
        @tail = node.prev
        @tail.next = nil
      elsif node == @head
        @head = @head.next
        @head.prev = nil
      else
        node.prev.next = node.next
        node.next.prev = node.prev
      end

      { task: task, node: node }
    end

    def insert_node(data, insert_at_position = nil, task_id = nil)
      new_node = TaskNode.new(data)

      if insert_at_position == :head
        insert_at_head(new_node)
      elsif insert_at_position == :tail
        insert_at_tail(new_node)
      else
        node = task_id ? find_task_by_display_id(task_id)[:node] : find_node_by_position(insert_at_position)
        return {} if node.nil?

        new_node.prev = node
        new_node.next = node.next

        if node == @tail
          @tail = new_node
        else
          node.next.prev = new_node
        end

        node.next = new_node
        node
      end

      { task: data, node: new_node }
    end

    def append_data_to_node(data, position, task_id)
      node = task_id ? find_task_by_display_id(task_id)[:node] : find_node_by_position(position.to_i)
      return {} if node.nil?
      node.data.push(data)

      { task: data, node: node }
    end

    def modify_dependent_tasks(opts = {})
      position = 1
      task_to_open = false
      impacted_tasks = []
      each do |node|
        next if node.data.blank?
        node_hash = construct_node_hash(node, position)
        prev_tasks_completed = node_hash[:prev_tasks_completed]
        task_to_open = true if (node == @head || prev_tasks_completed) && node_hash[:incomplete_current_tasks]
        process_tasks(node, task_to_open, node_hash, position, impacted_tasks, opts)
        task_to_open = false
        position += 1
      end
      impacted_tasks
    end

    private

    def construct_node_hash(node, position)
      node_details = {}
      node_details[:update_position] = node.data.first[:stack_rank] != position
      node_details[:previous_node_present] = node.prev.present?
      node_details[:prev_tasks_completed] = node.prev.data.all? { |task| task[:status] == Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed] } if node_details[:previous_node_present]
      node_details[:incomplete_current_tasks] = node.data.any? { |task| task[:status] != Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed] }
      node_details
    end

    def construct_task_hash(task)
      task_details = {}
      task_details[:task_added_to_list] = false
      task_details[:modified_task] = task[:action] && task[:action].in?([:create, :update])
      task_details[:status] = task[:status]
      task_details
    end

    def process_tasks(node, task_to_open, node_hash, position, impacted_tasks, opts)
      node.data.each do |task|
        task_hash = construct_task_hash(task)
        Rails.logger.debug("task - #{task}, task_to_open - #{task_to_open}, current_task_status - #{task[:status]}, prev_tasks_completed - #{node_hash[:prev_tasks_completed]}, update_position - #{node_hash[:update_position]}, modified_task - #{task_hash[:modified_task]}")
        process_dependency_conditions(opts, task_to_open, task_hash, task, position, impacted_tasks, node_hash) if opts[:dependency_enabled]
        Rails.logger.debug("task - #{task}, task_added_to_list - #{task_hash[:task_added_to_list]}")
        modify_task_details(task: task, position: position, impacted_tasks: impacted_tasks) if (node_hash[:update_position] || (task_hash[:modified_task])) && !task_hash[:task_added_to_list]
      end
    end

    def process_dependency_conditions(opts, task_to_open, task_hash, task, position, impacted_tasks, node_hash)
      if task_to_open && task_hash[:status] == Task::Status::BLOCKED.to_i
        modify_task_details(task: task, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], position: position, impacted_tasks: impacted_tasks, task_hash: task_hash)
      elsif node_hash[:previous_node_present] && !node_hash[:prev_tasks_completed] && task_hash[:status] != Task::Status::BLOCKED.to_i
        modify_task_details(task: task, status: Task::Status::BLOCKED.to_i, position: position, impacted_tasks: impacted_tasks, task_hash: task_hash)
      end
    end

    def modify_task_details(task:, status: nil, position:, impacted_tasks:, task_hash: {})
      task[:status] = status if status
      task[:stack_rank] = position
      impacted_tasks << task
      task_hash[:task_added_to_list] = true
    end

    def empty?
      @head.nil?
    end

    def each
      __each { |node| yield(node) }
    end

    def node_by_task_display_id(display_id)
      current_node = nil
      each do |node|
        next unless node.data.any? { |task| task[:display_id] == display_id }
        current_node = node
        break
      end
      current_node
    end

    def __each
      curr_node = @head
      while curr_node
        yield curr_node
        curr_node = curr_node.next
      end
    end

    def find_task_by_display_id(display_id)
      node = node_by_task_display_id(display_id)
      return {} if node.nil?

      task = node.data.detect { |tasks| tasks[:display_id] == display_id }

      { task: task, node: node }
    end

    def remove_data_from_node(task_id)
      task_node = find_task_by_display_id(task_id)
      task, node = task_node[:task], task_node[:node]
      return {} if task.blank?

      node.data = node.data.reject! { |data| data == task }

      { task: task, node: node }
    end

    def insert_at_tail(node)
      if empty?
        @head = @tail = node
      else
        node.prev = @tail
        @tail.next = node
        @tail = node
      end
      node
    end

    def insert_at_head(node)
      if empty?
        @head = @tail = node
      else
        node.next = @head
        @head.prev = node
        @head = node
      end
      node
    end

    def find_node_by_position(position)
      return nil if position < 0
      curr_position = 1
      current_node = @head

      while current_node && curr_position < position
        current_node = current_node.next
        curr_position += 1
      end

      current_node
    end
  end

  class TaskNode
    attr_accessor :data, :prev, :next
    def initialize(data)
      @data = data
      @prev = nil
      @next = nil
    end
  end
end
