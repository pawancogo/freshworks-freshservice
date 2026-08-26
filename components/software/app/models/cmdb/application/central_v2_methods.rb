# frozen_string_literal: true
class Cmdb::Application
  module CentralV2Methods
    extend ActiveSupport::Concern

    def parse_model_changes(changes)
      return {} unless changes
      changes.keys.each do |key|
        public_send("parse_#{key}", changes, key) if respond_to?("parse_#{key}")
      end
      changes
    end

    %w(status_id application_type).each do |attr|
      define_method("parse_#{attr}") do |changes, key|
        name_key = (key.to_s.gsub('_id', '') + '_name').to_sym
        changes[key] = [changes[key].first, changes[key].last]
        changes[name_key] = [::Enrichment::Constant::DONT_CARE_VALUE, safe_send(name_key)]
      end
    end

    def parse_old_source_list(changes, key)
      changes[:sources] = [changes[key], source_names] unless changes[key].nil?
      changes.delete(:old_source_list)
    end

    def push_to_central_v2(params = collect_properties_v2)
      super
    end

    def central_v2_operation
      from_discovery ? :create : super
    end

    def collect_properties_v2(options = {})
      params = super
      if destroyed?
        # Pushing only basic fields for destroy
        params[:central_properties] = blueprint.render_as_hash(self, view: :associated_skeleton)
      end
      params
    end

    def custom_field_hash_v2
      fields = Account.current.cmdb_application_custom_fields_from_cache || []
      fields.each_with_object([]) do |cf, arr|
        arr.push({
          name: cf.name,
          column_name: cf.column_name,
          label: cf.label,
          value: custom_field["#{cf.name}"],
          type: cf.field_type.to_s
        })
      end
    end

    def central_custom_fields_data
      flexifield_data.previous_changes.each do |key, values|
        next unless key.start_with?('cf')
        @custom_field_changes[active_fields_column_name_map[key]] = values
      end
    end

    def central_custom_fields_text_data
      flexifield_text.previous_changes['blob']&.last.each do |key, new_value|
        old_value = flexifield_text.previous_changes['blob'].first.present? ? flexifield_text.previous_changes['blob'].first[key] : nil
        @custom_field_changes[active_fields_column_name_map[key]] = [ ::Enrichment::Constant::DONT_CARE_VALUE, new_value ] if old_value != new_value
      end
    end

    def active_fields_column_name_map
      @fields_column_name_map ||= active_fields.each_with_object({}) { |f, h| h[f.column_name] = f.name }
    end

    private

    def collect_model_changes_v2
      begin
        # setting @central_changes to empty hash to capture only current modification during update.
        @central_changes = {}
        @model_changes ||= {}
        collect_custom_field_changes
        collect_central_changes
      rescue => e
        NewRelic::Agent.notice_error(e)
        @central_changes = nil
      end
      true
    end

    def collect_custom_field_changes
      @custom_field_changes = {}
      central_custom_fields_data if flexifield_data.previous_changes.any?
      central_custom_fields_text_data if flexifield_text.previous_changes.any?
      @model_changes['custom_fields'] = @custom_field_changes if @custom_field_changes.any?
    end

    def collect_central_changes
      @central_changes.merge!(@model_changes.clone) unless @model_changes.nil?
      @central_changes.merge!(changes.symbolize_keys)
      @central_changes[:old_source_list] = old_source_list if old_source_list != source_names
      return unless @central_changes.key?(:additional_data)

      @central_changes[:additional_data].each do |field|
        field.slice!('notes', 'description')
      end
    end

    def push_to_central_v2?
      true unless central_v2_operation.eql?(:update) && changes.present? && (changes.keys & ['deleted']).any?
    end
  end
end
