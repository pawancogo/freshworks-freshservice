# frozen_string_literal: true
module Problem
  module FormService
    class GlobalProblemDefaultFieldsProvider
      def get_fields(overriden_fields = load_overrides)
        field_templates = Problem::FormService::DefaultFieldsTemplateBuilder.new(overriden_fields: overriden_fields).build
        field_templates.sort_by!(&:position)
        build_all(field_templates)
      end

      private

      def load_overrides
        Itil::ProblemField.unscope(where: :active)
        .where(account_id: Account.current.id)
        .index_by(&:name)
        .transform_values { |record| ::Problem::Field::Override.new(record: record) }
      end

      def build_all(field_templates)
        field_templates.map do |field_template|
          ::FormService::Field::PayloadBuilder.new(template: field_template).build
        end
      end
    end
  end
end
