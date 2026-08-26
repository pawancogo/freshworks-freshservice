# frozen_string_literal: true
module AuditLog
  module Transformers
    module ReferenceForm
      class BaseSharedField < AuditLog::Transformers::Base
        def initialize(entry, options = {})
          super(entry, options)
          @action = @entry.dig(:content, :properties, :deleted) ? :delete : @entry[:action]
        end

        def transform_description
          properties = @entry[:content][:properties] || {}
          entry_name = object_name(properties)
          %i(create delete).include?(@action.to_sym) ? Array.wrap(t("#{@action}", { field_name: entry_name })) : description(entry_name)
        end

        private

        def object_name(properties)
          (properties[:type] == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]) ? properties[:field_options][:content_name] : properties[:label]
        end

        def t(key, options)
          I18n.t("audit_log.shared_field.description.#{key}", **options)
        end

        def description(entry_name)
          changes = @entry[:content][:changes]
          value = Array.wrap(t('update', { field_name: entry_name }))
          value << Array.wrap(t('rename', { old_value: changes[:label][0], new_value: changes[:label][1] })) if changes[:label].present?
          value << archival_description(changes, entry_name) if archival_change?(changes)
          value
        end

        def archival_change?(changes)
          changes[:fo_archived].present?
        end

        def archival_description(changes, entry_name)
          archival_operation = (changes[:fo_archived][1] == 'true') ? 'archive' : 'unarchive'
          Array.wrap(t(archival_operation, { field_name: entry_name }))
        end
      end
    end
  end
end
