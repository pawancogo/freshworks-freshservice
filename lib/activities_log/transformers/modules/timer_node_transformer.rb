# frozen_string_literal: true
module ActivitiesLog::Transformers::Modules::TimerNodeTransformer
  TIMER_TRANSFORM = {
    time_format: {'1' => 'seconds', '2' => 'minutes', '3' => 'hours', '4' => 'days'},
    based_on_type: {'1' => 'auto_bh', '2' => 'manual_bh'},
    based_on_value: {'1' => 'calendar_hours', '2' => 'business_hours'}
  }
  TIMER_ATTRS = %I(time_value time_format based_on_value based_on_type based_on_id)

  def workflow_timer_create(changes)
    node_initialise(changes, :create)
    get_timer_title
    @humanized_changes[:sub_contents] ||= []
    get_linkage_info(:create, :timer)
    timer_name = @changes.delete(:name)
    tranform_timer_node_changes
    get_node_name(timer_name, 'timer')
    get_next_node_linkage_on_create(:timer)
    @humanized_changes
  end

  def workflow_timer_update(changes)
    node_initialise(changes, :update)
    return {} if @changes.blank?
    get_timer_title
    @humanized_changes[:sub_contents] ||= []
    timer_name = @changes.delete(:name)
    tranform_timer_node_changes
    get_node_name(timer_name, 'timer')
    @humanized_changes
  end

  def workflow_timer_destroy(changes)
    node_initialise(changes, :destroy)
    @properties[:node_name] = @properties[:name]
    @humanized_changes[:sub_contents] ||= []
    get_linkage_info(:delete, :timer)
    @humanized_changes
  end

  def tranform_timer_node_changes
    @changes = @changes.symbolize_keys
    transform_changes_value
    (@operation == :create) ? transform_create_changes : transform_update_changes
  end

  def transform_update_changes
    @changes.each do |timer_attr, value|
      next unless value.is_a?(Array) && value[1].present? && value[0] != value[1]
      timer_update_transform(timer_attr, value)
    end
  end

  def  transform_create_changes
    @changes.each do |timer_attr, value|
      next unless value.is_a?(Array) && value[1].present?
      timer_create_transform(timer_attr, value[1])
    end
  end

  def get_timer_title
    options = {timer_title: @properties[:node_name]&.strip }
    @humanized_changes[:content] = I18n.t("audit_log.workflow.timer.#{@operation}.timer_title", **options)
  end

  def timer_attr_translation(key)
    I18n.t("js_translations.timer_node.#{key}")
  end

  def timer_create_transform(timer_attr, timer_value)
    @humanized_changes[:sub_contents] << I18n.t("audit_log.workflow.timer.node.#{@operation}.#{timer_attr}", timer_value: timer_value)
  end

  def timer_update_transform(timer_attr, value)
    @humanized_changes[:sub_contents] << I18n.t("audit_log.workflow.timer.node.#{@operation}.#{timer_attr}", old_value: value[0], new_value: value[1])
  end

  def timer_trans(key, options = {})
    I18n.t("audit_log.workflow.timer.#{key}", **options)
  end

  def transform_changes_value
    @changes.each do |timer_attr, value|
      old_value, new_value = value
      if TIMER_TRANSFORM.key?(timer_attr)
        @changes[timer_attr][0] = timer_attr_translation(TIMER_TRANSFORM[timer_attr][old_value]) unless old_value.nil?
        @changes[timer_attr][1] = timer_attr_translation(TIMER_TRANSFORM[timer_attr][new_value]) unless new_value.nil?
      elsif timer_attr == :based_on_id
        business_hour_changes(timer_attr, old_value, new_value)
      end
    end
  end

  def business_hour_changes(timer_attr, old_value, new_value)
    @changes[timer_attr][0] = Account.current.business_calendar.find_by(id: old_value)&.name unless old_value.nil?
    @changes[timer_attr][1] = Account.current.business_calendar.find_by(id: new_value)&.name unless new_value.nil?
  end
end
