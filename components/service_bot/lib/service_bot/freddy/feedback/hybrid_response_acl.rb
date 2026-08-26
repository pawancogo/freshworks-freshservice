# frozen_string_literal: true
class ServiceBot::Freddy::Feedback::HybridResponseAcl
  include ServiceBot::Freddy::Feedback::Acl
  SUGGESTION_COUNT = 3

  def initialize(params:, results_post_acl:)
    @params = params
    @results_post_acl = results_post_acl
    @trace_id = params[:message_id]
    @conversation_id = params[:conversation_id]
  end

  def call
    return unless results_affected_by_acl?
    send_advise_feedback_to_freddy(:hybrid, @results_post_acl)
  end

  private

  def hybrid_results_size
    @results_post_acl[:solution_articles].size + @results_post_acl[:service_items].size
  end

  def item_count_freddy
    @params[:responses].first.dig(:intent_meta, :hybrid).size
  end

  # item_count_freddy - total items count suggested by freddy
  # results_size - count of final result of items after applying user access control filters
  # suggestion_count - max limit of items needs to show the user
  # it will return true if final result affected by access controlled filters applied by freshservice
  def results_affected_by_acl?
    hybrid_results_size < item_count_freddy && hybrid_results_size < SUGGESTION_COUNT
  end
end
