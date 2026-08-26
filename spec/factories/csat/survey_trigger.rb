# frozen_string_literal: true

FactoryBot.define do
  factory :csat_survey_trigger, class: Csat::SurveyTrigger do
    name { |params| params[:name] || Faker::Lorem.word + Faker::Number.number(digits: 5).to_s }
    description { |params| params[:description] || Faker::Lorem.sentence }
    trigger_type { |params| params[:trigger_type] || Csat::SurveyTrigger.trigger_types['transactional'] }
    survey_id { |params| params[:survey_id] || Faker::Lorem.word }
    module_id { |params| params[:module_id] || Csat::Constants::MODULE_TYPES.values.first }
    channels { |params| params[:channels] || [{ 'id' => Faker::Lorem.word, 'type' => Csat::Constants::ALLOWED_CHANNEL_TYPES.sample } ] }
    survey_info { |params| params[:survey_info] || { 'name' => Faker::Lorem.word, 'state' => 'ACTIVE' } }
    event { |params| params[:event] || { 'name' => Faker::Lorem.word, 'from' => Time.zone.now, 'to' => Time.zone.now + 1.hour } }
    audience { |params| params[:audience] || %w[requester requested_for].sample(2) }
    config do |params|
      params[:config] || {
        'condition_data' => {
          'all' => [
            { 'name' => 'responder_id', 'operator' => 'is', 'value' => Faker::Number.number(digits: 10) },
            { 'name' => 'subject', 'operator' => 'contains', 'value' => Faker::Lorem.word },
            { 'name' => 'group_id', 'operator' => 'is', 'value' => Faker::Number.number(digits: 10) }
          ]
        },
        'regulate' => {
          'count' => Faker::Number.between(from: 1, to: Csat::Constants::MAX_REGULATION_COUNT),
          'expiry' => Faker::Number.between(from: 1, to: Csat::Constants::REGULATION_EXPIRY_LIMIT)
        },
        'survey_link_expiry_in_days' => Faker::Number.between(from: 1, to: 30),
        'reminder_days' => [1, 10]
      }
    end
    workspace_id { |params| params[:workspace_id] || Workspace.primary_workspace_display_id }
    account_id { |params| params[:account_id] || Account.current.id }
    created_by { |params| params[:created_by] || User.first&.id }
    updated_by { |params| params[:updated_by] || User.first&.id }
    created_at { |params| params[:created_at] || Time.zone.now }
    updated_at { |params| params[:updated_at] || Time.zone.now }

    factory :csat_scheduled_trigger do
      trigger_type { |params| params[:trigger_type] || Csat::SurveyTrigger.trigger_types['scheduled'] }

      after(:build) do |trigger, evaluator|
        trigger.config['schedule'] = evaluator.config.try(:[], 'schedule') || {
          'start_date' => evaluator.config.try(:[], 'start_date') || Time.zone.now.strftime('%Y-%m-%dT%H:%M:%S.%LZ'),
          'frequency' => evaluator.config.try(:[], 'frequency') || 'weeks',
          'interval' => evaluator.config.try(:[], 'interval') || Faker::Number.between(from: 1, to: 12),
          'ends_after' => evaluator.config.try(:[], 'ends_after') || Faker::Number.between(from: 1, to: 10),
          'end_date' => evaluator.config.try(:[], 'end_date') || (Time.zone.now + 1.month).strftime('%Y-%m-%dT%H:%M:%S.%LZ'),
          'schedule_time' => evaluator.config.try(:[], 'schedule_time') || "#{Faker::Number.between(from: 0, to: 23)}:#{Faker::Number.between(from: 0, to: 59)}",
          'day_list' => evaluator.config.try(:[], 'day_list') || %w[Monday Tuesday Wednesday Thursday Friday].sample(2),
          'month_occurrence' => evaluator.config.try(:[], 'month_occurrence') || Faker::Number.between(from: 1, to: 31),
          'week_occurrence' => evaluator.config.try(:[], 'week_occurrence') || Faker::Number.between(from: 1, to: 4)
        }
      end
    end
  end
end
