# frozen_string_literal: true

class AuditLog::Transformers::ChangeConfig < AuditLog::Transformers::Base

  def initialize(entry, options = {})
    super(entry, options)
    @action = @entry.dig(:content,:properties,:deleted) ? :delete : @entry[:action]
  end

  def transform_description
    send(@entry[:content][:type])
  end

  private

  def t(key, options)
    I18n.t("audit_log.change_config.description.#{key}", **options)
  end

  def custom_translate(val)
    CustomTranslate.label(val)
  end

  def change_field
    properties = @entry[:content][:properties] || {}
    case @action.to_sym
    when :create
      Array.wrap(t('create_custom_field', { field_name: custom_translate(properties[:label]) }))
    when :delete
      Array.wrap(t('deleted_custom_field', { field_name: custom_translate(properties[:label]) }))
    when :update
      description
    end
  end

  def change_lifecycle
    properties = @entry[:content][:properties] || {}
    changes = @entry[:content][:changes] || {}
    return if changes[:status] && changes[:status][0] != Enrichment::Constant::DONT_CARE_VALUE
    case @action.to_sym
    when :update
      humanized_changes = []
      lifecycle_name = properties[:name]

      changes.map do |attribute, change| 
        case attribute
        when :status
          # because of a rare bug, status can be of the form: [2, 3]. Generally it's: ['*', {id: 1, name: 'status'}]
          # hence, we will need to accommodate both cases since feeds is immutable
          current_id = change.last[:id] rescue nil
          # to avoid iteration for toggled. toggled is added when the user has simply toggled the lifecycle's state.
          if current_id.nil? || changes.delete(:toggled)
            current_id ||= change.last
            state = current_id == StateMachine::StateFlow::STATES[:active] ? 'enabled' : 'disabled'
            humanized_changes << t('lifecycle_state', { lifecycle_name: lifecycle_name, state: I18n.t(state) })
          else
            humanized_changes << t('published', { lifecycle_name: lifecycle_name })
          end
        when :state_list
          humanized_changes << t('status_added', { lifecycle_name: lifecycle_name, status: change[:added].collect{|r| r[:name].to_s}.join(', ') }) if change[:added].present?
          humanized_changes << t('status_deleted', { lifecycle_name: lifecycle_name, status: change[:removed].collect{|r| r[:name].to_s}.join(', ') }) if change[:removed].present?
        when :reordered_states
          humanized_changes << t('reordered', { lifecycle_name: lifecycle_name }) if change
        when :state_transitions
          humanized_changes << t('transition_added', { lifecycle_name: lifecycle_name, transition: change[:added].collect{|r| r[:to_state].to_s}.join(', ') }) if change[:added].present?
          humanized_changes << t('transition_removed', { lifecycle_name: lifecycle_name, transition: change[:removed].collect{|r| r[:to_state].to_s}.join(', ') }) if change[:removed].present?
        when :state_properties
          humanized_changes << t('updated_locked_fields', { lifecycle_name: lifecycle_name, status: change[:field_lock_config][1].collect{|r| r[:name].to_s}.join(', ') }) if change[:field_lock_config][1].present?
        end
      end

      humanized_changes.compact
    end
  end

  def description
    changes = @entry[:content][:changes]
    properties = @entry[:content][:properties] || {}
    value = Array.wrap(t('updated_custom_field', {
        field_name: custom_translate(properties[:label]),
        field_type: I18n.t("audit_log.change_config.field_types.#{properties[:default] ? 'default' : 'custom'}")
    }))
    value << Array.wrap(t('renamed_custom_field', {
        new_value: custom_translate(changes[:label][1]),
        old_value: custom_translate(changes[:label][0]),
        field_type: I18n.t("audit_log.change_config.field_types.#{properties[:default] ? 'default' : 'custom'}")
    })) if changes[:label].present? && !changes.dig(:label, 1).nil?
    if properties[:field_type].eql?("default_change_type")
      all_types = Itil::ChangeTypeUtils.all_type_hash
      choice_changes = @entry[:content][:changes][:choices]
      return value unless choice_changes.present?
      enabled, disabled, renamed =  [], [], []
      choice_changes.each do |option|
        id = option[:option_id]
        ch = option[:changes]
        enabled << id if ch[:enabled] && !ch[:enabled][0] && ch[:enabled][1]
        disabled << id if ch[:enabled] && ch[:enabled][0] && !ch[:enabled][1]
        renamed << id if ch[:value]
      end
      enabled.each do |type|
        if renamed.include?(type)
          name_changes = choice_changes.detect{|item| item[:option_id] == type}[:changes][:value]
          value << t('rename_enable_message', {old_name: custom_translate(name_changes[0]), new_name: custom_translate(name_changes[1])})
        else
          value << t('enable_message', {name: custom_translate(all_types[type.to_s.to_i])})
        end
      end
      disabled.each do |type|
        if renamed.include?(type)
          name_changes = choice_changes.detect{|item| item[:option_id] == type}[:changes][:value]
          value << t('rename_disable_message', {old_name: custom_translate(name_changes[0]), new_name: custom_translate(name_changes[1])})
        else
          value << t('disable_message', {name: custom_translate(all_types[type.to_s.to_i])})
        end
      end
    end
    value
  end

  def ip_address(properties)
    fill_system(@entry[:ip_address],properties,false)
  end

  def object_name(properties)
    if @entry[:content][:type].eql?('change_field')
      custom_translate(properties[:label])
    else
      super
    end
  end

end
