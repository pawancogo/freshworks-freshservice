class SupportScore < ApplicationRecord

  self.primary_key = :id
  include Gamification::Scoreboard::Constants
  include Redis::RedisKeys
  include Redis::SortedSetRedis

  #https://github.com/rails/rails/issues/988#issuecomment-31621550
  after_commit :update_agents_score, :update_redis_leaderboard, on: [:create, :destroy]
  belongs_to :user
  has_one :agent, through: :user

  belongs_to :group

  belongs_to_account
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id, inverse_of: :support_scores


  scope :created_at_inside, lambda { |start, stop| 
    where(" support_scores.created_at >= ? and support_scores.created_at <= ?", start, stop) 
  }

  scope :fast, -> { where(score_trigger: FAST_RESOLUTION)} 

  scope :first_call, -> { where(score_trigger: FIRST_CALL_RESOLUTION) }

  scope :happy_customer, -> { where(score_trigger: HAPPY_CUSTOMER ) }

  scope :unhappy_customer, -> { where( score_trigger: UNHAPPY_CUSTOMER ) }

  scope :customer_champion, -> { where( score_trigger: [HAPPY_CUSTOMER, UNHAPPY_CUSTOMER] ) }
  
  scope :by_performance, -> { where("score_trigger != ?", AGENT_LEVEL_UP) }

  scope :group_score, -> { 
    select("support_scores.*, SUM(support_scores.score) as tot_score, MAX(support_scores.created_at) as recent_created_at, `groups`.name as group_name")
    .joins("INNER JOIN `groups` ON `groups`.id = support_scores.group_id and `groups`.account_id = support_scores.account_id")
    .where("group_id is not null and `groups`.id is not null")
    .group("group_id").order(tot_score: :desc, recent_created_at: :asc)
  }

  scope :user_score, lambda { |query|
    select(["support_scores.*, SUM(support_scores.score) as tot_score, MAX(support_scores.created_at) as recent_created_at"])
    .where(query[:conditions]).includes(:user).group(:user_id).order(tot_score: :desc, recent_created_at: :asc)
  }


  class << self
    alias_method :speed, :fast
    alias_method :sharpshooter, :first_call
    alias_method :love, :customer_champion
  end

  # RAILS3 by default has this feature
  #scope :limit, lambda { |num| { :limit => num } } 

  def self.add_happy_customer(scorable)
    add_support_score(scorable, HAPPY_CUSTOMER)
  end

  def self.add_unhappy_customer(scorable)
    add_support_score(scorable, UNHAPPY_CUSTOMER)
  end
  
  def self.add_fcr_bonus_score(scorable)
    if (scorable.resolved_at  && scorable.ticket_states.inbound_count == 1)
      add_support_score(scorable, FIRST_CALL_RESOLUTION)
    end
  end 
  
  def self.add_support_score(scorable, resolution_speed)    
    sb_rating = scorable.workspace.scoreboard_ratings.find_by(resolution_speed: resolution_speed)
    support_score_param = {
      user_id: scorable.responder_id,
      group_id: scorable.group_id,
      score: sb_rating.score,
      score_trigger: sb_rating.resolution_speed,
    }
    support_score_param[:workspace_id] = scorable.workspace_id
    scorable.support_scores.create(support_score_param) if scorable.responder
  end

  def self.add_agent_levelup_score(scorable, score, ws_id)
    levelup_param = {
      user_id: scorable.id,
      score: score,
      score_trigger: AGENT_LEVEL_UP
    }
    levelup_param[:workspace_id] = ws_id if ws_id.present?
    scorable.support_scores.create(levelup_param) if scorable
  end

  # To be deprecated after ember leaderboard goes live [FS-44311]
  def get_leader_ids account, board_category, category, end_of_search_time, result_count
    search_time = end_of_search_time.in_time_zone account.time_zone
    key = send("#{board_category}_leaderboard_key", category, search_time.month)

    response = get_largest_members_of_sorted_set_redis key, result_count

    if response.blank?
      return MemcacheKeys.fetch(key, 3600) { store_leaderboard_in_redis key, account, board_category, category, search_time, result_count }
    else
      return response.first(result_count)
    end
  end

  # To be deprecated after ember leaderboard goes live [FS-44311]
  def agents_scoper account, start_time, end_time
    account.support_scores.by_performance.user_score({ :conditions => ["user_id is not null"] }).created_at_inside(start_time, end_time)
  end

  # To be deprecated after ember leaderboard goes live [FS-44311]
  def groups_scoper account, start_time, end_time
    account.support_scores.by_performance.group_score.created_at_inside(start_time, end_time)
  end

  # To be deprecated after ember leaderboard goes live [FS-44311]
  def group_agents_scoper account, start_time, end_time
    account.support_scores.by_performance.user_score({ :conditions => ["support_scores.group_id = ?", self.group_id] }).created_at_inside(start_time, end_time)
  end

