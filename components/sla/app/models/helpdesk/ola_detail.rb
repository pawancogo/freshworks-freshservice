# frozen_string_literal: true
class Helpdesk::OlaDetail < Helpdesk::SlaDetail
  include ::InstanceManagementConcerns::SandboxConcern

  belongs_to :ola_policy, class_name: 'Helpdesk::OlaPolicy', foreign_key: 'sla_policy_id', inverse_of: :ola_details
  handle_sandbox_operation parent_module: 'helpdesk/ola_policy', parent_column: :sla_policy_id

  private

  def get_parent_policy
    ola_policy
  end
end
