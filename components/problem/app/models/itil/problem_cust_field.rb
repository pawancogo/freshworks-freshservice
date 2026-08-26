class Itil::ProblemCustField < ApplicationRecord

  self.table_name = "itil_problem_cust_fields"
  self.primary_key = :id

  include Itil::Public::Concerns::AssociationUpdater

  belongs_to_account

  belongs_to :problem

  handle_associations_updated_at parent_entity: :problem, update_when: true, push_updated_at_to_central: false

  include Itil::CustomField

  def module_type
    'problem'
  end

  protected

    def scoper(workspace = account)
      @fields ||= workspace.problem_fields_from_cache
    end
end
