# frozen_string_literal: true

module AuditLog
  module Transformers
    class ClosureRuleTicket < AuditLog::Transformers::ModuleTransformer
      include TransformerConstants

      TICKET_TRANSLATIONS = {
        "service_request" => "Service_Request",
        "major_incident" => "Major_Incidents",
        "incident" => "incident"
      }
      TICKET_TYPES = %w[service_request major_incident incident]

      def initialize(entry, options = {})
        super
        @module_name = I18n.t('closure_rules.title')
      end

      def humanize_update(humanized_changes, changes)
        set_changes_for_ticket(humanized_changes, changes[:config][0][:ticket], changes[:config][1][:ticket])
      end

      def set_changes_for_ticket(humanized_changes, old_closure_rules, new_closure_rules)
        new_closure_rules.keys.each do |config_key, _|
          next if config_key == :alert
          old_rules = old_closure_rules[config_key] || { closed: [], resolved: [] }
          find_and_set_changes(humanized_changes, old_rules, new_closure_rules[config_key], config_key.to_s)
        end
      end

      def get_ticket_condition(condition_type)
        TICKET_TYPES.include?(condition_type) ? "ticket_conditions_#{condition_type}" : "ticket_conditions"
      end

      def find_and_set_changes(humanized_changes, old_rules, new_rules, condition_type)
        removed_closed_rules = old_rules[:closed] - new_rules[:closed]
        new_closed_rules = new_rules[:closed] - old_rules[:closed]

        removed_changes = set_removed_rules(removed_closed_rules, new_closed_rules)
        added_changes = set_new_rules(new_closed_rules, removed_closed_rules)
        no_changes = removed_changes.empty? && added_changes.empty?
        ticket_condition = get_ticket_condition(condition_type)
        humanized_changes << set_modified_conditions_translation_string("#{ticket_condition}.to_close", condition_type) unless no_changes
        humanized_changes << removed_changes
        humanized_changes << added_changes

        removed_resolved_rules = old_rules[:resolved] - new_rules[:resolved]
        new_resolved_rules = new_rules[:resolved] - old_rules[:resolved]

        removed_changes = set_removed_rules(removed_resolved_rules, new_resolved_rules)
        added_changes = set_new_rules(new_resolved_rules, removed_resolved_rules)
        no_changes = removed_changes.empty? && added_changes.empty?
        humanized_changes << set_modified_conditions_translation_string("#{ticket_condition}.to_resolve", condition_type) unless no_changes
        humanized_changes << removed_changes
        humanized_changes << added_changes
        humanized_changes.flatten!
      end

      def set_modified_conditions_translation_string(val_key, type)
        I18n.t("audit_log.closure_rules.tickets.description_audit_enhanced.rule_status_changed", rule_name: I18n.t("closure_rules.#{val_key}", type: type))
      end

      def set_new_rules(new_rules, old_rules)
        humanized_changes = []
        new_rules.each do |rule|
          case rule
          when 'check_child_tickets_closed_or_resolved'
            if old_rules.include? 'check_child_tickets_closed'
              humanized_changes << I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.condition_modified_to_resolved')
            else
              humanized_changes << I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.condition_enabled_closed_or_resolved')
            end
          when 'check_child_tickets_closed'
            if old_rules.include? 'check_child_tickets_closed_or_resolved'
              humanized_changes << I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.condition_modified_to_closed')
            else
              humanized_changes << I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.condition_closed_enabled')
            end
          else
            humanized_changes << t('enabled_attribute', attribute_name: I18n.t("closure_rules.#{rule}"))
          end
        end
        humanized_changes
      end

      def set_removed_rules(removed_rules, new_rules)
        humanized_changes = []
        removed_rules.each do |rule|
          case rule
          when 'check_child_tickets_closed_or_resolved'
            humanized_changes << I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.disabled') if new_rules.exclude? 'check_child_tickets_closed'
          when 'check_child_tickets_closed'
            humanized_changes << I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.child_cases.disabled') if new_rules.exclude? 'check_child_tickets_closed_or_resolved'
          else
            humanized_changes << t('disabled_attribute', attribute_name: I18n.t("closure_rules.#{rule}"))
          end
        end
        humanized_changes
      end

      def object_type(content)
        'closure_rules_ticket'
      end

      def object_name(properties)
        I18n.t('audit_log.transformer.object_name.closure_rules_ticket')
      end

      private

      def object_linkable?
        false
      end
    end
  end
end
