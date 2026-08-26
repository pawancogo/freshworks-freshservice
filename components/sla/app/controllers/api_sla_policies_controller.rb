# frozen_string_literal: true
class ApiSlaPoliciesController < Sla::ApplicationController
  def index
    super
    render_sla_policy_json(@items, :sla_index_view)
  end

  def validate_filter_params(additional_fields = [])
    additional_fields = [:workspace_id]
    super(additional_fields)
  end

  private

    def render_sla_policy_json(item, view, status = 200)
      render_view(SlaPolicyBlueprint, item, status, { view: view, root: :sla_policies })
    end

    def scoper
      Workspace.current.sla_policies.ticket.all_policies.includes(:sla_details)
    end

    def admin_module
      true
    end
end
