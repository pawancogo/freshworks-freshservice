# frozen_string_literal: true
module AuditLog
  module Transformers
    class CannedResponse < AuditLog::Transformers::ModuleTransformer
      RESPONSE_ATTRIBUTES = %i[title content_html folder_id access_type].freeze

      def initialize(entry, options = {})
        super
        @module_name = I18n.t('admin.audit_log.event_type.canned_response')
        @name = @properties[:title]
      end

      def humanize_create(humanized_changes)
        humanized_changes << Array.wrap(t('creation', { module_name: @module_name, name: @name }))
        RESPONSE_ATTRIBUTES.each do |attribute_name|
          change = case attribute_name
          when :access_type
            process_helpdesk_access_for_create(@properties[:access_type], @properties[:group_accesses])
          when :folder_id
            folder_name = get_canned_response_folder_name(get_folder_id)
            [t('set_attribute_as', { attribute_name: module_level_translation('folder_id'), attribute_val: folder_name })]
          when :content_html
            [t('set_attribute_quotes', { attribute_name: module_level_translation('content_html') })]
          when :title
            [t('set_attribute_as', { attribute_name: I18n.t('canned_responses.response_name'), attribute_val: @properties[:title] })]
          end
          humanized_changes.push(change) if change
        end
      end

      def transform_description
        return [] if helpdesk_access_type(@properties[:access_type]) == :users
        super
      end

      def humanize_update(humanized_changes, changed_attributes)
        RESPONSE_ATTRIBUTES.each do |attribute_name|
          next unless changed_attributes.key?(attribute_name)
          human_change = case attribute_name
          when :folder_id
            process_canned_response_folder_changes(changed_attributes[:folder_id])
          when :content_html
            t('update_large_fields_quotes', { field: module_level_translation('content_html') })
          when :title
            process_modified_attribute(I18n.t('canned_responses.response_name'), changed_attributes[:title])
          end
          humanized_changes.push(Array.wrap(human_change)) if human_change
        end
        humanized_changes.unshift([t('updation', { module_name: @module_name, name: @name })]) if humanized_changes.length > 1
      end

      def transform
        transformed_data = super
        return if transformed_data.blank?
        transformed_data[:object_url] = "/admin/canned_responses/folders/#{get_folder_id}/responses/#{@properties[:id]}"
        transformed_data
      end

      def object_linkable?
        return false if @action == 'destroy'
        true
      end

      private

      def get_folder_id
        @associations&.dig(:folder, :id)
      end

      def module_level_translation(key, options = {})
        translation_key = "admin.audit_log.canned_response.#{key}"
        I18n.t(translation_key, default: 'Attribute')
      end

      def process_modified_attribute(attribute_name, state_change)
        previous_val = get_value_or_default(state_change[0])
        new_val = get_value_or_default(state_change[1])
        I18n.t("audit_log.jolt_common.description.update_quotes", field: attribute_name, previous_val: previous_val, new_val: new_val)
      end
    end
  end
end
