module Gamification
	module Quests
		class TicketQuests < BaseWorker

			sidekiq_options queue: :gamification

			def perform(args)
				args.symbolize_keys!
				ticket = Helpdesk::Ticket.find_by(id: args[:id])
				return if ticket.deleted or ticket.spam
				args.key?(:rollback) ? rollback_ticket_quests(ticket, args[:resolved_time_was]) : evaluate_ticket_quests(ticket)
			end

			def evaluate_ticket_quests(ticket)
				return unless ticket.responder

				ticket.workspace.quests.ticket_quests.available(ticket.responder).each do |quest|
					is_a_match = quest.matches(ticket)
				
					if is_a_match and evaluate_query(quest,ticket)
						quest.award!(ticket.responder)
					end
				end
			end

			def evaluate_query(quest, ticket, end_time=Time.zone.now)
				conditions = quest.filter_query
				f_criteria = quest.time_condition(end_time)
				conditions[0] = conditions.empty? ? f_criteria : (conditions[0] + ' and ' + f_criteria)
				joins = ''
				joins << %(inner join helpdesk_schema_less_tickets on helpdesk_tickets.id = helpdesk_schema_less_tickets.ticket_id and helpdesk_tickets.account_id = helpdesk_schema_less_tickets.account_id ) unless conditions[0].index('helpdesk_schema_less_tickets').nil?
				joins << %(inner join helpdesk_ticket_states on helpdesk_tickets.id = helpdesk_ticket_states.ticket_id and helpdesk_tickets.account_id = helpdesk_ticket_states.account_id ) unless conditions[0].index('helpdesk_ticket_states').nil?
				joins << %(inner join flexifields on helpdesk_tickets.id = flexifields.flexifield_set_id  and helpdesk_tickets.account_id = flexifields.account_id ) unless conditions[0].index('flexifields').nil?
				joins << %(left join helpdesk_ticket_ms_values on helpdesk_tickets.id = helpdesk_ticket_ms_values.ticket_id  and helpdesk_tickets.account_id = helpdesk_ticket_ms_values.account_id ) unless conditions[0].index('helpdesk_ticket_ms_values').nil?
				joins << %(left join helpdesk_ticket_additional_data on helpdesk_tickets.id = helpdesk_ticket_additional_data.ticket_id and helpdesk_tickets.account_id = helpdesk_ticket_additional_data.account_id ) unless conditions[0].index('helpdesk_ticket_additional_data').nil?
				resolv_tkts_in_time = Sharding.run_on_replica do
					quest_scoper(ticket.account, ticket.responder).joins(joins).where(conditions).count('helpdesk_tickets.id') 
				end

				quest_achieved = resolv_tkts_in_time >= quest.quest_data[0][:value].to_i
			end

			def quest_scoper(account, user)
				account.tickets.visible.assigned_to(user).resolved_and_closed_tickets
			end

			def rollback_ticket_quests(ticket, old_resolv_time)
				return unless ticket.responder
				
				ticket.responder.quests.ticket_quests.each do |quest|
				badge_awarded_time = ticket.responder.badge_awarded_at(quest)

				if !old_resolv_time.blank?
					old_resolv_time = Time.zone.parse(old_resolv_time.to_s)
					unless quest.any_time_span?
						resolved_in_quest_span = old_resolv_time.between?(
							quest.start_time(badge_awarded_time), badge_awarded_time)
					else
						resolved_in_quest_span = old_resolv_time <= badge_awarded_time
					end
				else
					resolved_in_quest_span = true
				end

				if resolved_in_quest_span
					if (evaluate_query(quest,ticket,badge_awarded_time) || evaluate_query(quest,ticket))
						ach_quest = ticket.responder.achieved_quest(quest)
						ach_quest.updated_at = Time.zone.now
						ach_quest.save
					else # Rollback points and badge
						quest.revoke!(ticket.responder)
					end
				end
			end
			end

		end
	end
end