class Itil::ProblemArticle < ApplicationRecord

  include Itil::Public::Concerns::AssociationUpdater
  include Itil::SaveModelChanges
  include Va::Observer::ItilObserverUtil
  include Va::Observer::CommonWorkflowUtil
  include ::Itil::Activities

  self.table_name = "itil_problem_articles"

	belongs_to_account
	belongs_to :problem, class_name: "Itil::Problem"
  belongs_to :article, class_name: "Solution::Article" 
 
   scope :article_by_type, lambda {|atype| 
     joins(:article).where(['solution_articles.art_type = ?', atype])
   }

  after_commit :run_observer_events, on: :create
  after_commit :update_problem_payload_to_central
  handle_associations_updated_at parent_entity: :problem,  update_when: true, push_updated_at_to_central: false
  def run_observer_events
    @model_changes.merge!({:problem_article => "Added"})
    filter_observer_events if user_present?
    enqueue_itil_workflow_job
  end

  private

  def generate_activity_hash
    {
      initial: {
        owner: User.current,
        description: 'itil.activities.problem_article.new_article.long',
        short_desc: 'itil.activities.problem_article.new_article.short',
        activity_data: {},
        log_for: problem
      },
      destroyed: {
        owner: User.current,
        description: 'itil.activities.problem_article.deleted.long',
        short_desc: 'itil.activities.problem_article.deleted.short',
        activity_data: {},
        log_for: problem
      }
    }
  end

  def current_operation
    if transaction_include_any_action?([:create])
      'created'
    elsif transaction_include_any_action?([:destroy])
      'deleted'
    else
      'updated'
    end
  end

  def update_problem_payload_to_central
    operation = current_operation
    payload = { solution: { operation => Itil::ProblemConstants::SOLUTION_TOKEN_BY_KEY[article.art_type].to_s }}
    payload.merge!(parent_entity_changes) if parent_entity_changes
    problem.push_association_to_central(payload)
  end
end
