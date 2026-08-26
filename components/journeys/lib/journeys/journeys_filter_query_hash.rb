# frozen_string_literal: true

module Journeys
  class JourneysFilterQueryHash < CustomFilterQueryHash
    include Itil::LookupMethods

    AUTOCOMPLETE_FIELDS = %w[requester_id owner_id requested_for_id].freeze

    attr_reader :query_hash, :meta, :current_context, :advanced

    def initialize(query_hash, current_context = Account.current, advanced = false)
      # Old v1 controller doesn't support advanced filters
      @advanced = false

      # Basic format: [...]
      @query_hash = Array.wrap(query_hash).map do |q|
        q = q.to_unsafe_h if q.respond_to?(:to_unsafe_h)
        q.transform_keys(&:to_s)
      end
      @meta = {}
      @current_context = current_context
    end

    def to_json
      @format = :presentable
      {
        query_hash: Array.wrap(query_hash).filter_map { |query| transform_query(query) },
        meta: meta
      }
    end

    def to_system_format
      @format = :system
      Array.wrap(query_hash).filter_map { |query| transform_query(query) }
    end

    private

    def transform_query(query)
      result = query.slice('condition', 'operator', 'value', 'type', 'datasource')
      result = result.except('type') if system_format?

      result['value'] = transform_value(query)
      result['type'] = 'default' # UI expects it so need to have it.
      result
    end

    def transform_value(query)
      return formatted_date_fields(query) if date_range?(query)
      system_format? ? transform_value_to_system(query) : transform_value_to_presentable(query)
    end

    def date_range?(query)
      query['condition'].in?(%w[created_at start_date close_date end_date]) &&
        query['operator'].in?(%w[with_in between])
    end

    def formatted_date_fields(query)
      val = query['value']

      if system_format?
        if val.is_a?(Hash)
          "#{format_time(val['from'])} - #{format_time(val['to'])}"
        else
          val
        end
      else
        return val unless val.is_a?(String) && val.include?(' - ')

        from, to = val.split(' - ')
        {
          from: format_time(from),
          to: format_time(to)
        }
      end
    end

    def format_time(time)
      parsed = Time.zone.parse(time)
      system_format? ? parsed.strftime('%d %b %Y') : parsed.iso8601
    end

    def transform_value_to_presentable(query)
      operator = query['operator']
      value = query['value']

      if autocomplete_field?(query)
        ids = value.is_a?(String) ? value.split(',') : Array(value)
        query['value'] = ids
        construct_meta(query)
        return ids
      end

      if Journeys::JourneysFilterConstants.array_valued_operators.include?(operator)
        return value.split(',') if value.is_a?(String)
        return Array(value)
      end
      value
    end

    def transform_value_to_system(query)
      val = query['value']

      if autocomplete_field?(query)
        val = Array(val).map do |v|
          if v.is_a?(Hash)
            v['id'].to_s
          elsif v.is_a?(ActionController::Parameters)
            v[:id].to_s
          else
            v.to_s
          end
        end
        return val.join(',')
      end

      val.is_a?(Array) ? val.join(',') : val.to_s
    end

    def autocomplete_field?(query)
      AUTOCOMPLETE_FIELDS.include?(query['condition'])
    end

    def custom_field?(query)
      query['type'] == 'custom_field'
    end

    def presentable_format?
      @format == :presentable
    end

    def system_format?
      @format == :system
    end

    def construct_meta(query)
      ids = query['value'].is_a?(String) ? query['value'].split(',') : Array(query['value'])
      field = sanitize_condition_param(query['condition'])
      return unless %w[requester_id requested_for_id].include?(field)
      replace_with_current_user_id(ids)
      meta[field] = UserBlueprint.render_as_hash(
        Account.current.all_users.name_only.select(:deleted).where(id: ids),
        view: :requester_ticket_filter
      )
    end

    def replace_with_current_user_id(ids)
      return unless ids.include?('0') || ids.include?('-1')
      ids.delete('0')
      ids.delete('-1')
      ids << User.current.try(:id).to_s
    end

    def sanitize_condition_param(condition)
      condition # placeholder if rename logic is added later
    end

    # Note: Advanced filters are not supported in the old v1 controller
    # This class is only used by the old controller which doesn't support advanced filters
    # Advanced filter logic has been removed to keep this class simple
  end
end
