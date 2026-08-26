# frozen_string_literal: true
class WorkflowExecutionLogsBuilder
  NODE_TYPES = {
    parser: Workflow::NodeTypes::PARSER,
    condition: Workflow::NodeTypes::CONDITION,
    web_request: Workflow::NodeTypes::WEB_REQUEST,
    orchestration: Workflow::NodeTypes::ORCHESTRATION,
    timer: Workflow::NodeTypes::TIMER,
    timer_callback: Workflow::NodeTypes::TIMER,
    expression: Workflow::NodeTypes::EXPRESSION,
    event: Workflow::NodeTypes::EVENT,
    reader: Workflow::NodeTypes::READER,
    action: Workflow::NodeTypes::ACTION
  }.freeze

  def initialize
    @exec_log = {}
    set_thread_context
  end

  # Class methods for convenience
  def self.log_node(node_type, evaluate_on, workflow, wf_node, event_id = nil, print_path = false, &block)
    begin
      builder = new
      builder.set_node_context(node_type, workflow, wf_node, event_id)
             .set_evaluate_on_context(evaluate_on)
             .print_path(print_path)

      yield(builder) if block_given?

      builder.build(:json)
    rescue StandardError => e
      Rails.logger.error("[WorkflowExecutionLog] Error in log_node: #{e.message}\nBacktrace: #{e.backtrace.join("\n")}")
      nil
    end
  end

  def self.log_node_error(node_type, evaluate_on, workflow, wf_node, event_id = nil)
    log_node(node_type, evaluate_on, workflow, wf_node, event_id) do |builder|
      builder.status(HTTP::Status::INTERNAL)
    end
  end

  # Node context setters
  def action(val); set_if_present(:act, val); end

  # Status and data setters
  def status(val); set_if_present(:sc, val); end  # Changed from :st to :sc
  def node_data(val); set_if_present(:nd, val); end
  def result(val); set_if_present(:res, val); end  # Changed from :r to :res

  # Context management methods
  def set_node_context(node_type, workflow, wf_node, event_id = nil)
    return self unless workflow

    begin
      # Node type and path
      @exec_log[:nt] = node_type
      append_path(node_type)

      # Workflow context: use root (parent) workflow when inside a loop so filtering by workflow title works
      root_workflow = root_workflow_for_log(workflow)
      @exec_log[:wid] = root_workflow.id
      @exec_log[:wn] = root_workflow.name

      # Node details
      @exec_log[:wfn] = wf_node

      # Event ID - For tracking workflow execution path
      @exec_log[:ev] = event_id

      self
    rescue StandardError => e
      Rails.logger.error("[WorkflowExecutionLog] Error in set_node_context: #{e.message}\nBacktrace: #{e.backtrace.join("\n")}")
      self
    end
  end

  def set_evaluate_on_context(evaluate_on)
    return self unless evaluate_on

    begin
      @exec_log[:mid] = evaluate_on.id        # Changed from :m to :mid
      @exec_log[:mtp] = evaluate_on.class.name # Changed from :mt to :mtp

      self
    rescue StandardError => e
      Rails.logger.error("[WorkflowExecutionLog] Error in set_evaluate_on_context: #{e.message}\nBacktrace: #{e.backtrace.join("\n")}")
      self
    end
  end

  def print_path(print_path)
    return self unless print_path
    @exec_log[:p] = Thread.current[:wf_path]
  end

  def build(format = :string)
    begin
      case format
      when :json
        FsLogger.workflow_exec(@exec_log.to_json)
      end
    rescue StandardError => e
      Rails.logger.error("[WorkflowExecutionLog] Error in build: #{e.message}\nBacktrace: #{e.backtrace.join("\n")}")
      nil
    end
  end

  def set_if_present(key, val)
    @exec_log[key] = val unless val.nil?
    self
  end

  private

  def set_thread_context
    begin
      # Account context
      @exec_log[:a] = Account.current.id

      # Execution context
      @exec_log[:jid] = Current.wf_jid
      @exec_log[:wj] = Thread.current[:ev_jid]

      self
    rescue StandardError => e
      Rails.logger.error("[WorkflowExecutionLog] Error in set_thread_context: #{e.message}\nBacktrace: #{e.backtrace.join("\n")}")
      self
    end
  end

  def append_path(node_type)
    return self unless node_type && NODE_TYPES[node_type.to_sym]

    # Ensure thread-local variable is always a mutable string
    Thread.current[:wf_path] ||= +''
    Thread.current[:wf_path] = Thread.current[:wf_path].dup if Thread.current[:wf_path].frozen?

    # Append to the thread-local variable
    Thread.current[:wf_path] << NODE_TYPES[node_type.to_sym].dup
    self
  end

  # When workflow is a loop block, return the parent workflow so logs can be filtered by main workflow title
  def root_workflow_for_log(workflow)
    return workflow unless Account.current.loop_blocks_enabled? && workflow.respond_to?(:loop_block?) && workflow.loop_block?

    parent_node = Workflow::WorkflowNodeMapping.find_by(account_id: Account.current.id, subflow_id: workflow.id)&.node
    parent_node&.workflow || workflow
  end
end
