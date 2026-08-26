module Gamification
  module Quests
    module Constants
      include Gamification::Scoreboard::Constants

      GAME_TYPES = [
        [ :ticket,   "quests.ticket_quest",        TICKET_QUEST,    1 ],
        [ :solution, "quests.solution_quest",     SOLUTION_QUEST,  2 ]
      ]

      GAME_TYPE_OPTIONS = GAME_TYPES.map { |i| [i[1], i[3]] }
      GAME_TYPE_KEYS_BY_TOKEN = Hash[GAME_TYPES.map { |i| [i[0], i[3]] }]
      GAME_TYPE_TOKENS_BY_KEY = Hash[GAME_TYPES.map { |i| [i[3], i[0]] }]
      GAME_TYPE_NAME_BY_KEY = Hash[GAME_TYPES.map { |i| [i[3], i[1]] }]
      QUEST_SCORE_TRIGGERS_BY_ID = Hash[GAME_TYPES.map { |i| [i[3], i[2]] }]

      
      QUEST_TIME = [
          [ :any_time,     "any_time",  "",       1 ],
          [ :one_day,      "1_day",     1.day,    2 ],
          [ :two_days,     "2_days",    2.days,   3 ],
          [ :one_week,     "1_week",    1.week,   4 ],
          [ :two_weeks,    "2_weeks",   2.weeks,  5 ],
          [ :one_month,    "1_month",   1.month,  6 ],
          [ :one_year,     "1_year",    1.year,   7 ]
      ]
      
      QUEST_TIME_BY_KEY = Hash[QUEST_TIME.map { |i| [i[3], i[1]] }] 
      QUEST_TIME_SPAN_BY_KEY = Hash[QUEST_TIME.map { |i| [i[3], i[2]] }] 
      TIME_TYPE_BY_TOKEN = Hash[QUEST_TIME.map { |i| [i[0], i[3]] }] 

      QUEST_BASE_CRITERIA = {
        :ticket   =>  { :disp_name => "Resolve ##questvalue## tickets in a span of ##questtime## matching below conditions ", 
                        :input => ["questvalue","questtime"], :questtime => QUEST_TIME_BY_KEY.sort },
        :solution =>  { :disp_name => "Create ##questvalue## knowledge base article in a span of ##questtime## matching below conditions ", 
                        :input => ["questvalue","questtime"], :questtime => QUEST_TIME_BY_KEY.sort }
      }

      QUEST_TIME_COLUMNS = {
        :ticket => 'helpdesk_ticket_states.resolved_at',
        :solution => 'solution_articles.created_at',
      }

    end
  end
end
