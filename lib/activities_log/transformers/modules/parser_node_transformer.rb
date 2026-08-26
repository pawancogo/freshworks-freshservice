# frozen_string_literal: true

module ActivitiesLog::Transformers::Modules::ParserNodeTransformer
  include Itil::ParserConstants

  def workflow_parser_create(changes)
    node_initialise(changes, :create)
    @humanized_changes[:sub_contents] ||= []
    @humanized_changes[:parser] = true
    parser_name = @changes.delete(:name)
    parser_title
    get_linkage_info(:create, :parser) # linkage info
    source_info(@changes[:source], :create)  # source of parser node
    sort_output_data(@changes[:output]) # sorting the output data with key to get in insertion order
    node_info(@changes[:output])
    get_next_node_linkage_on_create(:parser)
    get_node_name(parser_name, 'parser')
    @humanized_changes
  end

  def workflow_parser_update(changes)
    node_initialise(changes, :update)
    return {} if @changes.blank?
    parser_title
    parser_name = @changes.delete(:name)
    @humanized_changes[:sub_contents] ||= []
    source_info(@changes[:source], :update)  # source of parser node can remain unchanged in edit mode
    sort_output_data(@changes[:output])
    node_info(@changes[:output]) # Variables can be edited, added and deleted in output table in edit mode
    get_node_name(parser_name, 'parser')
    @humanized_changes
  end

  def workflow_parser_destroy(changes)
    node_initialise(changes, :destroy)
    @humanized_changes[:sub_contents] ||= []
    get_linkage_info(:delete, :parser)
    @humanized_changes
  end

  def sort_output_data(output)
    OUTPUT_DATA_TYPES.each do |output_type|
      output[output_type] = output[output_type].sort_by { |k, _v| k }.to_h
    end
  end

  def parser_title
    @humanized_changes[:content] = I18n.t("audit_log.workflow.parser.#{@operation}.parser_title", parser_title: @properties[:node_name]&.strip)
  end

  def source_info(source, operation)
    if(operation == :create)
      @humanized_changes[:sub_contents] << I18n.t('audit_log.workflow.parser.node.source.create', source: source[1] )
    elsif operation == :update && source[0] != source[1]
      @humanized_changes[:sub_contents] << I18n.t('audit_log.workflow.parser.node.source.update', old_source: source[0], new_source: source[1] )
    end
  end

  def parser_trans(key, options = {})
    I18n.t("audit_log.workflow.parser.#{key}", **options)
  end

  # rubocop:disable Metrics/AbcSize
  def node_info(output)
    output[:added].each do |_key, action_change|
      add_remove_data(action_change, 'added')
    end

    output[:edited].each do |_key, action_change|
      p_list = []
      # Eg- action_change can be {"name": ["Root_helpdesk_ticket_created_at", "Root_helpdesk_ticket_created_at_updated"], "path": "$.helpdesk_ticket.created_at", "type": ["String", "Object"]}
      action_change.each do |vl_key, vl_value|
        p_list << vl_key if vl_value.is_a?(Array)
      end
      next if p_list.empty?
      # p_list can be [[:name], [:path], [:type], [:name, :type], [:name, :path], [:path, :type], [:name, :path, :type]]
      p_list.sort!
      # translation when name in output is changed : Renamed output from {old_name} to {new_name} whose type is changed from {old_type} to {new_type}
      # translation when name is not changed in output: 'Edited path of Output %{name} from  %{old_path}</b> to %{new_path}
      p_name = p_list.include?(:name) ? "edited_with_name_#{p_list.length}" : "edited_#{p_list.length}"
      options = {value_type1: p_list[0] , name: action_change[:name], old_val1: action_change[p_list[0]][0], new_val1: action_change[p_list[0]][1]} # When any one of name,path,type of the output is changed
      options.merge!({value_type2: p_list[1], old_val2: action_change[p_list[1]][0], new_val2: action_change[p_list[1]][1]}) if PARSER_NODE_LIST.include? p_list # when any 2 of name,path,type of the output is changed
      options.merge!({value_type3: p_list[2], old_val3: action_change[p_list[2]][0], new_val3: action_change[p_list[2]][1]}) if PARSER_NODE_LIST[0].eql? p_list # when all 3 name,path,type of the output is changed
      @humanized_changes[:sub_contents] << I18n.t("audit_log.workflow.parser.node.output.#{p_name}", options)
    end

    output[:removed].each do |_key, action_change|
      add_remove_data(action_change, 'removed')
    end
  end
  # rubocop:enable Metrics/AbcSize

  def add_remove_data(action_change, key)
    p_index = key.eql?('added') ? 1 : 0
    @humanized_changes[:sub_contents] << I18n.t("audit_log.workflow.parser.node.output.#{key}", name: action_change[:name][p_index], path: action_change[:path][p_index], type: action_change[:type][p_index] )
  end
end
