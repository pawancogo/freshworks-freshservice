# frozen_string_literal: true

module ListView
  module Configs
    module Journeys
      # Configuration for Journey Request entity
      # Migrated from existing implementation to ListView Framework
      class JourneyRequestConfig < ListView::Framework::EntityConfig
        # ============================================
        # CONFIGURATION CONSTANTS
        # ============================================

        # Basic entity information
        ENTITY_CONFIG = {
          entity_name: 'journeys.journey_request',
          model_class_name: 'Journeys::Filter',
          base_route_path: 'employee_journeys/requests/v2',
          response_root_key: 'journey_request_filter',
          response_attributes: %i[id name default user_id advanced]
        }.freeze

        # Database associations
        ASSOCIATIONS = {
          filter: :custom_journey_request_filters,
          personalised_columns: :journey_request_personalised_columns_view,
          starred_filter_field: :starred_journey_request_filters,
          ui_preference_field: :journey_request_ui_preference
        }.freeze

        # Field classifications
        FIELDS = {
          filterable: %w[
            status
            type
            requester_id
            owner_id
            requested_for_id
            created_at
            end_date
            workspace_id
            journey_request_journey_id
          ],
          autocomplete: %w[
            requester_id
            owner_id
            requested_for_id
            workspace_id
            journey_request_journey_id
          ],
          date: %w[
            created_at
            end_date
          ],
          # Fields that should return raw IDs instead of enriched {id, value} objects
          # owner_id returns raw IDs per FE requirement; all other autocomplete fields return {id, value}
          raw_id_fields: %w[
            owner_id
          ]
        }.freeze

        # Sorting configuration
        SORTING = {
          default_field: :created_at,
          default_order: 'desc'
        }.freeze

        # View preferences
        VIEW_PREFS = {
          options: [:table, :compact],
          default: :table
        }.freeze

        # Permissions
        PERMISSIONS = {
          privilege: :view_journey_requests,
          feature: :journeys
        }.freeze

        # Pagination
        PAGINATION = {
          default_per_page: 30,
          options: [10, 25, 30, 50, 100]
        }.freeze

        # Visible default filters
        VISIBLE_DEFAULT_FILTERS = %w[
          in_progress
          my_in_progress
          all
          completed
          my_completed
        ].freeze

        # Translation keys for default filter labels
        DEFAULT_FILTER_LABEL_KEYS = {
          in_progress: 'js_translations.journeys.filter_views.in_progress',
          my_in_progress: 'js_translations.journeys.filter_views.my_in_progress',
          completed: 'js_translations.journeys.filter_views.completed',
          my_completed: 'js_translations.journeys.filter_views.my_completed',
          all: 'js_translations.journeys.filter_views.all'
        }.freeze

        # ============================================
        # ACCESSOR METHODS
        # ============================================
        # All accessor methods are now provided by EntityConfigAccessors concern
        # Methods include: entity_name, model_class_name, base_route_path,
        # response_root_key, response_attributes, filter_association,
        # personalised_columns_association, starred_filter_field, ui_preference_field,
        # filterable_fields, autocomplete_fields, date_fields, visible_default_filters,
        # default_sort_field, default_sort_order, view_preferences, default_view_preference,
        # required_privilege, required_feature, default_per_page, per_page_options,
        # default_filter_label_keys

        # ============================================
        # COLUMN DEFINITIONS (Headers)
        # ============================================

        def default_columns
          [
            # Title - FIXED (Non Removable)
            {
              name: 'title',
              position: 1,
              selected: true,
              fixed: true,
              is_sortable: true,
              sort_key: 'title',
              label: 'journeys.fields.title',  # Translation key
              key: 'title',
              field_type: nil,
              nested: nil,
              date_only: nil,
              frozen: true  # OLD API: title is frozen
            },

            # Type
            {
              name: 'type',
              position: 2,
              selected: true,
              fixed: false,
              is_sortable: true,
              sort_key: 'type',
              label: 'journeys.fields.type',  # Translation key
              key: 'journeyTypeName',
              field_type: nil,
              nested: nil,
              date_only: nil,
              frozen: true  # OLD API: type is frozen
            },

            # Status
            {
              name: 'status',
              position: 3,
              selected: true,
              fixed: false,
              is_sortable: true,
              sort_key: 'status',
              label: 'journeys.fields.status',  # Translation key
              key: 'statusLabelInfo',
              field_type: nil,  # OLD API: null for all fields
              nested: nil,
              date_only: nil,
              frozen: true  # OLD API: status is frozen
            },

            # Requester - FIXED (Non Removable)
            {
              name: 'requester',
              position: 4,
              selected: true,
              fixed: true,
              is_sortable: true,
              sort_key: 'requester_name',
              label: 'journeys.fields.requester',  # Translation key
              key: 'requester',
              field_type: nil,  # OLD API: null for all fields
              nested: nil,  # OLD API: null for all fields
              date_only: nil,
              frozen: false
            },

            # Owner
            {
              name: 'owner',
              position: 5,
              selected: true,
              fixed: false,
              is_sortable: false,
              sort_key: 'owner_id',
              label: 'journeys.fields.owner',  # Translation key
              key: 'owner_id',
              field_type: nil,  # OLD API: null for all fields
              nested: nil,  # OLD API: null for all fields
              date_only: nil,
              frozen: false
            },

            # Start Date
            {
              name: 'start_date',
              position: 6,
              selected: true,
              fixed: false,
              is_sortable: true,
              sort_key: 'created_at',
              label: 'journeys.fields.start_date',  # Translation key
              key: 'created_at',
              field_type: nil,  # OLD API: null for all fields
              nested: nil,
              date_only: nil,  # OLD API: null for all fields
              frozen: false
            },

            # End Date - Hidden by default
            {
              name: 'end_date',
              position: nil,
              selected: false,
              fixed: false,
              is_sortable: true,
              sort_key: 'end_date',
              label: 'journeys.fields.end_date',  # Translation key
              key: 'end_date',
              field_type: nil,  # OLD API: null for all fields
              nested: nil,
              date_only: nil,  # OLD API: null for all fields
              frozen: false
            },

            # Requested For - Hidden by default
            {
              name: 'requested_for',
              position: nil,
              selected: false,
              fixed: false,
              is_sortable: true,
              sort_key: 'requested_for_name',
              label: 'journeys.fields.requested_for',  # Translation key
              key: 'requestedFor',
              field_type: nil,  # OLD API: null for all fields
              nested: nil,  # OLD API: null for all fields
              date_only: nil,
              frozen: false
            }
          ]
        end

        # ============================================
        # DEFAULT FILTERS (Views)
        # ============================================

        def default_filters
          {
            # 1. In Progress
            in_progress: [
              {
                condition: 'status',
                operator: 'is_in',
                value: ::Journeys::JourneyRequestStatus::IN_PROGRESS.to_s
              },
              {
                condition: 'created_at',
                operator: 'with_in',
                value: 'six_months'
              }
            ],

            # 2. My In Progress
            my_in_progress: [
              {
                condition: 'status',
                operator: 'is_in',
                value: ::Journeys::JourneyRequestStatus::IN_PROGRESS.to_s
              },
              {
                condition: 'owner_id',
                operator: 'is_in',
                value: ['0']  # Current user
              },
              {
                condition: 'created_at',
                operator: 'with_in',
                value: 'six_months'
              }
            ],

            # 3. Completed
            completed: [
              {
                condition: 'status',
                operator: 'is_in',
                value: ::Journeys::JourneyRequestStatus::COMPLETED.to_s
              },
              {
                condition: 'created_at',
                operator: 'with_in',
                value: 'six_months'
              }
            ],

            # 4. My Completed
            my_completed: [
              {
                condition: 'status',
                operator: 'is_in',
                value: ::Journeys::JourneyRequestStatus::COMPLETED.to_s
              },
              {
                condition: 'owner_id',
                operator: 'is_in',
                value: ['0']  # Current user
              },
              {
                condition: 'created_at',
                operator: 'with_in',
                value: 'six_months'
              }
            ],

            # 5. All
            all: [
              {
                condition: 'created_at',
                operator: 'with_in',
                value: 'six_months'
              }
            ]
          }
        end

        def default_filter(filter_name, from_export = false)
          default_value = from_export ? :all : :in_progress
          filter_name = filter_name.blank? ? default_value : filter_name.to_sym
          default_filters.key?(filter_name) ? filter_name.to_s : default_value.to_s
          default_filters.fetch(filter_name, default_filters[default_value])
        end

        DEFAULT_FILTERS_FOR_SEARCH = {
          in_progress: "status:#{::Journeys::JourneyRequestStatus::IN_PROGRESS.to_s}"
          }.deep_freeze

        DEFAULT_FILTER_NAMES = [:my_in_progress, :my_completed, :completed].deep_freeze

        def default_filter_for_es_search(filter_name, current_user)
          filter_name = filter_name.to_sym
          Time.use_zone(current_user.time_zone) do
            if DEFAULT_FILTER_NAMES.include?(filter_name)
              "#{safe_send("#{filter_name}_filter", current_user)} AND #{created_months_ago(6)} AND #{deleted_condition}"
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
          "-status:#{::Journeys::JourneyRequestStatus::DELETION_IN_PROGRESS.to_s} AND -status:#{::Journeys::JourneyRequestStatus::DELETED.to_s}"
        end

        def all_journey_request_filter
          "#{created_months_ago(6)} AND #{deleted_condition}"
        end

        def in_progress_filter
          "status:#{::Journeys::JourneyRequestStatus::IN_PROGRESS.to_s}"
        end

        def completed_filter(current_user)
          "status:#{::Journeys::JourneyRequestStatus::COMPLETED.to_s}"
        end

        def my_in_progress_filter(current_user)
          "status:#{::Journeys::JourneyRequestStatus::IN_PROGRESS.to_s} AND owner_id:#{current_user&.id.to_i}"
        end

        def my_completed_filter(current_user)
          "status:#{::Journeys::JourneyRequestStatus::COMPLETED.to_s} AND owner_id:#{current_user&.id.to_i}"
        end

        # ============================================
        # FILTER OPERATORS
        # ============================================

        # Define which operators are available for each field type
        def operators_for_field(field_name)
          case field_name
          when 'status', 'type'
            # Select/dropdown fields
            %w[is_in is_not_in]

          when 'requester_id', 'owner_id', 'requested_for_id'
            # User/reference fields
            %w[is_in is_not_in is_not_provided]

          when 'workspace_id', 'journey_request_journey_id'
            # Reference/ID fields
            %w[is is_in is_not_in]

          when 'created_at', 'start_date', 'end_date'
            # Date fields (is_between = date range from/to; with_in = preset e.g. six_months)
            %w[with_in is_between is_greater_than is_less_than]

          else
            # Default operators
            %w[is is_in contains]
          end
        end

        # ============================================
        # SORT OPTIONS
        # ============================================

        def sort_fields
          [
            { key: 'created_at', label: I18n.t('journey_request_filter.sort_fields.created_at', default: 'Date started') },
            { key: 'status', label: I18n.t('journey_request_filter.sort_fields.status', default: 'Status') },
            { key: 'title', label: I18n.t('journey_request_filter.sort_fields.title', default: 'Title') },
            { key: 'end_date', label: I18n.t('journey_request_filter.sort_fields.end_date', default: 'Date Completed') },
            { key: 'requester_name', label: I18n.t('journey_request_filter.sort_fields.requester', default: 'Requester') },
            { key: 'requested_for_name', label: I18n.t('journey_request_filter.sort_fields.requested', default: 'Requested For') },
            { key: 'type', label: I18n.t('journey_request_filter.sort_fields.type', default: 'Journey Type') }
          ]
        end
      end
    end
  end
end
