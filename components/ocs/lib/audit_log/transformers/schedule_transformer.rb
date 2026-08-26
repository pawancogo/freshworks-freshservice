# frozen_string_literal: true
module AuditLog
  module Transformers
    class ScheduleTransformer < BaseCore::OncallBaseTransformer
      def initialize(entity)
        @model_properties = entity[:content][:properties]
        @model_changes = entity[:content][:changes]
        @action = entity[:action]
        @actor = entity[:actor]
      end

      def transform_description
        if model_changes[:status] && model_changes[:status][1] == 'DELETED'
          @action = 'destroy'
          return delete
        end
        send("#{action}")
      end

      def root_object_id
        model_properties[:id]
      end

      def object_name
        model_properties[:name]
      end

      def get_action
        action
      end

      def base_description(action_type)
        t(action_type, { agent: actor[:name], name: model_properties[:name] })
      end

      private

      attr_reader :model_properties, :model_changes, :action, :actor

      def create
        generate_humanized_changes('create')
      end

      def update
        generate_humanized_changes('update')
      end

      def delete
        [t('delete', { agent: actor[:name], name: model_properties[:name] })]
      end

      def t(key, options)
        I18n.t("audit_log.oncall.description.schedule.#{key}", **options)
      end

      def name_create(humanized_changes, state_change)
        humanized_changes << t("name_create", { name: state_change[1] })
      end

      def product_agent_group_name_create(humanized_changes, state_change)
        humanized_changes << t("product_agent_group_name_create", { agent_group_name: state_change[1] })
      end

      def name_update(humanized_changes, state_change)
        humanized_changes << t("name_update", { name: state_change[1] })
      end
    end
  end
end
