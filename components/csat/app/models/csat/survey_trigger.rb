# frozen_string_literal: true

module Csat
  class SurveyTrigger < ApplicationRecord
    include SanitizeSerializeValues
    include SurveyTriggerConditionCentralMethods
    include Itil::WorkflowEventCentralMethods
    include ::UtilityConcerns::CentralService
    include SurveyTriggerCentralMethods
    include ::InstanceManagementConcerns::ApiNameGenerator
    include ChannelServiceHelper
    include SurveyTriggerConditionHelper
    include ::InstanceManagement::ConfigurationConcern
    include ::LookupFields::ValueResolver

    self.table_name = 'survey_triggers'
    self.primary_key = :id

    ANY_EMAIL_RESPONSE = 1
    SPECIFIC_EMAIL_RESPONSE = 2
    PLACE_HOLDER = 3
    attr_accessor :frontend_positions, :migrated_trigger

    handle_record_not_unique(index: 'index_survey_triggers_on_account_id_and_name', message: { name: :taken })

    belongs_to_account
    belongs_to :workspace, primary_key: :display_id, inverse_of: :survey_triggers
    belongs_to :user, foreign_key: :created_by
    belongs_to :updated_by_user, class_name: 'User', foreign_key: :updated_by

    serialize :config, JSON
    serialize :event, JSON

    # enums
    enum trigger_type: { transactional: 1, scheduled: 2 }

    # validations
    validates :name, :trigger_type, :survey_id, :module_id, :survey_info, :event, :audience, presence: true
    validates :name, length: { maximum: ApiConstants::MAX_LENGTH_STRING }
    validates :description, length: { maximum: Constants::MAX_DESC_LENGTH }
    validate :trigger_name_unique?, on: [:create, :update]

    # Sanitizations
    xss_sanitize only: [:name, :description]

    before_create :init_active, :set_position
    before_save :sanitize_hash_data
    before_update :update_position
    central_publishable central_target: :survey_trigger, blueprint: SurveyTriggerBlueprint

    # channel callbacks
    after_commit :execute_channel_operations, on: [:create, :update, :destroy]
    scope :active, -> { where(active: true) }
    scope :inactive, -> { where(active: false) }

    populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

    scope :active_triggers_with_active_surveys, -> {
      where("active = true AND JSON_UNQUOTE(JSON_EXTRACT(survey_info, '$.state')) = ?", Constants::STATUS_ACTIVE_SURVEYS)
    }

    def channels=(channels_array)
      # Logic to create default email embed collector for trigger, to support placeholders in email notifications
      if transactional?
        handle_transactional_email_embed(channels_array)
      elsif trigger_type_changed? && scheduled?
        handle_scheduled_email_embed(channels_array)
      end
      # end
      @deleted_channels = channels_array.select { |channel| channel[:deleted] == true }
      super(channels_array.reject { |channel| channel[:deleted] == true })
    end

    def survey_hash
      survey_info.tap do |info|
        info['id'] = survey_id
      end
    end

    CONFIG_KEYS = %w[condition_data regulate survey_link_expiry_in_days reminder_days schedule].freeze

    CONFIG_KEYS.each do |key|
      define_method(key) do
        config&.dig(key)
      end
    end

    # Override condition_data to provide dynamic lookup field resolution
    def resolved_condition_data
      return condition_data if condition_data.blank?

      resolve_conditions_in_groups(condition_data.deep_dup)
    end

    def portal_collector
      find_channel_by_type(Constants::PORTAL_CHANNEL, channels)
    end

    def email_embed_collector
      find_channel_by_type(Constants::EMAIL_EMBED_CHANNEL, channels)
    end

    def self.match_survey(str)
      %r{^(https?://)?.*/survey/fill_survey.*$}.match(str)
    end

    def self.remove_csat_survey_block(content)
      html_content = Nokogiri::HTML(content)
      html_content.css(Constants::FRESHDESK_QUOTE_CSAT_SURVEY).each { |div| div.children.remove }
      html_content.at('body').inner_html
    end

    def self.get_survey_embed_content(content, survey_email_embed_code)
      default_content = "__CSAT_SURVEY__#{SecureRandom.uuid}__#{Time.now.to_i}"
      html_content = Nokogiri::HTML(content)
      html_content.css(Constants::FRESHDESK_CSAT_SURVEY).each { |div| div.inner_html = default_content }
      # Nokogiri alters content provided by platform
      # so used gsub approach to replace the embed content
      html_content.at('body').inner_html.gsub(default_content, survey_email_embed_code.to_s)
    end

    def configuration_label
      name
    end

    def config_module_type
      :SurveyTriggerConfiguration
    end

    def trigger_channel_params
      channel_hash = {
        'is_transactional' => transactional?,
        'schedule_info' => build_schedule_info
      }
      channel_hash['audience'] = { 'audience_type' => 'SEGMENT', 'audience_id' => id } if scheduled?
      channel_hash
    end

    private

    def push_to_central_v2?
      return false if migrated_trigger
      true
    end

    def find_channel_by_type(type, channel_list)
      channel_list&.detect { |channel| channel['type'] == type }
    end

    def find_placeholder_channel(channel_list)
      channel_list&.detect { |channel| channel['type'].eql?(Constants::EMAIL_EMBED_CHANNEL) && channel['hidden'].eql?(true) }
    end

    # placeholder email embed methods start
    def handle_transactional_email_embed(channels_array)
      email_embed = find_channel_by_type(Constants::EMAIL_EMBED_CHANNEL, channels_array)
      placeholder_email_embed = find_placeholder_channel(channels)
      # survey change, delete and create email embed collector
      if changes.key?(:survey_id) && placeholder_email_embed
        SidekiqWorker.enqueue(ChannelWorker, action: :delete, params: { survey_id: changes[:survey_id].first, current_user_id: User.current.id, workspace_id: workspace_id, channels: [{ 'id' => placeholder_email_embed['id'] }] })
        placeholder_email_embed = nil
      end
      if email_embed.blank?
        placeholder_email_embed.blank? ? channels_array.push({ 'type' => Constants::EMAIL_EMBED_CHANNEL, 'hidden' => true }) : channels_array.push(placeholder_email_embed)
      else
        if placeholder_email_embed
          placeholder_email_embed[:deleted] = true
          channels_array.push(placeholder_email_embed)
        end
        channels_array.push({ 'type' => Constants::EMAIL_EMBED_CHANNEL, 'hidden' => true }) if email_embed[:deleted].eql?(true)
      end
    end

    def handle_scheduled_email_embed(channels_array)
      email_embed = channels&.detect { |channel| channel['hidden'].eql?(true) }
      return if email_embed.blank?
      email_embed[:deleted] = true
      channels_array.push(email_embed)
    end
    # end

    def init_active
      self.active = active_changed? ? active : channels.any? { |ch| !ch['hidden'] }
    end

    def set_position
      return if position_changed?
      self.position = scheduled? ? nil : max_position + 1
    end

    def update_position
      return set_position if trigger_type_changed? && active?
      return unless active_changed?
      return set_position if active?
      self.position = nil
    end

    def max_position
      workspace.survey_triggers.active.maximum(:position).to_i
    end

    def execute_channel_operations
      delete_channels if delete_channels_required?
      update_channels if update_channels_required?
    end

    def delete_channels
      SidekiqWorker.enqueue(ChannelWorker, action: :delete, params: { current_user_id: User.current&.id, workspace_id: workspace_id, account_id: account_id, survey_id: survey_id, channels: (current_action == :destroy) ? channels : @deleted_channels })
    end

    def update_channels
      SidekiqWorker.enqueue(ChannelWorker, action: update_channels_action, params: { current_user_id: User.current&.id, survey_trigger_id: id, workspace_id: workspace_id, account_id: account_id, survey_id: survey_id, channels: channels, channel_params: channel_params })
    end

    # Channel Update should contain all channel properties since it is a PUT call.
    def channel_params
      email_config = workspace.primary_email_config || account.primary_email_config
      trigger_channel_params.tap { |hash| hash['email_channel_info'] = get_email_channel_config_info(email_config) }
    end

    def set_updated_user
      self.updated_by = User.current.try(:id) || account.system_user_from_cache.id
    end

    def build_schedule_info
      schedule_info = build_base_schedule_info
      return schedule_info if transactional?
      schedule_info['start_date'] = format_date(Time.zone.parse(schedule['start_date']))
      add_next_survey_info(schedule_info)
      add_schedule_time_and_cutoff(schedule_info)
      schedule_info
    end

    def build_base_schedule_info
      {
        'is_recurring' => scheduled?,
        'start_date' => format_date(created_at),
        'survey_link_expiry_in_days' => survey_link_expiry_in_days,
        'remind_in' => reminder_days
      }
    end

    def add_next_survey_info(base_schedule_info)
      if schedule['frequency'].eql?('days')
        base_schedule_info.merge!(
          'next_survey_when_responded' => schedule['interval'],
          'next_survey_when_not_responded' => schedule['interval']
        )
      else
        next_survey_info = build_next_survey_info
        base_schedule_info.merge!(
          'next_survey_info_when_responded' => next_survey_info,
          'next_survey_info_when_not_responded' => next_survey_info
        )
      end
    end

    def build_next_survey_info
      {
        'limit' => schedule['interval'],
        'time_unit' => schedule['frequency'].upcase,
        'calendar' => build_calendar_info
      }
    end

    def collect_model_changes
      params = super
      process_config_changes(params, CONFIG_KEYS) if params[:config].present?
      process_event_changes(params[:event]) if params[:event].present?
      process_channel_changes(params[:channels]) if params[:channels].present?
      process_audience_changes(params[:audience]) if params[:audience].present?
      @central_changes[:position] = frontend_positions if @central_changes.key?(:position) && frontend_positions.present?
      @central_changes.delete(:config)
    end

    def add_schedule_time_and_cutoff(base_schedule_info)
      add_preferred_time(base_schedule_info) if config['schedule']['schedule_time'].present?
      add_survey_cutoff(base_schedule_info) if schedule['ends_after'].present?
      add_end_date(base_schedule_info) if schedule['end_date'].present?
    end

    def add_preferred_time(base_schedule_info)
      base_schedule_info['preferred_time'] = extract_time_from_schedule
    end

    # Example: "2025-08-26T21:17:34+05:30" -> "Chennai"
    def self.get_timezone_from_datetime(datetime_string)
      begin
        datetime = DateTime.parse(datetime_string)
        offset_seconds = datetime.utc_offset

        ActiveSupport::TimeZone.all.find do |tz|
          tz.utc_offset == offset_seconds
        end.name
      rescue
        Account.current.time_zone
      end
    end

    def add_survey_cutoff(base_schedule_info)
      base_schedule_info['survey_cutoff'] = {
        'cutoff_after_occurrences_count' => config['schedule']['ends_after']
      }
    end

    def add_end_date(base_schedule_info)
      base_schedule_info['end_date'] = format_date(Time.zone.parse(schedule['end_date']))
    end

    def format_date(datetime)
      datetime.utc.strftime('%Y-%m-%dT%H:%M:%S.%LZ')
    end

    def extract_time_from_schedule
      value = schedule['schedule_time']
      if value&.include?('T')
        time_object = DateTime.parse(value)
        {
          'hour' => time_object.hour,
          'minute' => time_object.min,
          'survey_trigger_timezone' => ActiveSupport::TimeZone::MAPPING[self.class.get_timezone_from_datetime(value)]
        }
      else
        hour, minute = value&.split(':')&.map(&:to_i)
        {
          'hour' => hour,
          'minute' => minute
        }
      end
    end

    def build_calendar_info
      case schedule['frequency']
      when 'weeks'
        { 'days_of_the_week' => schedule['day_list'] }
      when 'months'
        day_of_month = schedule['month_occurrence'] || schedule['week_occurrence']
        days_of_week = Array.wrap(schedule['day_list']).presence
        { 'day_of_the_month' => day_of_month, 'days_of_the_week' => days_of_week }.compact
      else
        {}
      end
    end

    def sanitize_hash_data
      sanitize_hash_values config
    end

    def trigger_name_unique?
      primary_and_global_ws = [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
      return unless primary_and_global_ws.include? workspace_id

      same_name_record = account.survey_triggers.where(workspace_id: primary_and_global_ws, name: name)
      same_name_record = same_name_record.where.not(id: id) if id.present?

      errors.add(:name, :taken) if same_name_record.exists?
    end

    def channel_config_changed?
      return unless previous_changes['config']

      %w[survey_link_expiry_in_days reminder_days schedule].any? do |key|
        previous_changes['config'].first&.dig(key) != previous_changes['config'].second&.dig(key)
      end
    end

    def update_channels_required?
      return true if current_action == :create

      saved_change_to_trigger_type? || channel_config_changed? || saved_change_to_channels? || saved_change_to_active? # saved_change_to_active? will be true when survey trigger is paused or activated.
    end

    def delete_channels_required?
      current_action == :destroy || ((current_action == :update) && @deleted_channels.present?)
    end

    def update_channels_action
      return :update if current_action == :create || !saved_change_to_active?
      active? ? :activate : :pause
    end

    def current_action
      if transaction_include_any_action?([:create])
        :create
      elsif destroyed?
        :destroy
      else
        :update
      end
    end
  end
end