protected
  
  def update_agents_score
    return if (score = self.score) == 0
    score = -1 * score if destroyed?
    user_score_param = { id: user.id, account_id: user.account_id, score: score }
    user_score_param[:workspace_id] = workspace_id
    SidekiqWorker.enqueue(Gamification::Scoreboard::UserScore, user_score_param)
  end

  # To be deprecated after ember leaderboard goes live [FS-44311]
  def update_redis_leaderboard
    return if self.score_trigger == AGENT_LEVEL_UP

    created_time = self.created_at.in_time_zone account.time_zone
    return if created_time.to_i < 3.months.ago(Time.now.in_time_zone(account.time_zone).beginning_of_month).to_i

    category_list = [ :mvp, SCORE_TRIGGER_VS_CATEGORY[self.score_trigger] ].compact
    value = self.destroyed? ? -self.score : self.score

    keys_to_be_updated = {}

    keys_to_be_updated["agents_leaderboard_key"] = { :member => self.user_id, :board => "agents" } if self.user_id
    keys_to_be_updated["groups_leaderboard_key"] = { :member => self.group_id, :board => "groups" } if self.group_id
    keys_to_be_updated["group_agents_leaderboard_key"] = { :member => self.user_id, :board => "group_agents" } if self.user_id && self.group_id

    keys_to_be_updated.each do |key, details|
      category_list.each do |category|
        redis_key = send(key, category, created_time.month)
        if key_exists_sorted_set_redis redis_key
          incr_score_of_sorted_set_redis(redis_key, details[:member], value)
        else
          store_leaderboard_in_redis redis_key, account, details[:board], category, created_time
        end
      end
    end
  end

  # To be deprecated after ember leaderboard goes live [FS-44311]
  def agents_leaderboard_key category, month
    GAMIFICATION_AGENTS_LEADERBOARD % { :account_id => self.account_id, :category => category, :month => month }
  end

  # To be deprecated after ember leaderboard goes live [FS-44311]
  def groups_leaderboard_key category, month
    GAMIFICATION_GROUPS_LEADERBOARD % { :account_id => self.account_id, :category => category, :month => month }
  end

  # To be deprecated after ember leaderboard goes live [FS-44311]
  def group_agents_leaderboard_key category, month
    GAMIFICATION_GROUP_AGENTS_LEADERBOARD % { :account_id => self.account_id, :category => category, :month => month, :group_id => self.group_id }
  end

  # To be deprecated after ember leaderboard goes live [FS-44311]
  def store_leaderboard_in_redis key, account, board_category, category, end_time, result_count = nil
    result = category == :mvp ? send("#{board_category}_scoper", account, end_time.beginning_of_month, end_time).all : send("#{board_category}_scoper", account, end_time.beginning_of_month, end_time).send(category).all

    if result.present?
      attribute = board_category == "groups" ? "group_id" : "user_id"
      leader_list = result.inject([]) {|list, item| list << [item.tot_score, item.send(attribute)] }

      multi_add_in_sorted_set_redis(key, leader_list, 3.months.from_now(end_time).end_of_month.to_i - end_time.to_i)

      return leader_list.first(result_count).collect{ |details| details.reverse } if result_count
    end
  end
end
