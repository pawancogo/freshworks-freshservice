# frozen_string_literal: true

module Freddy
  module Central
    class TicketFieldSuggesterHelper
      # Run on Pro → Enterprise plan upgrade.
      # Adds newly available Forest fields to config and emits field-create events (disabled).
      def sync_tfs_fields
        return unless account&.subscription

        merge_ml_tfs_config!
        dispatch_tfs_field_create_events(
          Helpdesk::MlTicketFieldSuggester::TICKET_FIELDS_FOR_FOREST_PLAN,
          enabled: false
        )
      end

      # Called when TFS feature is toggled from disabled to enabled.
      # Activates all currently allowed fields and emits create events as enabled.
      def activate_tfs_fields
        return unless account&.subscription

        Config.ml_tfs = current_config.merge(
          'enabled' => true,
          'eligible_fields' => allowed_fields_with_nested.uniq,
          'fields' => (current_fields | allowed_fields_with_nested).uniq,
          'threshold' => current_config['threshold'].presence || 'high'
        )
        rem_fields = allowed_fields - (current_fields & allowed_fields)
        dispatch_tfs_field_create_events(rem_fields, enabled: true)
      end

      def push_tfs_field_update_event(id:, name:, field_type:, enabled:, nested_fields: nil)
        return if id.blank?

        PushToCentral.new(account: account, user: User.current).dispatch_tfs_field_event(
          action: :update,
          model_properties: build_model_properties(id: id, name: name, field_type: field_type, enabled: enabled, nested_fields: nested_fields)
        )
      end

      def push_tfs_field_destroy_events(removed_fields:)
        return if removed_fields.blank?

        ticket_names = Array(removed_fields).map { |n| map_tfs_field_name(n, type: :ticket_field) }
        account.ticket_fields.where(name: ticket_names).ids.each do |field_id|
          PushToCentral.new(account: account).dispatch_tfs_field_event(action: :destroy, model_properties: { id: field_id })
        end
      end

      # Freddy Copilot addon removal (async worker): emit Central destroys for eligible_fields, then drop ml_tfs row.
      def cleanup_ml_tfs_after_freddy_copilot_removed
        removed_fields = Array(Config.ml_tfs_config&.[]('eligible_fields')).map(&:to_s).uniq
        push_tfs_field_destroy_events(removed_fields: removed_fields)

        Config.clear_cache_for(:ml_tfs)
        Config.ml_tfs&.destroy!
      end

      private

      def account
        @account ||= Account.current
      end

      def map_tfs_field_name(name, type:)
        s = name.to_s
        case type
        when :ticket_field
          Freddy::CopilotConstants::TFS_CONFIG_TO_TICKET_FIELD[s] || s.to_sym
        when :config
          Freddy::CopilotConstants::TFS_CONFIG_TO_TICKET_FIELD.key(s.to_sym) || s
        else
          raise ArgumentError, "TicketFieldSuggesterHelper: Invalid type: #{type.inspect}"
        end
      end

      def merge_nested_field_names(fields)
        field_names = Array(fields).map { |n| map_tfs_field_name(n, type: :ticket_field) }
        account.ticket_fields.where(name: field_names).includes(:nested_ticket_fields).flat_map do |field|
          field_name = map_tfs_field_name(field.name, type: :config)
          nested_field_names = field.nested_ticket_fields.map { |nf| nf.name.to_s }
          [field_name] + nested_field_names
        end.uniq
      end

      def build_tfs_field_create_model_properties(fields, enabled: true)
        return [] if fields.blank?

        field_names = Array(fields).map { |n| map_tfs_field_name(n, type: :ticket_field) }
        account.ticket_fields.where(name: field_names).includes(:nested_ticket_fields).map do |field|
          build_model_properties(
            id: field.id, name: field.name, field_type: field.field_type,
            enabled: enabled, nested_fields: field.nested_ticket_fields.presence
          )
        end
      end

      def allowed_fields
        @allowed_fields ||= begin
          if account.subscription.valid_predictive_intelligence_forest_plan?
            Helpdesk::MlTicketFieldSuggester::TICKET_FIELDS_FOR_PRO_PLAN +
              Helpdesk::MlTicketFieldSuggester::TICKET_FIELDS_FOR_FOREST_PLAN
          else
            Helpdesk::MlTicketFieldSuggester::TICKET_FIELDS_FOR_PRO_PLAN
          end
        end
      end

      def allowed_fields_with_nested
        @allowed_fields_with_nested ||= merge_nested_field_names(allowed_fields)
      end

      def current_config
        @current_config ||= (Config.ml_tfs_config || {}).with_indifferent_access
      end

      def current_fields
        @current_fields ||= Array(current_config['fields']).map(&:to_s).uniq
      end

      def current_eligible_fields
        @current_eligible_fields ||= Array(current_config['eligible_fields']).map(&:to_s).uniq
      end

      def merge_ml_tfs_config!
        Config.ml_tfs = current_config.merge(
          'eligible_fields' => allowed_fields_with_nested.uniq,
          'fields'          => (current_fields & allowed_fields_with_nested),
          'threshold'       => current_config['threshold'].presence || 'high'
        )
      end

      def dispatch_tfs_field_create_events(fields, enabled:)
        return if fields.blank?

        build_tfs_field_create_model_properties(fields, enabled: enabled).each do |props|
          PushToCentral.new(account: account).dispatch_tfs_field_event(action: :create, model_properties: props)
        end
      end

      def build_model_properties(id:, name:, field_type:, enabled:, nested_fields: nil)
        props = {
          id: id,
          name: name.to_s,
          field_type: field_type,
          enabled: enabled
        }
        props[:nested_fields] = Array(nested_fields).map { |nf| build_nested_field_model_properties(nf) } if nested_fields.present?
        props
      end

      def build_nested_field_model_properties(nested_field)
        {
          id: nested_field.id,
          name: nested_field.name,
          level: nested_field.level,
          ticket_field_id: nested_field.ticket_field_id
        }
      end
    end
  end
end
