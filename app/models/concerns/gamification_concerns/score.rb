# frozen_string_literal: true
module GamificationConcerns
  module Score
	extend ActiveSupport::Concern
	included do
		after_commit :process_quests_on_create, on: :create, if: :gamification_feature?
		after_commit :process_quests_on_update, on: :update, if: :gamification_feature?
	end
	include Gamification::GamificationUtil

	private
  
		def process_quests_on_create
			model_name = (self.is_a?(Helpdesk::Ticket)) ? "ticket" : self.class.name.downcase
			send("process_#{model_name}_score")
		end

		def process_quests_on_update
			if self.is_a?(Helpdesk::Ticket)
				process_ticket_score_on_update 	
			elsif self.is_a?(SurveyResult)
				process_surveyresult_score
			end
		end

		def process_ticket_score
			return if import_id
			add_support_score unless active?
		end

		def process_surveyresult_score
			if rating_updated?
				SupportScore.add_happy_customer(surveyable) if happy?
	    		SupportScore.add_unhappy_customer(surveyable) if unhappy?
	    	end
		end

		def process_ticket_score_on_update
			if (reopened_now? or (ticket_changes.key?(:deleted) && deleted?))
				SidekiqWorker.enqueue(Gamification::Scoreboard::TicketScore, { id:  id, remove_score: true })
			elsif resolved_now?
				add_support_score
			end
		end

		def add_support_score
			SidekiqWorker.enqueue(Gamification::Scoreboard::TicketScore, { id: id, 
			fcr:  first_call_resolution?,
			resolved_at_time: resolved_at,
			remove_score: false }) unless (resolved_at.nil? or responder.nil?)
    end
  end
end
