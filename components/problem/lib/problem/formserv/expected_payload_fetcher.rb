# frozen_string_literal: true

module Problem
  module Formserv
    class ExpectedPayloadFetcher
      COMPARABLE_ATTRS = %i[name label field_type position required deleted column_name].freeze

      def fetch(form_scope:, workspace_id: nil)
        workspace_ids = resolve_workspace_ids(form_scope, workspace_id)
        fields = load_fields(workspace_ids)
        fields.map { |field| build_field_hash(field) }
      end

      private

      def resolve_workspace_ids(form_scope, workspace_id)
        if form_scope == "global"
          [::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
        else
          [::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, workspace_id.to_i].uniq
        end
      end

      def load_fields(workspace_ids)
        Itil::ProblemField
          .where(account_id: Account.current.id, workspace_id: workspace_ids)
          .includes(:picklist_values, :nested_fields)
          .order(:position)
      end

      def build_field_hash(field)
        hash = {}
        COMPARABLE_ATTRS.each do |attr|
          hash[attr] = field.public_send(attr)
        end
        hash[:id] = field.id.to_s
        hash[:choices] = build_choices(field) if field.picklist_values.present?
        hash[:fields] = build_nested_fields(field) if field.nested_fields.present?
        hash
      end

      def build_choices(field)
        field.picklist_values.map do |pv|
          {
            id: pv.id.to_s,
            value: pv.value,
            position: pv.position
          }
        end
      end

      def build_nested_fields(field)
        field.nested_fields.filter_map do |nf|
          next unless nf.level == 2

          {
            id: nf.id.to_s,
            name: nf.name,
            label: nf.label,
            level: nf.level
          }
        end
      end
    end
  end
end
