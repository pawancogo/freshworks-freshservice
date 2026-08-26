module Gamification
	module Scoreboard
		class TicketScore < BaseWorker

			sidekiq_options queue: :gamification

			def perform(args)
				args.symbolize_keys!
				id, account_id = args[:id], Account.current.id
				
				if args[:remove_score]
					remove_score(args, account_id)
				else
					ticket = Helpdesk::Ticket.find_by(id: id, account_id: account_id)
					add_score(ticket, args)
				end
			end

			def add_score(ticket, args)
				SupportScore.add_support_score(ticket, 
							ScoreboardRating.resolution_speed(ticket, args[:resolved_at_time]))
			SupportScore.add_fcr_bonus_score(ticket) if args[:fcr]
			end

			def remove_score(args, account_id)
				SupportScore.where({account_id: account_id, scorable_type: "Helpdesk::Ticket",
									scorable_id: args[:id],
									score_trigger: Gamification::Scoreboard::Constants::TICKET_CLOSURE}).destroy_all
			end

		end
	end
end