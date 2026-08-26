# frozen_string_literal: true

module MajorIncident
  module PostIncidentReport
    module Template
      class FixtureService < MajorIncidentFixtureService
        def call
          seed_pir_template
        end

        private

        def seed_pir_template
          if Current.workspace_creation_seeding.present?
            create_template(Workspace.current)
          else
            it_like_workspaces.each do |workspace|
              workspace.make_current
              create_template(workspace)
            end
          end
        end

        def it_like_workspaces
          Account.current.workspaces
                 .where.not(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
                 .select do |workspace|
            workspace.it_like_template?
          end
        end

        def create_template(workspace)
          Helpdesk::PostIncidentReportTemplate.create(
            name: Ticket::PostIncidentReport::Constants::DEFAULT_TEMPLATE_NAME,
            template_data: Ticket::PostIncidentReport::Constants.default_template,
            primary: 1,
            state: 1,
            is_related_incident_enabled: 1,
            created_by: account_manager_or_admin,
            workspace_id: workspace.display_id
          )
        end

        def account_manager_or_admin
          Account.current.account_managers&.first&.id || Account.current.admin_task_agents&.first&.id
        end
      end
    end
  end
end
