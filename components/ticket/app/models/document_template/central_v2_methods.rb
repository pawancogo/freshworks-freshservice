# frozen_string_literal: true

class DocumentTemplate
  module CentralV2Methods
    extend ActiveSupport::Concern

    def collect_form_field_changes
      return {} if form_fields_after.blank?

      before_fields_by_label = (form_fields_before || []).index_by { |f| f[:label] }
      after_fields_by_label = form_fields_after.index_by { |f| f[:label] }

      # For creates: track all fields in after_fields
      # For updates: track common fields (fields that exist in both before and after)
      labels_to_process = form_fields_before.present? ?
        (before_fields_by_label.keys & after_fields_by_label.keys) :
        after_fields_by_label.keys

      form_fields_changes = collect_field_diff_changes(labels_to_process, before_fields_by_label, after_fields_by_label)
      return {} if form_fields_changes.empty?

      { fields: form_fields_changes }
    end

    # rubocop:disable Metrics/AbcSize, Cop/CopDisableFinder
    def collect_field_diff_changes(labels, before_fields, after_fields)
      field_diff_changes = []

      labels.each do |label|
        before_field = before_fields[label]
        after_field = after_fields[label]

        # For create operations, before_field will be nil
        before_field_type = before_field&.dig(:type)
        after_field_type = after_field[:type]

        field_type_changed = before_field_type != after_field_type

        before_field_required = before_field&.dig(:required)
        after_field_required = after_field[:required]

        field_required_changed = before_field_required != after_field_required
        next unless field_structure_changed?(field_type_changed, field_required_changed, before_field_type, after_field_type)

        before_changes = { label: before_field&.dig(:label) || after_field[:label] }
        after_changes = { label: after_field[:label] }

        # Add type changes
        if field_type_changed
          before_changes[:type] = before_field_type
          after_changes[:type] = after_field_type
        end

        # Add required changes
        if field_required_changed
          before_changes[:required] = before_field_required
          after_changes[:required] = after_field_required
        end

        add_choice_changes(before_changes, after_changes, after_field_type, before_field&.dig(:choices), after_field[:choices])
        add_field_options_changes(before_changes, after_changes, before_field&.dig(:field_options), after_field[:field_options])

        # Only add if there are actual changes (not just label)
        # Check if there are any keys besides label
        has_actual_changes = (before_changes.keys - [:label]).any? || (after_changes.keys - [:label]).any?
        field_diff_changes << [before_changes, after_changes] if has_actual_changes
      end

      field_diff_changes
    end
    # rubocop:enable Metrics/AbcSize, Cop/CopDisableFinder

    def field_structure_changed?(field_type_changed, field_required_changed, before_field_type, after_field_type)
      field_type_changed || field_required_changed || [:dropdown, :lookup].include?(before_field_type) || [:dropdown, :lookup].include?(after_field_type)
    end

    def add_choice_changes(before_changes, after_changes, after_field_type, before_choices, after_choices)
      return if after_field_type == :lookup
      return if before_choices == after_choices

      changed_choices = find_changed_choices(
        before_choices || [],
        after_choices || []
      )

      return if changed_choices.blank?

      before_changes[:choices] = changed_choices[:before]
      after_changes[:choices] = changed_choices[:after]
    end

    def add_field_options_changes(before_changes, after_changes, before_field_options, after_field_options)
      before_field_options = before_field_options || {}
      after_field_options = after_field_options || {}

      return unless field_options_changed?(before_field_options, after_field_options)

      # Duplicate to avoid mutating original hashes
      before_field_options = before_field_options.dup
      after_field_options = after_field_options.dup

      # Remove display_attribute for location data source
      before_field_options.delete(:display_attribute) if before_field_options[:data_source] == ::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations].to_s
      after_field_options.delete(:display_attribute) if after_field_options[:data_source] == ::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations].to_s

      before_changes[:field_options] = before_field_options
      after_changes[:field_options] = after_field_options
    end

    def field_options_changed?(before_field_options, after_field_options)
      return false if before_field_options == after_field_options

      # Only track changes if data_source or display_attribute are present
      after_field_options[:data_source].present? || after_field_options[:display_attribute].present?
    end

    def find_changed_choices(before_choices, after_choices)
      before_by_id = before_choices.index_by { |c| c[:id] }
      after_by_id = after_choices.index_by { |c| c[:id] }

      changed_before, changed_after = collect_modified_or_removed_choices(before_by_id, after_by_id)
      collect_added_choices(before_by_id, after_by_id, changed_before, changed_after)

      return nil if changed_before.empty? && changed_after.empty?

      { before: changed_before, after: changed_after }
    end

    def collect_modified_or_removed_choices(before_by_id, after_by_id)
      changed_before = []
      changed_after = []

      before_by_id.each do |id, before_choice|
        after_choice = after_by_id[id]
        if after_choice.nil?
          changed_before << before_choice
          changed_after << { id: id, value: nil }
        elsif before_choice[:value] != after_choice[:value]
          changed_before << before_choice
          changed_after << after_choice
        end
      end

      [changed_before, changed_after]
    end

    def collect_added_choices(before_by_id, after_by_id, changed_before, changed_after)
      after_by_id.each do |id, after_choice|
        next if before_by_id.key?(id)

        changed_before << { id: id, value: nil }
        changed_after << after_choice
      end
    end

    def serialize_form_fields
      return [] if form.blank?

      DocumentGenerator::DocumentTemplateFieldBlueprint.render_as_hash(form.fields, view: :show)
    end

    def capture_form_fields_before
      @form_fields_before = serialize_form_fields
    end

    def merge_form_fields_changes
      @form_fields_after = serialize_form_fields
      # Update @central_changes if it was already initialized (collect_model_changes ran first)
      field_changes = collect_form_field_changes
      @central_changes[:form] = field_changes if field_changes.present?
    end

    def collect_config_changes
      return {} unless configs_previously_changed? && @central_changes[:configs].present?
      new_configs = {}
      new_configs.merge!(collect_signature_changes)
      new_configs.merge!(collect_delete_documents_on_ticket_delete_changes)
      { configs: new_configs }
    end

    def collect_delete_documents_on_ticket_delete_changes
      config_changes = @central_changes[:configs]
      return {} unless !config_changes.first.try(:dig, 'delete_documents_on_ticket_delete').nil? || !config_changes.last.try(:dig, 'delete_documents_on_ticket_delete').nil?
      { delete_documents_on_ticket_delete: [config_changes.first.try(:dig, 'delete_documents_on_ticket_delete'), config_changes.last.try(:dig, 'delete_documents_on_ticket_delete')] }
    end

    # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Lint/RedundantCopDisableDirective, Metrics/PerceivedComplexity, Cop/CopDisableFinder
    def collect_signature_changes
      # todo: do we need to send placeholder details to central?
      return {} unless signature_info_changed? && signature_info.present?

      new_signatures = @central_changes[:configs].last['signature_info']
      sign_changes = {}
      previous_configs = @central_changes[:configs].first
      if previous_configs.present? && previous_configs['signature_info'].present?
        old_signatures = @central_changes[:configs].first['signature_info'].index_by { |sign| sign['name'] }
        sign_changes[:add] = []
        sign_changes[:reorder] = []
        new_signatures.each do |new_sign|
          old_sign = old_signatures[new_sign['name']]
          if old_sign.present?
            # reorder case
            next unless old_sign['order'] != new_sign['order']
            sign_changes[:reorder] << {name: new_sign['name'], order: [old_sign['order'], new_sign['order']]}
          else
            # new signatures case
            sign_changes[:add] << new_sign.slice('name', 'order')
          end
        end
        # Check for removed signatures
        removed_signatures = old_signatures.keys - new_signatures.map { |sign| sign['name'] }
        sign_changes[:removed] = removed_signatures.map do |name|
          old_signatures[name].slice('name', 'order')
        end unless removed_signatures.empty?
      else
        sign_changes[:add] = new_signatures.map { |sign| sign.slice('name', 'order') }
      end
      {signature_info: sign_changes}
    end
    # rubocop:enable Metrics/AbcSize, Metrics/CyclomaticComplexity, Lint/RedundantCopDisableDirective, Metrics/PerceivedComplexity, Cop/CopDisableFinder
  end
end
