# frozen_string_literal: true
module GamificationConcerns
  module Quest
	extend ActiveSupport::Concern

	included do
      after_commit :process_quests, on: [:create,:update], if: :gamification_feature?
	end

	include Gamification::GamificationUtil
	SOLUTION_UPDATE_ATTRIBUTES = ["folder_id", "status", "thumbs_up"]
	
	private

	def process_quests
      model_name = self.class.name.demodulize.downcase
      send("process_#{model_name}_quests")
	end

  def process_ticket_quests
    return if import_id && transaction_include_any_action?([:create])
    if responder and resolved_now?
      SidekiqWorker.enqueue(Gamification::Quests::TicketQuests, { id: id })
  	end
    rollback_achieved_quests
  end

  def rollback_achieved_quests
      if responder and reopened_now?
        SidekiqWorker.enqueue(Gamification::Quests::TicketQuests, { id: id, 
        rollback: true,
        resolved_time_was: ticket_states.resolved_time_was })
      end
  end

  def process_article_quests
    changed_article_attributes = previous_changes.keys & SOLUTION_UPDATE_ATTRIBUTES
    if changed_article_attributes.any? and published?
      SidekiqWorker.enqueue(Gamification::Quests::SolutionQuests, { id: id})
    end
  end

  def process_surveyresult_quests
    if rating_updated?
      SidekiqWorker.enqueue(Gamification::Quests::TicketQuests, { id: surveyable_id })
    end
  end
  end
end
