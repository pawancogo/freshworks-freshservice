# frozen_string_literal: true
module ActivitiesLog::Transformers::Modules::ExpressionNodeTransformer
  def workflow_expression_create(changes)
    node_initialise(changes, :create)
    get_expression_title
    @humanized_changes[:sub_contents] ||= []
    get_linkage_info(:create, :expression)
    expression_name = @changes.delete(:name)
    @changes = @changes.symbolize_keys
    tranform_exp_node_changes(@changes[:exp_body], 'exp_body', :create)
    tranform_exp_node_changes(@changes[:output_type], 'output_type', :create)
    get_node_name(expression_name, 'expression')
    get_next_node_linkage_on_create(:expression)
    @humanized_changes
  end

  def workflow_expression_update(changes)
    node_initialise(changes, :update)
    return {} if @changes.blank?
    get_expression_title
    @humanized_changes[:sub_contents] ||= []
    @changes = @changes.symbolize_keys
    tranform_exp_node_changes(@changes[:exp_body], 'exp_body', :update)
    tranform_exp_node_changes(@changes[:output_type], 'output_type', :update)
    expression_name = @changes.delete(:name)
    get_node_name(expression_name, 'expression')
    @humanized_changes
  end

  def workflow_expression_destroy(changes)
    node_initialise(changes, :destroy)
    @humanized_changes[:sub_contents] ||= []
    get_linkage_info(:delete, :expression)
    @humanized_changes
  end

  def tranform_exp_node_changes(node_info, key, operation)
    if(operation == :create)
      @humanized_changes[:sub_contents] << expression_trans("node.#{key}.#{operation}", {val: node_info[1] })
    elsif operation == :update && node_info && node_info[0] != node_info[1]
      @humanized_changes[:sub_contents] << expression_trans("node.#{key}.#{operation}", {old_val: node_info[0], new_val: node_info[1] })
    end
  end

  def get_expression_title
    @humanized_changes[:content] = expression_trans("#{@operation}.expression_title", {expression_title: @properties[:node_name]&.strip })
  end

  def expression_trans(key, options = {})
    I18n.t("audit_log.workflow.expression.#{key}", **options)
  end
end
