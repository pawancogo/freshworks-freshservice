# frozen_string_literal: true

module AuditLog
  module Transformers
    class ClosureRuleProblem < AuditLog::Transformers::ModuleTransformer
      include TransformerConstants

      def initialize(entry, options = {})
        super
        @module_name = I18n.t('closure_rules.title')
      end

      def humanize_update(humanized_changes, changes)
        set_changes_for_problem(humanized_changes, changes[:config][0][:problem], changes[:config][1][:problem])
      end

      def set_changes_for_problem(humanized_changes, old_closure_rules, new_closure_rules)
        find_and_set_problem_changes(humanized_changes, old_closure_rules[:closed], new_closure_rules[:closed])
      end

      def find_and_set_problem_changes(humanized_changes, old_rules, new_rules)
        removed_problem_rules = old_rules - new_rules
        new_problem_rules = new_rules - old_rules

        removed_rules = set_removed_rules(removed_problem_rules, new_problem_rules)
        new_rules = set_new_rules(new_problem_rules, removed_problem_rules)
        humanized_changes << I18n.t("audit_log.closure_rules.tickets.description_audit_enhanced.rule_status_changed", rule_name: I18n.t("closure_rules.problem_conditions.to_close"))
        humanized_changes << removed_rules
        humanized_changes << new_rules
        humanized_changes.flatten!
      end

      def set_new_rules(new_rules, old_rules)
        humanized_changes = []
        new_rules.each do |rule|
          case rule
          when 'check_incident_closed_or_resolved'
            if old_rules.include? 'check_incident_closed'
              humanized_changes << I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.incidents.conditions_modified_resolved')
            else
              humanized_changes << I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.incidents.conditions_enabled_resolved')
            end
          when 'check_incident_closed'
            if old_rules.include? 'check_incident_closed_or_resolved'
              humanized_changes << I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.incidents.conditions_modified_to_closed')
            else
              humanized_changes << I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.incidents.conditions_enabled_closed')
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
          when 'check_incident_closed'
            humanized_changes << I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.incidents.conditions_disabled') if new_rules.exclude? 'check_incident_closed_or_resolved'
          when 'check_incident_closed_or_resolved'
            humanized_changes << I18n.t('audit_log.closure_rules.tickets.description_audit_enhanced.incidents.conditions_disabled') if new_rules.exclude? 'check_incident_closed'
          else
            humanized_changes << t('disabled_attribute', attribute_name: I18n.t("closure_rules.#{rule}"))
          end
        end
        humanized_changes
      end

      def object_type(content)
        'closure_rules_problem'
      end

      def object_name(properties)
        I18n.t('audit_log.transformer.object_name.closure_rules_problem')
      end

      private

      def object_linkable?
        false
      end
    end
  end
end
