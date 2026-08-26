# frozen_string_literal: true
module Gamification
  module Quests
    module Badges
      
      BADGES = [
        { :name => "support_hero", :classname => "badges-a-call", :id => 1 },
        { :name => "explorer", :classname => "badges-a-elephant", :id => 2 },
        { :name => "Zeus", :classname => "badges-fcr", :id => 4 },
        { :name => "heart", :classname => "badges-love", :id => 6 },
        { :name => "local", :classname => "badges-a-priority", :id => 7 },
        { :name => "the_fixer", :classname => "badges-settings", :id => 8 },
        { :name => "bulls_eye", :classname => "badges-shooter", :id => 9 },
        { :name => "smile_collector", :classname => "badges-a-smiley", :id => 10 },
        { :name => "timekeeper", :classname => "badges-time", :id => 11 },
        { :name => "champion", :classname => "badges-trophy", :id => 12 },
        { :name => "guest_of_honor", :classname => "badges-winner", :id => 14 },
        { :name => "banker", :classname => "badges-a-money", :id => 15 },
        { :name => "perfectionist", :classname => "badges-a-glasses", :id => 16 },
        { :name => "bibliophile", :classname => "badges-a-closed-book", :id => 17 },
        { :name => "druid", :classname => "badges-a-experiment", :id => 18 },
        { :name => "statistician", :classname => "badges-a-chart", :id => 19 },
        { :name => "sweet_tooth", :classname => "badges-a-cake", :id => 20 },
        { :name => "rocket_scientist", :classname => "badges-a-rocket", :id => 22 },
        { :name => "anchor", :classname => "badges-a-sailor", :id => 23 },
        { :name => "ace", :classname => "badges-a-spade", :id => 24 },
        { :name => "speed_eater", :classname => "badges-gamer", :id => 25 },
        { :name => "night_owl", :classname => "badges-a-late-worker", :id => 26 },
        { :name => "gentleman", :classname => "badges-the-professional", :id => 27 },
        { :name => "traveller", :classname => "badges-a-traveller", :id => 28 },
        { :name => "writer", :classname => "badges-writer", :id => 29 },
        { :name => "performer", :classname => "badges-a-performer", :id => 30 },
        { :name => "best_seller", :classname => "badges-open-book", :id => 31 },
        { :name => "bomber_man", :classname => "badges-a-radiation", :id => 33 },
        { :name => "striker", :classname => "badges-a-player", :id => 34 },
        { :name => "conversationalist", :classname => "badges-a-messenger", :id => 35 },
        { :name => "the_diamond", :classname => "badges-a-diamond", :id => 36 },
        { :name => "super_writer", :classname => "badges-scribe", :id => 37 },
        { :name => "lucky_clover", :classname => "badges-a-clover", :id => 38 },
        { :name => "gameboy", :classname => "badges-joystick", :id => 39 },
        { :name => "beacon", :classname => "badges-a-lamp", :id => 40 },
        { :name => "flag_bearer", :classname => "badges-a-flag", :id => 41 },
        { :name => "cafeholic", :classname => "badges-a-coffee", :id => 42 },
        { :name => "bureaucrat", :classname => "badges-a-business-man", :id => 43 },
        { :name => "artist", :classname => "badges-a-artist", :id => 44 },
        { :name => "minute_man", :classname => "badges-a-calendar", :id => 45 }
      ]

      BADGES_BY_ID = Hash[BADGES.map { |badge| [badge[:id], badge] }]
      BADGES_BY_CLASS = Hash[BADGES.map { |badge| [badge[:classname], badge] }]
      BADGES_ID_AND_NAME_BY_ID = Hash[BADGES.map { |badge| [badge[:id], badge.slice(:id, :name)] }]
    end
  end
end
