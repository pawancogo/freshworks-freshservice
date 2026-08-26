# frozen_string_literal: true

module Entity
  class EntityForm < ServiceForm
    include FormService::CustomFieldConfig
    include ::Formserv::FormFieldCentralMethods
    include ::UtilityConcerns::CentralService

    belongs_to_account

    after_commit :clear_cache, prepend: true

    formserv_configs form: :entity

    FORM_OPTIONS = {
      unique_attributes: 'name, label'
    }.freeze

    acts_as_form field_class: 'Entity::EntityFormField',
                 form_id: 'entity_form_id',
                 legacy_field_types_support: true,
                 custom_legacy_field_types: FS_CUSTOM_LEGACY_FIELD_TYPES

    central_publishable central_target: :entity_form, formserv: true

    def field_id_to_column_name
      @field_id_to_column_name ||= fields_with_choices.each_with_object({}) { |f, res| res[f.id] = f.column_name }
    end

    def fields_with_choices
      custom_fields.select { |f| f.field_type.in?(%i[custom_dropdown custom_radio custom_multi_select_dropdown custom_multi_select_checkbox]) }
    end

    def clear_cache
      Rails.logger.info "EntityForm:: Clear cache called for account: #{account.id}"
      account.clear_entity_form_from_cache
    end
  end
end
