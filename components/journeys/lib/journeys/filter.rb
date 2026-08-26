# frozen_string_literal: true

module Journeys
  module Filter
    SORT_FIELDS = [
      [:created_at, 'created_at'],
      [:status, 'status'],
      [:title, 'title'],
      [:end_date, 'end_date'],
      [:requester, 'requester'],
      [:requested, 'requested'],
      [:type, 'type']
    ]

    SORT_SQL_BY_KEY = Hash[SORT_FIELDS.map { |i| [i[0], i[0]] }]

    SORT_FIELD_OPTIONS = SORT_FIELDS.map do |i|
      [I18n.t("journey_request_filter.sort_fields.#{i[1]}"), i[0]]
    end.freeze

    SORT_ORDER_FIELDS = [
      [:asc, 'asc'],
      [:desc, 'desc']
    ]

    SORT_ORDER_FIELDS_BY_KEY = Hash[SORT_ORDER_FIELDS.map { |i| [i[0], i[0]] }]

    DEFAULT_VISIBLE_JOURNEY_FILTERS = %w[in_progress my_in_progress all completed my_completed].freeze
    DEFAULT_MY_VISIBLE_JOURNEY_FILTERS = %w[my_in_progress my_completed].freeze

    def self.fetch_journey_types(account)
      @journey_types ||= {}
      return @journey_types[account.id] if @journey_types.key?(account.id)

      key = MemcacheKeys.key(:account_journey_types, account.id)
      @journey_types[account.id] = MemcacheKeys.fetch(key) do
        response = ::Journeys::ApiHelper.fetch_data(:journey_types, {})
        response.present? ? response['response_data'] || [] : []
      end
    rescue StandardError => e
      Rails.logger.error("[fetch_journey_types] Error for account #{account.id}, key=#{key}: #{e.message}")
      @journey_types[account.id] = []
    end

    def self.journey_type_filters
      journey_type_groups = fetch_journey_types(Account.current)
      journey_type_groups.each_with_object({}) do |group, filters|
        category = group['category']
        category_name = group['category_name']
        (group['journey_types'] || []).each do |jt|
          next if jt['journey_type_id'].blank?

          key = "#{jt['journey_type_name'].parameterize.underscore}_journeys".to_sym
          filters[key] = {
            conditions: [{
              condition: 'type',
              operator: 'is_in',
              value: jt['journey_type_id'].to_s
            }],
            category: category,
            category_name: category_name
          }
        end
      end
    rescue StandardError => e
      Rails.logger.error("Error loading dynamic journey type filters: #{e.message}")
      {}
    end

    def self.sort_field_options
      SORT_FIELDS.map { |i| [I18n.t("journey_request_filter.sort_fields.#{i[1]}"), i[0]] }
    end

    MY_DASHBOARD_HIDDEN_FILTERS = %w[all]

    def self.default_visible_filters
      DEFAULT_VISIBLE_JOURNEY_FILTERS
    end

    def self.default_views
      default_visible_filters.map do |name|
        {
          id: name,
          name: translate_filter_name(name),
          default: true
        }
      end
    end

    def self.default_query_hash_for(filter_key)
      metadata = journey_type_filters[filter_key.to_sym]
      base_conditions = metadata ? metadata[:conditions] : []
      created_condition = {
        condition: 'created_at',
        operator: 'with_in',
        value: 'six_months',
        type: "default"
      }
      base_conditions + [created_condition]
    end

    def self.translate_filter_name(filter_key)
      translation_key = "js_translations.journeys.filter_views.#{filter_key}"
      I18n.t(translation_key, default: filter_key.to_s.humanize.titleize)
    end
  end
end
