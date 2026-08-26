# frozen_string_literal: true
module AuditLog
  module Transformers
    class AgentSkill < AuditLog::Transformers::Base
      def transform_description
        @agent_skill_properties = @entry[:content][:properties] || {}
        @user_association = @entry.dig(:content, :associations, :user) || {}
        humanize_state_changes(@action, @entry[:content][:changes] || {})
      end

      private

      def humanize_state_changes(action, changes)
        case action.to_sym
        when :update
          humanized_changes = []
          skill_name = get_skill_name(@agent_skill_properties[:skill_id])
          return if skill_name.blank?

          changes.each do |attribute, state_change|
            case attribute.to_sym
            when :proficiency
              skill_proficiency_changes(state_change, humanized_changes, skill_name)
            end
          end
          humanized_changes.compact
        end
      end

      def skill_proficiency_changes(proficiency_array, humanized_changes, skill_name)
        return unless proficiency_array.is_a?(Array) && proficiency_array.size == 2

        old_proficiency, new_proficiency = proficiency_array
        old_proficiency_name = SkillCore::Constants::PROFICIENCY_LEVELS[old_proficiency] || 'None'
        new_proficiency_name = SkillCore::Constants::PROFICIENCY_LEVELS[new_proficiency] || 'None'

        humanized_changes << t('skill_proficiency_update', {
          skill_name: skill_name,
          old_proficiency: old_proficiency_name,
          new_proficiency: new_proficiency_name
        })
      end

      def t(key, options = {})
        I18n.t("audit_log.agent.description_audit_enhanced.#{key}", **options)
      end

      def object_type(content)
        'agent'
      end

      def audit_object_id
        agent_id
      end

      def agent_id
        @agent_skill_properties[:agent_id]
      end

      def object_name(properties = @agent_skill_properties)
        get_agent_from_cache(agent_id)&.name
      end

      def display_id
        get_agent_from_cache(agent_id)&.id
      end

      def object_current_id
        agent_id
      end

      def get_agent_from_cache(agent_id)
        return nil if agent_id.nil?
        ::Account.current.agents_from_cache.find { |i| i.user_id == agent_id.to_i }
      end

      def fill_system(val, properties, user_val)
        val.to_i.eql?(0) ? I18n.t('audit_log.transformer.system') : (user_val && @actor) ? get_agent_from_cache(@actor[:id])&.name : val
      end

      def get_skill_name(skill_id)
        ::SkillCore::Services::PublicInterface.load_skill(skill_id)&.dig(:name)
      end

      def get_user_id
        agent_id
      end
    end
  end
end
