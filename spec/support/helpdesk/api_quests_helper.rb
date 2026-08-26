# frozen_string_literal: true
module ApiQuestsHelper
  def achieved_quest
    @agent.achieved_quests.pluck(:quest_id)
  end

  def all_quests
    @all_quests ||= @account.quests.all_quests
  end

  def unachieved_quest
    @unachieved_quest ||= @account.quests.unachieved
  end

  def build_user_achieved_quest
    return if achieved_quest.include?(all_quests&.first.id)
    @achieved_user_quest = FactoryBot.build(:achieved_quest, user_id: @agent.id, account_id: @account.id, quest_id: all_quests&.first.id)
    @achieved_user_quest.save
  end

  def build_quest
    @new_quest = FactoryBot.build(:quest, account_id: @account.id, name: 'Quicker man!', category:  Gamification::Quests::Constants::GAME_TYPE_KEYS_BY_TOKEN[:ticket],
                      quest_data: [{ value: '3', date: '2' }],
                      badge_id: '44', points: '70',
                      filter_data: '',
                      description: 'Resolve 3 tickets in a span of 1 day and matching these conditions.On successful completion of the quest you can unlock Minute-man badge and 70 bonus points.')
    @new_quest.save
  end
end
