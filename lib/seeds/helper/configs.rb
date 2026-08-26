# frozen_string_literal: true
module Seeds
  module Helper
    module Configs
      def template_type
        Current.workspace_creation_seeding[:template_type]
      end

      ## Saving Closure Rules
      def status_based_config
        base_config = %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved]
        {closed: base_config, resolved: base_config}
      end

      def seed_hr_workspace_data_configs
        ticket_closure_rules_config = {ticket: {
          case: status_based_config,
          alert: status_based_config
        },
           workspace: current_workspace
        }

        Config.ws_closure_rules_ticket = ticket_closure_rules_config.deep_dup
        seed_problem_rules
      end

      def seed_it_workspace_data_configs
        ticket_closure_rules_config = {ticket: {
          incident: status_based_config,
          service_request: status_based_config,
          alert: status_based_config
        }.tap { |ticket_hash| ticket_hash[:major_incident] = ::Admin::ClosureRulesHelper.mi_closure_rule_config if current_account.features_included?(:major_incident) },
                                       workspace: current_workspace
        }

        Config.ws_closure_rules_ticket = ticket_closure_rules_config.deep_dup
        seed_problem_rules
      end

      def seed_facilities_workspace_data_configs
        seed_hr_workspace_data_configs
      end

      def seed_legal_workspace_data_configs
        ticket_closure_rules_config = {
          ticket: {
            request: status_based_config,
            alert: status_based_config
          },
          workspace: current_workspace
        }

        Config.ws_closure_rules_ticket = ticket_closure_rules_config.deep_dup
        seed_problem_rules
      end

      def seed_finance_workspace_data_configs
        seed_legal_workspace_data_configs
      end

      def seed_all_purpose_workspace_data_configs
        seed_legal_workspace_data_configs
      end

      def seed_blank_template_workspace_data_configs
        seed_legal_workspace_data_configs
      end

      def seed_problem_rules
        problem_rules_base_config = %w[check_incident_closed check_problem_incompleted_tasks check_analysis_completed check_workaround_or_solution_added]
        problem_closure_rules_config = {
          problem: {
            closed: problem_rules_base_config
          },
          workspace: current_workspace
        }

        Config.ws_closure_rules_problem = problem_closure_rules_config.deep_dup
      end

      def seed_skillset_config
        return unless current_account.freddy_skillsets_feature_enabled?

        ::Config.ws_skillset = { workspace: current_workspace }.merge!(::SkillCore::Skillsets::Constants::WS_SKILLSET_CONFIG)
      end
    end
  end
end
