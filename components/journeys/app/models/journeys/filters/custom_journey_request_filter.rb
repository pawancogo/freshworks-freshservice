# frozen_string_literal: true
module Journeys
  module Filters
    class CustomJourneyRequestFilter < Wf::Filter
      include ListView::Framework::AdvancedFilterNormalizer
      include VisibilityAttributesConcern

      def model_class_name
        'journey_request'
      end

      def model_columns
        []
      end

      include Cache::Memcache::Journeys::Filters::CustomJourneyRequestFilter

      attr_accessor :query_hash, :advanced_query_hash


      # ListView Framework compatibility: Add accessible_to_user scope
      scope :accessible_to_user, lambda { |user|
        left_joins(:accessibles)
          .where('wf_filters.user_id = ? OR admin_user_accesses.visibility IN (?)',
                 user.id,
                 [Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]])
          .distinct
      }

      after_commit :clear_cache_on_create_and_delete, on: [:create, :destroy]
      after_commit :clear_cache, on: :update
      after_create :create_accessible
      after_update :save_accessible

      DEFAULT_FILTERS = {
        in_progress: [
          { condition: 'status', operator: 'is_in', value: Journeys::JourneyRequestStatus::IN_PROGRESS.to_s },
          { condition: 'created_at', operator: 'with_in', value: 'six_months' }
        ],
        my_in_progress: [
          { condition: 'status', operator: 'is_in', value: Journeys::JourneyRequestStatus::IN_PROGRESS.to_s },
          { condition: 'owner_id', operator: 'is_in', value: ['0']},
          { condition: 'created_at', operator: 'with_in', value: 'six_months' }
        ],
        completed: [
          { condition: 'status', operator: 'is_in', value: Journeys::JourneyRequestStatus::COMPLETED.to_s },
          { condition: 'created_at', operator: 'with_in', value: 'six_months' }
        ],
        my_completed: [
          { condition: 'status', operator: 'is_in', value: Journeys::JourneyRequestStatus::COMPLETED.to_s },
          { condition: 'owner_id', operator: 'is_in', value: ['0'] },
          { condition: 'created_at', operator: 'with_in', value: 'six_months' }
        ],
        all: [
          { condition: 'created_at', operator: 'with_in', value: 'six_months' }
        ]
      }

      DEFAULT_FILTERS_FOR_SEARCH = {
        in_progress: "status:#{Journeys::JourneyRequestStatus::IN_PROGRESS.to_s}"
        }.deep_freeze

      DEFAULT_FILTER_NAMES = [:my_in_progress, :my_completed, :completed].deep_freeze

      def default_filter_for_es_search(filter_name)
        filter_name = filter_name.to_sym
        Time.use_zone(User.current.time_zone) do
          if DEFAULT_FILTER_NAMES.include?(filter_name)
            "#{safe_send("#{filter_name}_filter")} AND #{created_months_ago(6)} AND #{deleted_condition}"
          else
            filter = DEFAULT_FILTERS_FOR_SEARCH[filter_name]
            filter ? "#{filter} AND #{created_months_ago(6)} AND #{deleted_condition}" : all_journey_request_filter
          end
        end
      end

      def created_months_ago(months = 1)
        "created_at:>'#{Time.zone.now.ago(months.month).beginning_of_day.utc.iso8601}' AND created_at:<'#{Time.zone.now.utc.iso8601}'"
      end

      def deleted_condition
        "-status:#{Journeys::JourneyRequestStatus::DELETION_IN_PROGRESS.to_s} AND -status:#{Journeys::JourneyRequestStatus::DELETED.to_s}"
      end

      def all_journey_request_filter
        "#{created_months_ago(6)} AND #{deleted_condition}"
      end

      def in_progress_filter
        "status:#{Journeys::JourneyRequestStatus::IN_PROGRESS.to_s}"
      end

      def completed_filter
        "status:#{Journeys::JourneyRequestStatus::COMPLETED.to_s}"
      end

      def my_in_progress_filter
        "status:#{Journeys::JourneyRequestStatus::IN_PROGRESS.to_s} AND owner_id:#{User.current&.id.to_i}"
      end

      def my_completed_filter
        "status:#{Journeys::JourneyRequestStatus::COMPLETED.to_s} AND owner_id:#{User.current&.id.to_i}"
      end

      def permission?(user)
        (accessible.all_agents?) or (accessible.only_me? and accessible.user_id == user.id)
      end

      def self.get_query_hash(filter_name)
        DEFAULT_FILTERS[filter_name.to_sym]
      end

      def default_filter(filter_name, from_export = false)
        default_value = from_export ? :all : :in_progress
        filter_name = filter_name.blank? ? default_value : filter_name.to_sym
        self.name = DEFAULT_FILTERS.key?(filter_name) ? filter_name.to_s : default_value.to_s
        DEFAULT_FILTERS.fetch(filter_name, DEFAULT_FILTERS[default_value])
      end

      def self.default_field_filters
        DEFAULT_FILTERS
      end

      def create_accessible
        accessibles << Admin::UserAccess.new( {account_id: account_id }.merge(permitted_visibility_attributes) ) if visibility.present?
        save
      end

      def save_accessible
        return if visibility.blank?

        accessible.update(permitted_visibility_attributes)
      end

      # rubocop:disable Cop/CopDisableFinder
      # rubocop:disable Metrics/AbcSize
      def deserialize_from_params(params)
        initialize_filter_params(params)
        self.model_class_name = params[:wf_model] if params[:wf_model]
        self.id   = params[:wf_id].to_i if params[:wf_id].present?
        self.name = params[:filter_name].to_s.strip if params[:filter_name].present?
        @group_by = params[:group_by]
        @raw_query = params[:raw_query]
        @using_pagy = params[:pagy] || false
        action_hash = if params[:advanced_data_hash].present?
          process_advanced_query_hash_for_deserialize(params[:advanced_data_hash])
        else
          process_basic_query_hash_for_deserialize(params)
        end

        # Process all conditions for filter application
        action_hash.each do |filter|
          next unless filter['condition'].present? && filter['operator'].present? && filter['value'].present?

          add_condition(filter['condition'], filter['operator'].to_sym, filter['value'])
        end
        self.user_id = User.current.id
        self
      end

      def self.deserialize_from_params(params)
        filter = Account.current.custom_journey_request_filters.new(params[:wf_model])
        filter.deserialize_from_params(params)
      end

      def serialize_to_params(merge_params = {})
        {
          wf_type: self.class.name,
          wf_match: match,
          wf_model: model_class_name,
          wf_order: order,
          wf_order_type: order_type,
          wf_per_page: per_page,
          data_hash: query_hash,
          advanced_data_hash: advanced_query_hash
        }.merge(merge_params)
      end

      private

      def initialize_filter_params(params)
        @conditions = []
        @match = :and
        @key = params[:wf_key] || id.to_s
        @per_page = params[:wf_per_page] || default_per_page
        @page = params[:page] || 1
        @order_type = params[:wf_order_type] || default_order_type
        @order = params[:wf_order] || default_order
        @count_only = params[:count_only] || false
        @personalised_columns = params[:personalised_columns] if params[:personalised_columns]
      end
      # rubocop:enable Cop/CopDisableFinder
      # rubocop:enable Metrics/AbcSize

      # Process advanced filter format: { "all": [...], "any": [...] }
      # Uses shared logic from AdvancedFilterNormalizer to avoid duplication with BaseFilter
      def process_advanced_query_hash_for_deserialize(advanced_data_hash)
        process_advanced_query_hash(advanced_data_hash)
      end

      # Process basic filter format: array of conditions
      # Journey-specific: handles default filters via fetch_filter_conditions
      # Note: Differs from BaseFilter#process_basic_query_hash which takes data_hash directly
      def process_basic_query_hash_for_deserialize(params)
        action_hash = fetch_filter_conditions(params)
        self.query_hash = action_hash
        self.advanced_query_hash = nil
        action_hash
      end

      def fetch_filter_conditions(params)
        if params[:data_hash].blank?
          default_filter_hash(params[:filter_name])
        else
          # Handle both string (JSON) and hash/array formats
          if params[:data_hash].is_a?(String)
            ActiveSupport::JSON.decode(params[:data_hash])
          else
            params[:data_hash]
          end
        end
      end

      def default_filter_hash(filter_name)
        safe_name = filter_name.to_s.presence || 'all'
        DEFAULT_FILTERS.fetch(safe_name.to_sym, DEFAULT_FILTERS[:all])
      end
    end
  end
end
