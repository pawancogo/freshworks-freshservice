# frozen_string_literal: true
module Offboarding
  module Filters
    class CustomRequestFilter < Wf::Filter
      include VisibilityAttributesConcern
      include Offboarding::FilterConstants
      include Cache::Memcache::Offboarding::Filters::CustomRequestFilter
      include Offboarding::Search::RequestSearch
      include Offboarding::Filters::HelperMethods

      MODEL_NAME = 'Offboarding'

      attr_accessor :query_hash

      has_many :dashboard_widgets, -> {
        where(module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:offboarding])
      }, class_name: 'Dashboard::Widget', foreign_key: 'filter_id'

      after_commit :update_dashboard, on: :update, if: -> { Account.current.custom_dashboard_enabled? && access_restricted? }

      before_destroy :update_dashboard, if: -> { Account.current.custom_dashboard_enabled? }

      after_create :create_accessible
      after_update :save_accessible
      after_commit :clear_cache_on_create_and_delete, on: [:create, :destroy]
      after_commit :clear_cache, on: :update

      def self.deleted_condition(input)
        { 'condition' => 'deleted', 'operator' => 'is', 'value' => input}
      end

      def self.create_at_condition(input)
        { 'condition' => 'created_at', 'operator' => 'is_greater_than', 'value' => input}
      end

      DEFAULT_FILTERS = {
        my_open: [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => OPEN.join(',')}, { 'condition' => 'requester_id', 'operator' => 'is_in', 'value' => '0'}, create_at_condition('six_months')],
        all_open: [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => OPEN.join(',')}, create_at_condition('six_months')],
        my_completed: [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => CLOSED}, { 'condition' => 'requester_id', 'operator' => 'is_in', 'value' => '0'}, create_at_condition('six_months')],
        all: [create_at_condition('six_months')]
      }

      DEFAULT_FILTERS_FOR_SEARCH = {
        all_open: "status:#{OPEN.join(',')}"
      }.deep_freeze

      DEFAULT_FILTER_NAMES = [:my_open, :my_completed].deep_freeze

      def default_filter_for_es_search(filter_name)
        filter_name = filter_name.to_sym
        Time.use_zone(User.current.time_zone) do
          if DEFAULT_FILTER_NAMES.include?(filter_name)
            "#{safe_send("#{filter_name}_filter")} AND #{created_months_ago(6)}"
          else
            filter = DEFAULT_FILTERS_FOR_SEARCH[filter_name]
            filter ? "#{filter} AND #{created_months_ago(6)}" : all_ofb_request_filter
          end
        end
      end

      def created_months_ago(months = 1)
        "created_at:>'#{Time.zone.now.ago(months.month).beginning_of_day.utc.iso8601}' AND created_at:<'#{Time.zone.now.utc.iso8601}'"
      end

      def all_ofb_request_filter
        "#{created_months_ago(6)}"
      end

      def my_open_filter
        "status:#{OPEN.join(',')} AND requester_id:#{User.current&.id.to_i}"
      end

      def my_completed_filter
        "status:#{CLOSED} AND requester_id:#{User.current&.id.to_i}"
      end

      def default_filter(filter_name, from_export = false)
        default_value = from_export ? :all : :my_open
        filter_name = filter_name.blank? ? default_value : filter_name.to_sym
        offb_default_filter = DEFAULT_FILTERS
        self.name = (offb_default_filter.key?(filter_name) ? filter_name : default_value).to_s
        filter_name = filter_name.to_sym if filter_name.present?
        offb_default_filter.fetch(filter_name, offb_default_filter[default_value])
      end

      def get_module_name
        :offboarding
      end

      def initialize_filter_params(params)
        @conditions = []
        @match = :and
        @key                  = params[:wf_key] || id.to_s
        @per_page             = params[:wf_per_page] || default_per_page
        @page                 = params[:page] || 1
        @order_type           = params[:wf_order_type] || default_order_type
        @order                = params[:wf_order] || default_order
        @count_only           = params[:count_only] || false
        @personalised_columns = params[:personalised_columns] if params[:personalised_columns]
      end

      def self.get_query_hash(filter_name)
        default_filter = DEFAULT_FILTERS
        default_filter[filter_name.to_sym]
      end

      def create_accessible
        accessibles << Admin::UserAccess.new( {account_id: account_id }.merge(permitted_visibility_attributes) ) if visibility.present?
        save
      end

      def save_accessible
        @updated_accessible = accessible
        return if visibility.blank?

        @updated_accessible.update(permitted_visibility_attributes)
      end

      def permission?(user)
        (accessible.all_agents?) or (accessible.only_me? and accessible.user_id == user.id)
      end

      def results_paginate(recs)
        @using_pagy ? recs : recs.paginate(page: page, per_page: per_page)
      end

      def results
        @results ||= begin
          handle_empty_filter!
          all_conditions = sql_conditions
          all_joins = get_joins(all_conditions)
          if @raw_query
            recs = model_class.where(all_conditions).joins(all_joins)
            recs = recs.group(@group_by).order(count_all: :desc) if @group_by
          else
            @preload_associations = [:requester] if @preload_associations.blank?
            recs = results_paginate(model_class.preload(@preload_associations)
            .order(order_clause).where(all_conditions).joins(all_joins))
            recs.wf_filter = self
          end
          recs
        end
      end

      def sql_conditions
        @sql_conditions ||= begin
          if errors?
            [' 1 = 2 ']
          else
            all_sql_conditions = ['']
            process_conditions(all_sql_conditions)
          end
        end
      end

      def self.deserialize_from_params(params)
        filter = Account.current.custom_offboarding_request_filters.new(params[:wf_model])
        filter.deserialize_from_params(params)
      end

      def deserialize_from_params(params)
        initialize_filter_params(params)
        set_model_class_name(params)
        set_id(params)
        set_name(params)
        set_additional_attributes(params)
        set_query_hash_and_conditions(params)
        set_user_id
        self
      end

      def serialize_to_params(merge_params = {})
        params = {}
        params[:wf_type]        = self.class.name
        params[:wf_match]       = match
        params[:wf_model]       = model_class_name
        params[:wf_order]       = order
        params[:wf_order_type]  = order_type
        params[:wf_per_page]    = per_page
        params[:data_hash] = query_hash
        params

      end

      def definition
        @definition ||= begin
          defs = {}
          field_operator_mapping = {}
          query_hash.each do |filter|
            field_operator_mapping[filter['condition']] = filter['operator']&.to_sym
          end
          Offboarding::ApiOffboardingConstants::DEFAULT_COLUMNS_KEYS_BY_TOKEN.each do |name, cont|
            defs[name.to_sym] = { get_op_list(cont).to_sym => cont  , :name => name, :container => cont, :operator => get_op_list(cont) }
          end
          defs[:"offboarding_requests.id"] = ({operator: :is_in, is_in: :dropdown, options: [], name: 'offboarding_requests.id', container: :dropdown})
          defs
        end
      end

      def default_filter_hash(filter_name)
        filter_name = filter_name.presence || 'my_open'
        default_filter = DEFAULT_FILTERS
        default_filter[filter_name.to_sym]
      end

      protected

      def access_restricted?
        accessible_record = @updated_accessible || accessible
        return unless accessible_record.model_changes.key?(:visibility) && accessible_record.only_me?

        @access_changes = { restricted_to_user_id: User.current.id }
        return true
      end

      def update_dashboard
        SidekiqWorker.enqueue(Dashboard::Updater::FilterLevel, {access_changes: @access_changes, filter_id: id,
        module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:offboarding]})
      end
    end
  end
end
