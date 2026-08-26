module Gamification
	module Quests
		class SolutionQuests < BaseWorker

			sidekiq_options queue: :gamification

			def perform(args)
				args.symbolize_keys!
				article = Solution::Article.find_by(id: args[:id])
				evaluate_solution_quests(article) unless article.blank?
			end

			def evaluate_solution_quests(article)
				return unless article.published?
				article.workspace.quests.solution_quests.available(article.user).each do |quest|
					is_a_match = quest.matches(article)
					if is_a_match and evaluate_query(quest,article)
						quest.award!(article.user)
					end
				end
			end

			def evaluate_query(quest, article, end_time=Time.zone.now)
				conditions = quest.filter_query
				f_criteria = quest.time_condition(end_time)
				conditions[0] = conditions.empty? ? f_criteria : (conditions[0] + ' and ' + f_criteria)

				created_solns_in_time = quest_scoper(article.workspace, article.user).where(conditions).count('solution_articles.id')
				quest_achieved = created_solns_in_time >= quest.quest_data[0][:value].to_i
			end

			def quest_scoper(workspace, user)
				workspace.solution_articles.visible.by_user(user)
			end

		end
	end
end
