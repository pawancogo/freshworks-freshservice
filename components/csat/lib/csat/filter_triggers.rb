# frozen_string_literal: true

module Csat
  class FilterTriggers
    attr_accessor :current_workspace, :custom_filter, :params

    def initialize(args)
      @current_workspace = Workspace.current
      @params = args
      @custom_filter = args['query_hash'].present?
    end

    def filter_records
      scoper.includes(:user).where(sql_query).order(Arel.sql('position IS NULL'), active: :desc, position: :asc, trigger_type: :asc, created_at: :asc)
    end

    private

    def scoper
      return Account.current.survey_triggers if params[:filter].eql?(Constants::ALL)
      current_workspace.survey_triggers
    end

    def sql_query
      return unless custom_filter
      construct_query(params[:query_hash])
    end

    def construct_query(conditions)
      sql_fragments = []
      values = []
      conditions.each do |condition|
        process_condition(sql_fragments, values, condition)
      end
      [sql_fragments.join(' AND '), *values]
    end

    def process_condition(sql_fragments, values, condition)
      field = condition['condition']
      value = condition['value']
      operator = condition['operator']
      case operator
      when 'is_in', 'is'
        if field.eql?('trigger_created_by')
          replace_with_current_user_id(value)
          field = 'created_by'
        end
        sql_fragments << "#{field} IN (?)"
        values << value
      when 'is_greater_than'
        return if value.eql?('-1')
        if value.is_a?(ActionController::Parameters) && value['from'] && value['to']
          sql_fragments << "#{field} BETWEEN ? AND ?"
          values << Time.zone.parse(value['from']).beginning_of_day.utc.iso8601 << Time.zone.parse(value['to']).end_of_day.utc.iso8601
        elsif value.eql?('yesterday')
          sql_fragments << "#{field} BETWEEN ? AND ?"
          values << format_date(value).beginning_of_day.utc.iso8601 << format_date(value).end_of_day.utc.iso8601
        else
          sql_fragments << "#{field} >= ?"
          values << format_date(value).utc.iso8601
        end
      when 'contains'
        sql_fragments << "#{field} LIKE ?"
        values << "%#{Search::Utils.extract_term(value)}%"
      end
    end

    def format_date(value)
      case value
      when ->(val) { val.to_i.to_s == val }
        value.to_i.minutes.until
      when 'today'
        Time.zone.now.beginning_of_day
      when 'yesterday'
        Time.zone.now.yesterday
      when 'week'
        Time.zone.now.beginning_of_week
      when 'month'
        Time.zone.now.beginning_of_month
      when 'two_months'
        Time.zone.now.beginning_of_day.ago(2.months)
      when 'six_months'
        Time.zone.now.beginning_of_day.ago(6.months)
      end
    end

    def replace_with_current_user_id(ids)
      return unless ids.include?(0)
      ids.delete(0.freeze)
      ids << User.current.try(:id)
    end
  end
end
