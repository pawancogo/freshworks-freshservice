# frozen_string_literal: true
class Ticket::SectionBlueprint < ApplicationBlueprint
  view :skeleton do
    field :label, extractor: CustomLocaleExtractor
    field :choice_ids do |obj, _options|
      obj.section_picklist_mappings.map(&:picklist_id)
    end
    field :ticket_field_ids do |obj, _options|
      obj.section_fields.active_field_ids
    end
    field :bo_lookup_field_conditions, if: -> (_obj, _options) { Account.current.ticket_custom_lookup? && Current.private_api? } do |obj, _options|
      obj.section_fields.bo_lookup_field_conditions
    end
  end

  view :config_export do
    fields :label, :api_name, :field_type
    association :section_picklist_mappings, blueprint: ::Ticket::SectionPicklistValueBlueprint, view: :config_export
    association :section_fields, blueprint: ::Ticket::SectionFieldBlueprint, view: :config_export do |obj, _options|
      obj.section_fields.active_ws_section_fields
    end
  end
end
