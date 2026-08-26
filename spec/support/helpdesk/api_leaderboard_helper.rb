# frozen_string_literal: true
module ApiLeaderboardHelper
  include Gamification::Quests::Constants
  include Gamification::Scoreboard::Constants
  include GroupsTestHelper

  SAMPLE_POINTS = [200, 250, 300, 500]

  def create_agents_and_groups
    @agent_one = add_test_agent(@account)
    @agent_two = add_test_agent(@account)
    @group_one = create_group(@account, {name: 'Group 1 Leaderboard'})
    @group_two = create_group(@account, {name: 'Group 2 Leaderboard'})
  end

  def create_quests
    quest_data = {value: '10', date: '6'}
    @soln_quest = create_quest(@account, quest_data)
    @tkt_quest_one = create_quest(@account, quest_data.merge({type: :ticket}))
    @tkt_quest_two = create_quest(@account, {value: '5', date: '4', type: :ticket})
  end

  def create_support_scores
    create_support_score({ user_id: @agent_one.id, score_trigger: SOLUTION_QUEST, score: 200,
                scorable_id: @soln_quest.id, scorable_type: 'Quest' })
    create_support_score({ user_id: @agent_two.id, group_id: @group_one.id, score_trigger: FIRST_CALL_RESOLUTION, score: 400,
                scorable_id: @tkt_quest_one.id, scorable_type: 'Helpdesk::Ticket' })
    create_support_score({ user_id: @agent.id, group_id: @group_two.id, score_trigger: HAPPY_CUSTOMER, score: 300,
                scorable_id: @tkt_quest_one.id, scorable_type: 'Helpdesk::Ticket' })
    create_support_score({ user_id: @agent_two.id, group_id: @group_two.id, score_trigger: FIRST_CALL_RESOLUTION, score: 200,
                scorable_id: @tkt_quest_one.id, scorable_type: 'Helpdesk::Ticket' })
  end

  def set_start_and_end
    @start_date = Time.zone.now.beginning_of_month
    @end_date = Time.zone.now.end_of_month
  end

  def agents_score(start_date = @start_date, end_date = @end_date)
    @account.reload.support_scores.by_performance.user_score({ conditions: ['user_id is not null'] }).created_at_inside(start_date, end_date)
  end

  def groups_score(start_date = @start_date, end_date = @end_date)
    @account.reload.support_scores.by_performance.group_score.created_at_inside(start_date, end_date)
  end

  def group_agents_score(group, start_date = @start_date, end_date = @end_date)
    @account.reload.support_scores.by_performance.user_score({ conditions: ['support_scores.group_id = ?', group.id] }).created_at_inside(start_date, end_date)
  end

  def create_quest(account, quest_data, filter_data = nil)
    filter_data_hash = filter_data ? filter_data : { and_filters: [], or_filters: [], actual_data: [] }
    quest_span = quest_data[:date] || TIME_TYPE_BY_TOKEN[:any_time]
    badge_id = Gamification::Quests::Badges::BADGES_BY_ID.keys.sample
    description, category = quest_data[:type].eql?(:ticket) ? ["Resolve #{quest_data[:value]} tickets in #{QUEST_TIME_BY_KEY[quest_span.to_i]} with conditions - #{filter_data_hash[:actual_data]} ", GAME_TYPE_KEYS_BY_TOKEN[:ticket]]
    : ["Create #{quest_data[:value]} knowledge base article in a span of #{QUEST_TIME_BY_KEY[quest_span.to_i]} with matching these conditions #{filter_data_hash[:actual_data]} and unlock the badge & bonus points.", GAME_TYPE_KEYS_BY_TOKEN[:solution]]
    quest = FactoryBot.build(:quest, {
            name: Gamification::Quests::Badges::BADGES_BY_ID[badge_id][:name],
            description: description,
            category: category,
            active: true,
            points: SAMPLE_POINTS.sample,
            badge_id: Gamification::Quests::Badges::BADGES_BY_ID[badge_id][:id],
            filter_data: filter_data_hash,
            quest_data: [{
              value: quest_data[:value],
              date: quest_span
            }],
            account_id: account.id
          })
    quest.save
    quest
  end

  def create_support_score(params = {})
    support_score = FactoryBot.build(:support_score, {
                      user_id: params[:user_id],
                      score_trigger: params[:score_trigger],
                      group_id: params[:group_id] || nil,
                      score: params[:score],
                      scorable_id: params[:scorable_id],
                      scorable_type: params[:scorable_type]
                    })
    support_score.save(validate: false)
  end
end
