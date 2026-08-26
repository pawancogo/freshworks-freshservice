# frozen_string_literal: true
module ActivitiesLog::Transformers::Modules::WebrequestNodeTransformer
  WEBREQUEST_AUDIT_AUTH_TYPES = { 1 => 'API key', 2 => 'Basic auth', 3 => 'No auth'}

  def workflow_webrequest_create(changes)
    node_initialise(changes, :create)
    get_webrequest_title
    @humanized_changes[:sub_contents] ||= []
    get_linkage_info(:create, :webrequest)
    webrequest_name = @changes.delete(:name)
    tranform_changes
    get_node_name(webrequest_name, 'webrequest')
    get_next_node_linkage_on_create(:webrequest)
    @humanized_changes
  end

  def workflow_webrequest_update(changes)
    node_initialise(changes, :update)
    return {} if @changes.blank?
    get_webrequest_title
    @humanized_changes[:sub_contents] ||= []
    webrequest_name = @changes.delete(:name)
    tranform_changes
    get_node_name(webrequest_name, 'webrequest')
    @humanized_changes
  end

  def workflow_webrequest_destroy(changes)
    node_initialise(changes, :destroy)
    @humanized_changes[:sub_contents] ||= []
    get_linkage_info(:delete, :webrequest)
    @humanized_changes
  end

  # rubocop:disable Metrics/PerceivedComplexity, Metrics/AbcSize, Metrics/CyclomaticComplexity
  def tranform_changes
    @changes = @changes.symbolize_keys
    @changes[:request_type][1] = Va::Webhook::Constants::REQUEST_TYPE[@changes.dig(:request_type, 1)].upcase
    @changes[:auth_type][1] = WEBREQUEST_AUDIT_AUTH_TYPES[@changes.dig(:auth_type, 1)]
    if @operation == :create
      @changes.each do |webrequest_type, value|
        if Itil::WorkflowWebrequestCentralMethods::WEBREQUEST_FIELDS.include?(webrequest_type) && value == true
          webrequest_transform(webrequest_type, webrequest_type)
        elsif value.is_a?(Array) && value[1].present?
          webrequest_transform(webrequest_type, value[1])
        end
      end
    elsif @operation == :update
      @changes[:request_type][0] = Va::Webhook::Constants::REQUEST_TYPE[@changes.dig(:request_type, 0)].upcase if @changes.dig(:request_type, 0).present?
      @changes[:auth_type][0] = WEBREQUEST_AUDIT_AUTH_TYPES[@changes.dig(:auth_type, 0)] if @changes.dig(:auth_type, 0).present?
      @changes.each do |webrequest_type, value|
        next if webrequest_type == :auth_key || webrequest_type == :auth_value
        if (webrequest_type == :headers) && (value == true)
          webrequest_transform(webrequest_type, webrequest_type)
        elsif value.is_a?(Array) && value[1].present? && (value[0].present? && value[0] != value[1])
          @humanized_changes[:sub_contents] << I18n.t("audit_log.workflow.webrequest.node.#{@operation}.#{webrequest_type}", old_value: value[0], new_value: value[1])
        elsif webrequest_type == :osr_config && !value[0].present? && value[1].present?
          @humanized_changes[:sub_contents] << I18n.t("audit_log.workflow.webrequest.node.create.#{webrequest_type}", webrequest_type: value[1])
        end
      end
    end
  end
  # rubocop:enable Metrics/PerceivedComplexity, Metrics/AbcSize, Metrics/CyclomaticComplexity

  def get_webrequest_title
    @humanized_changes[:content] = webrequest_trans("#{@operation}.webrequest_title", {webrequest_title: @properties[:node_name]&.strip })
  end

  def webrequest_trans(key, options = {})
    I18n.t("audit_log.workflow.webrequest.#{key}", **options)
  end

  def webrequest_transform(webrequest_type, webrequest_value)
    @humanized_changes[:sub_contents] << I18n.t("audit_log.workflow.webrequest.node.#{@operation}.#{webrequest_type}", webrequest_type: webrequest_value)
  end
end
