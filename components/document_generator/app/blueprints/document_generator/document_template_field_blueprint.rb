# frozen_string_literal: true

module DocumentGenerator
  class DocumentTemplateFieldBlueprint < ApplicationBlueprint
    view :common_view do
      fields :id, :label, :name, :required, :position

      field :type do |field|
        DocumentTemplateForm::TYPE_TO_NAME[field.type] || field.type
      end
    end

    view :show do
      include_view :common_view

      field :choices, if: ->(_field_name, _field, _options) { _field.choices.present? } do |field|
        field.choices.map { |c| { id: c.id, position: c.position, value: c.value } }
      end

      field :field_options, if: ->(_field_name, _field, _options) { _field.field_options.present? } do |field|
        opts = field.field_options
        options = {}

        if opts['data_source'].present?
          options[:link] = opts['link'] || '/lookup_choices'
          options[:data_source] = opts['data_source']
          options[:display_attribute] = opts['display_attribute'] if opts['display_attribute'].present?
        end

        options
      end
    end

    view :config_export do
      include_view :common_view
      field :field_options

      field :choices, if: ->(_field_name, _field, _options) { _field.choices.present? } do |field|
        field.choices.map { |c| { id: c.id, position: c.position, value: c.value, internal_name: c.internal_name } }
      end
    end
  end
end
