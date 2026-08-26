# frozen_string_literal: true

module Entity
  class EntityFormField
    include ::Formserv::FormField
    include ::Formserv::CentralService

    inherits_field field_choice_class: 'Entity::EntityFormFieldChoice', form_id: 'entity_form_id'
    alias_method :required_for_agent, :required
    alias_method :field_name, :name

    include ::Formserv::FormFieldOverridableMethods

    before_save :trim_label, if: proc { label.length > 255 }
    after_save :hard_delete, if: :deleted?

    central_publishable central_target: :entity_field, blueprint: EntityFormFieldBlueprint, formserv: true

    FIELD_NAME_LABEL_TRANSLATION = {
      name: 'itil.entity.form_fields.label.name',
      status: 'itil.entity.form_fields.label.status',
      description: 'itil.entity.form_fields.label.description',
      email_domains: 'itil.entity.form_fields.label.email_domains',
      workspace_ids: 'itil.entity.form_fields.label.workspace_ids',
      language: 'itil.entity.form_fields.label.language',
      timezone: 'itil.entity.form_fields.label.timezone'
    }.freeze

    FIELD_NAME_PLACEHOLDER_TRANSLATION = {
      name: 'itil.entity.form_fields.placeholder.name',
      description: 'itil.entity.form_fields.placeholder.description',
      email_domains: 'itil.entity.form_fields.placeholder.email_domains',
      workspace_ids: 'itil.entity.form_fields.placeholder.workspace_ids',
      language: 'itil.entity.form_fields.placeholder.language',
      timezone: 'itil.entity.form_fields.placeholder.timezone'
    }.freeze

    FIELD_NAME_HINT_TRANSLATION = {
      email_domains: 'itil.entity.form_fields.hint.email_domains',
      workspace_ids: 'itil.entity.form_fields.hint.workspace_ids'
    }.freeze

    def label
      if name.blank? || (name =~ /^cf/) || custom?
        @label
      else
        I18n.t(FIELD_NAME_LABEL_TRANSLATION[name.to_sym])
      end
    end

    def placeholder
      if name.blank? || (name =~ /^cf/) || custom?
        @placeholder
      else
        FIELD_NAME_PLACEHOLDER_TRANSLATION[name.to_sym].present? ? I18n.t(FIELD_NAME_PLACEHOLDER_TRANSLATION[name.to_sym]) : ''
      end
    end

    def hint
      if name.blank? || (name =~ /^cf/) || custom?
        @hint
      else
        key = FIELD_NAME_HINT_TRANSLATION[name.to_sym]
        key.present? ? I18n.t(key) : ''
      end
    end

    def multi_select_field?
      field_type.in?(%i[custom_multi_select_dropdown custom_multi_select_checkbox])
    end

    def all_lookup_field?
      false
    end

    def choices_hash(t_flag = false)
      return {} unless choices

      case field_type
      when :custom_dropdown, :custom_multi_select_dropdown, :custom_multi_select_checkbox, :custom_radio
        choices.each_with_object({}) do |choice, hash|
          hash[choice.id] = t_flag ? CustomTranslate.label(choice.value) : choice.value
        end
      else
        {}
      end
    end

    def hard_delete
      super({})
    end

    def choices_id_to_value
      @choices_id_to_value ||= choices.each_with_object({}) { |choice, res| res[choice.id.to_i] = choice.value }
    end

    def choices_value_to_id
      @choices_value_to_id ||= choices_id_to_value.invert
    end

    def field_display_name
      name.to_s.sub(/^cf_/, '')
    end

    def translated_choices
      choices.collect { |choice| [choice.id, CustomTranslate.label(choice.value)] }
    end
  end
end
