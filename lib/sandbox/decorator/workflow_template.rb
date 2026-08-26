class Sandbox::Decorator::WorkflowTemplate

  include Sandbox::Handler::DiffDecorator
  include Sandbox::Constants

  def decorate_data(diff)
    wf_node_model = WORKFLOW_NODE_MODEL.underscore.to_sym
    wf_model = WORKFLOW_SYMBOL
    nest_child_under_parent(diff, wf_node_model, wf_model) if diff[wf_node_model].present?
    remove_position_to_nil(diff, wf_model)
  end

  private
    def remove_position_to_nil(diff, wf_model)
      diff[wf_model].each do |operation, data|
        if operation.eql?(OPERATION_MODIFIED) || operation.eql?(OPERATION_CONFLICT)
          data.each do |file_id, changes|
            changes.delete(:name) if changes[:status] && changes[:status].last.eql?(Workflow::STATES[:archive])
            changes.delete(:position) if changes.key?(:position) && (changes[:position].first.nil? || changes[:position].last.nil?)
          end
        end
      end
    end
end