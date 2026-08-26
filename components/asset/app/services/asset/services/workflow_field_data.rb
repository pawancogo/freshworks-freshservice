# frozen_string_literal: true
module Asset
  module Services
    class WorkflowFieldData < AssetFieldData
      attr_accessor :source

      def initialize(args = {})
        super
        self.source = args[:source]
        self.fetch_choices = (source == 'placeholder') ? false : !(Cmdb::CmdbHelper::WF_CONFIG[field['field_name']]&.[](source)&.key?('choices'))
      end

      def call
        super
        wf_field = Cmdb::CmdbHelper::WF_CONFIG[field['field_name']][source]
        return field if wf_field.nil?
        if wf_field.is_a?(Array)
          field[source] = wf_field
        else
          configure_field_properties(wf_field)
        end
        field
      end

      private

      def add_additional_choices(additional_choices)
        field['additional_choices'] = []
        additional_choices.each do |choice|
          field['additional_choices'] << Asset::Services::AssetFieldChoices.new(choice).call
        end
      end

      def configure_field_properties(wf_field)
        if wf_field&.key?('choices')
          field['choices'] = wf_field['choices'].present? ? Asset::Services::AssetFieldChoices.new(wf_field['choices']).call : []
        end
        add_additional_choices(wf_field['additional_choices']) if wf_field['additional_choices']
        wf_field.each { |key, value| field['field_options'][key.to_s] = value }
      end
    end
  end
end
