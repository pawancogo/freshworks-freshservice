# frozen_string_literal: true
class Cmdb::AssetActivities
  ASSET_ACTIVITIES_SIZE_PER_PAGE = 20
  EMPTY_ACTIVITY_RESPONSE_API_LIMIT = 25

  attr_accessor :filter, :actor_array, :from_time, :operator, :to_time, :sources, :cond, :filtered_activity

  def initialize(config_item, args)
    @config_item = config_item
    @args = args.slice(:start_token, :page)
    @actor_array = []
    parse_filter(args) if args.key?('filter')
    @asset_activities = []
  end

  def load_activities
    empty_activity_response_api_count = 0
    start_token = args[:start_token]
    loop do
      parsed_activities = transformed_activities_from_service(start_token)
      if parsed_activities.nil? # in case consumer returned nil due to exception
        @asset_activities = nil
        break
      elsif empty_activities_with_start_token?(parsed_activities)
        start_token = parsed_activities[0][:start_token]
        empty_activity_response_api_count += 1
      else
        @asset_activities.concat(parsed_activities)
        empty_activity_response_api_count = 0
        start_token = parsed_activities.last&.[](:start_token)
      end
      break if empty_activity_response_api_count == EMPTY_ACTIVITY_RESPONSE_API_LIMIT || asset_activities.length >= ASSET_ACTIVITIES_SIZE_PER_PAGE || start_token.blank?
    end
    asset_activities
  end

  def parse_filter(args)
    @filtered_activity = Account.current.asset_activity_filter?
    JSON.parse(args['filter']).each do |filter|
      case (filter['condition'].to_sym)
        when :date_range
          @from_time, @to_time = parse_date_filter(filter)
        when :event_actors
          @operator = filter['operator']
          @actor_array = parse_actor_filter(filter)
        when :discovery_sources
          @operator = filter['operator']
          parse_discovery_sources(filter['value'])
      end
    end
    @cond = 'not actor' if operator == 'exclude'
  end

  def parse_date_filter(filter)
    case (filter['value'].to_sym)
      when :any_time
        from_time = (config_item.created_at.to_f * 1000).to_i
      when :today
        from_time = Time.zone.now.beginning_of_day.utc.to_i * 1000
      when :yesterday
        from_time = Time.zone.now.yesterday.beginning_of_day.utc.to_i * 1000
        to_time = Time.zone.now.beginning_of_day.utc.to_i * 1000
      when :week
        from_time = Time.zone.now.beginning_of_week.utc.to_i * 1000
      when :month
        from_time = Time.zone.now.beginning_of_month.utc.to_i * 1000
      when :two_months
        from_time = Time.zone.now.beginning_of_day.ago(2.months).utc.to_i * 1000
      when :six_months
        from_time = Time.zone.now.beginning_of_day.ago(6.months).utc.to_i * 1000
    else
        from_time, to_time = parse_date_range(filter)
    end
    [from_time, to_time]
  end

  def parse_date_range(filter)
    time = filter['value'].to_s.split(' - ')
    from_time = Time.parse(time.first).to_i * 1000
    to_time = Time.parse(time.last).to_i * 1000
    [from_time, to_time]
  end

  def parse_actor_filter(filter)
    filter['value'].each do |actor|
      actor_array.push(actor['id'])
      actor_array.push('Asset workflow') if actor['value'] == 'System'
    end
    actor_array
  end

  def parse_discovery_sources(filter)
    filter.each do |actor|
      actor_array.push(Cmdb::CmdbHelper::DISCOVERY_AUTHORS_LABEL[actor['id']])
    end
  end

  private

  attr_reader :config_item, :args, :asset_activities

  def empty_activities_with_start_token?(parsed_activities)
    parsed_activities[0] && parsed_activities[0].except(:before_time, :start_token).empty?
  end

  def transformed_activities_from_service(start_token)
    FreshpipeServices::BaseService.new().from_consumer(:activity_serv, :asset, {
      object_type: :asset,
      object_id: config_item.display_id,
      account_id: Account.current.id,
      since:  from_time || (config_item.created_at.to_f * 1000).to_i,
      before: to_time || (Time.now.utc.to_f * 1000).to_i,
      start_token: start_token,
      actor: actor_array,
      cond: cond,
      filtered_activity: filtered_activity
    })
  end
end
