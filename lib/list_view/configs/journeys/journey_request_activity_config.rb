# frozen_string_literal: true

module ListView
  module Configs
    module Journeys
      # Configuration for Journey Request Activity entity
      # Defines columns, filters, and behavior specific to journey request activities
      class JourneyRequestActivityConfig < ListView::Framework::EntityConfig
        # ============================================
        # CONFIGURATION CONSTANTS
        # ============================================

        # Basic entity information
        ENTITY_CONFIG = {
          entity_name: 'journeys.journey_request_activity',
          model_class_name: 'Journeys::JourneyRequestActivity',
          base_route_path: 'employee_journeys/requests/activities',
          response_root_key: 'journey_request_activity_filter',
          response_attributes: %i[id name default user_id advanced]
        }.freeze

        # Database associations
        ASSOCIATIONS = {
          filter: :custom_journey_request_activity_filters,
          personalised_columns: :journey_request_activity_personalised_columns_view,
          starred_filter_field: :starred_journey_request_activity_filters,
          ui_preference_field: :journey_request_activity_ui_preference
        }.freeze

        # Field classifications
        FIELDS = {
          filterable: %w[
            journey_request_id
            journey_config_id
            journey_request_journey_id
            assignee_id
            status
            state
            start_date
            due_date
            closed_at
            inprogress_at
            updated_at
            type
            workspace_id
            journey_request_status
            journey_request_type
            display_id
            journey_request_id
            activity_id
          ],
          autocomplete: %w[
            activity_config_id
            assignee_id
            journey_request_id
            journey_config_id
            journey_request_journey_id
            display_id
            activity_id
          ],
          date: %w[
            start_date
            due_date
            closed_at
            closed_date
            inprogress_at
            updated_at
          ],
          # Fields that can have nested_fields for custom field filtering
          nested_field_parents: %w[
            journey_config_id
          ]
          # No raw_id_fields - all autocomplete fields return enriched {id, value} objects (QA-tested behavior)
        }.freeze

        # Sorting configuration
        SORTING = {
          default_field: :inprogress_at,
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
          options: [10, 20, 30, 50, 80, 100]
        }.freeze

        # Visible default filters
        VISIBLE_DEFAULT_FILTERS = %w[
          all_activities
          in_progress_activities
          overdue_activities
          near_due_date_activities
        ].freeze

        # Translation keys for default filter labels
        DEFAULT_FILTER_LABEL_KEYS = {
          all_activities: 'js_translations.journey_activities.filter_views.all_activities',
          in_progress_activities: 'js_translations.journey_activities.filter_views.in_progress_activities',
          overdue_activities: 'js_translations.journey_activities.filter_views.overdue_activities',
          near_due_date_activities: 'js_translations.journey_activities.filter_views.near_due_date_activities'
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
            # Activity Name - NON REMOVABLE (fixed: true)
            {
              name: 'activity_name',
              position: 1,
              selected: true,
              fixed: true,
              is_sortable: true,
              sort_key: 'activity_name',
              label: 'Activity Name',
              key: 'activityName',
              field_type: nil,
              nested: nil,
              date_only: nil,
              frozen: false
            },

            # Activity Type
            {
              name: 'activity_type',
              position: 2,
              selected: true,
              fixed: false,
              is_sortable: true,
              sort_key: 'activity_type',
              label: 'Activity Type',
              key: 'activityType',
              field_type: nil,
              nested: nil,
              date_only: nil,
              frozen: false
            },

            # Journey Request Name
            {
              name: 'journey_request_name',
              position: 3,
              selected: true,
              fixed: false,
              is_sortable: true,
              sort_key: 'journey_request_id',
              label: 'Journey Request Name',
              key: 'journeyRequestName',
              field_type: nil,
              nested: nil,
              date_only: nil,
              frozen: false
            },

            # Journey Type
            {
              name: 'journey_type',
              position: 4,
              selected: true,
              fixed: false,
              is_sortable: false,
              sort_key: 'journey_type',
              label: 'Journey Type',
              key: 'journeyType',
              field_type: nil,
              nested: nil,
              date_only: nil,
              frozen: false
            },

            # Assigned to
            {
              name: 'assigned_to',
              position: 5,
              selected: true,
              fixed: false,
              is_sortable: true,
              sort_key: 'assigned_to_id',
              label: 'Assigned to',
              key: 'assignedTo',
              field_type: nil,
              nested: nil,
              date_only: nil,
              frozen: false
            },

            # Status
            {
              name: 'status',
              position: 6,
              selected: true,
              fixed: false,
              is_sortable: true,
              sort_key: 'status',
              label: 'Status',
              key: 'statusLabelInfo',
              field_type: nil,
              nested: nil,
              date_only: nil,
              frozen: false
            },

            # State
            {
              name: 'state',
              position: 7,
              selected: true,
              fixed: false,
              is_sortable: false,
              sort_key: 'state',
              label: 'State',
              key: 'state',
              field_type: nil,
              nested: nil,
              date_only: nil,
              frozen: false
            },

            # Start Date
            {
              name: 'start_date',
              position: 8,
              selected: true,
              fixed: false,
              is_sortable: true,
              sort_key: 'inprogress_at',
              label: 'Start Date',
              key: 'inprogress_at',
              field_type: nil,
              nested: nil,
              date_only: nil,
              frozen: false
            },

            # Due Date - Hidden by default
            {
              name: 'due_date',
              position: nil,
              selected: false,
              fixed: false,
              is_sortable: true,
              sort_key: 'due_date',
              label: 'Due Date',
              key: 'due_date',
              field_type: nil,
              nested: nil,
              date_only: nil,
              frozen: false
            },

            # Closed Date - Hidden by default
            {
              name: 'closed_date',
              position: nil,
              selected: false,
              fixed: false,
              is_sortable: true,
              sort_key: 'closed_at',
              label: 'Closed Date',
              key: 'closed_at',
              field_type: nil,
              nested: nil,
              date_only: nil,
              frozen: false
            }
          ]
        end

        # ============================================
        # DEFAULT FILTERS (Views)
        # These are NOT stored in database
        # Generated dynamically from these constants
        # ============================================

        def default_filters
          {
            # 1. All Activities (shown first)
            all_activities: [
              {
                condition: 'inprogress_at',
                operator: 'with_in',
                value: 'six_months'
              }
            ],

            # 2. In Progress Activities
            in_progress_activities: [
              {
                condition: 'status',
                operator: 'is_in',
                value: ::Journeys::JourneyRequestActivityStatus::IN_PROGRESS.to_s
              },
              {
                condition: 'inprogress_at',
                operator: 'with_in',
                value: 'six_months'
              }
            ],

            # 3. Overdue Activities (not in terminal status)
            overdue_activities: [
              {
                condition: 'state',
                operator: 'due_by_op',
                value: ["2"] # Overdue state
              }
            ],

            # 4. Near Due (Almost Due) Date Activities
            near_due_date_activities: [
              {
                condition: 'state',
                operator: 'due_by_op',
                value: ["1"] # Near Due Date state
              }
            ]
          }
        end

        def default_filter(filter_name, from_export = false)
          default_value = from_export ? :all_activities : :in_progress_activities
          filter_name = filter_name.blank? ? default_value : filter_name.to_sym
          default_filters.key?(filter_name) ? filter_name.to_s : default_value.to_s
          default_filters.fetch(filter_name, default_filters[default_value])
        end

        DEFAULT_FILTERS_FOR_SEARCH = {
          in_progress_activities: "status:#{::Journeys::JourneyRequestActivityStatus::IN_PROGRESS.to_s}"
        }.deep_freeze

        DEFAULT_FILTER_NAMES = [:overdue_activities, :near_due_date_activities].deep_freeze

        def default_filter_for_es_search(filter_name, current_user)
          filter_name = filter_name.to_sym
          Time.use_zone(current_user.time_zone) do
            if DEFAULT_FILTER_NAMES.include?(filter_name)
              "#{safe_send("#{filter_name}_filter")} AND #{deleted_condition}"
            else
              filter = DEFAULT_FILTERS_FOR_SEARCH[filter_name]
              filter ? "#{filter} AND #{in_progress_months_ago(6)} AND #{deleted_condition}" : all_activities_filter
            end
          end
        end

        def in_progress_months_ago(months = 1)
          "inprogress_at:>'#{Time.zone.now.ago(months.month).beginning_of_day.utc.iso8601}' AND inprogress_at:<'#{Time.zone.now.utc.iso8601}'"
        end

        def deleted_condition
          "-status:#{::Journeys::JourneyRequestActivityStatus::SKIP_IN_PROGRESS.to_s} AND -status:#{::Journeys::JourneyRequestActivityStatus::CANCELLATION_IN_PROGRESS.to_s} AND -journeyrequest.status:#{::Journeys::JourneyRequestStatus::DELETION_IN_PROGRESS.to_s} AND -journeyrequest.status:#{::Journeys::JourneyRequestStatus::DELETED.to_s}"
        end

        def all_activities_filter
          "#{in_progress_months_ago(6)} AND #{deleted_condition}"
        end

        def in_progress_activities_filter
          "status:#{::Journeys::JourneyRequestActivityStatus::IN_PROGRESS.to_s}"
        end

        def default_base_query_for_overdue_and_near_due_date_activities
          "(status:#{::Journeys::JourneyRequestActivityStatus::TO_BE_INITIATED.to_s} OR status:#{::Journeys::JourneyRequestActivityStatus::IN_PROGRESS.to_s})"
        end

        def now_utc
          Time.zone.now.utc
        end

        def overdue_activities_filter
          "due_date:<'#{now_utc.iso8601}' AND #{default_base_query_for_overdue_and_near_due_date_activities}"
        end

        def near_due_date_activities_filter
          end_of_tomorrow = (now_utc.to_date + 1).to_time.utc + (23 * 3600 + 59 * 60 + 59) + 0.999
          "(due_date:>'#{now_utc.iso8601}' AND due_date:<'#{end_of_tomorrow.iso8601}' AND #{default_base_query_for_overdue_and_near_due_date_activities})"
        end

        # ============================================
        # FILTER OPERATORS
        # ============================================

        # Define which operators are available for each field type
        # Supported operators: is, is_in, with_in, due_by_op, is_between
        def operators_for_field(field_name)
          case field_name
          when 'state'
            # State field with due_by operator
            %w[is is_in due_by_op]

          when 'start_date', 'due_date', 'closed_at', 'inprogress_at', 'updated_at'
            # Date fields
            %w[with_in is_between]
          else
            # All other fields (status, type, assignee_id, workspace_id, etc.)
            %w[is is_in]
          end
        end

        # Fields that can have nested_fields for custom field filtering
        def nested_field_parents
          FIELDS[:nested_field_parents] || []
        end

        # ============================================
        # SORT OPTIONS
        # ============================================

        def sort_fields
          [
            { key: 'title', label: I18n.t('journey_request_activity_filter.sort_fields.title', default: 'Activity name') },
            { key: 'type_name', label: I18n.t('journey_request_activity_filter.sort_fields.type_name', default: 'Activity type') },
            { key: 'journeyrequest.title', label: I18n.t('journey_request_activity_filter.sort_fields.journeyrequest_title', default: 'Journey request title') },
            { key: 'journeyrequest.type_name', label: I18n.t('journey_request_activity_filter.sort_fields.journeyrequest_type_name', default: 'Journey type') },
            { key: 'status_name', label: I18n.t('journey_request_activity_filter.sort_fields.status_name', default: 'Status') },
            { key: 'inprogress_at', label: I18n.t('journey_request_activity_filter.sort_fields.inprogress_at', default: 'Start date') },
            { key: 'due_date', label: I18n.t('journey_request_activity_filter.sort_fields.due_date', default: 'Due date') },
            { key: 'closed_date', label: I18n.t('journey_request_activity_filter.sort_fields.closed_date', default: 'Closed date') }
          ]
        end
      end
    end
  end
end
