# frozen_string_literal: true

class Release::ReleasesController < Release::ApplicationController
  include ApplicationHelper
  include ActionView::Helpers::UrlHelper
  include Itil::ApiControllerConcern
  include Itil::RedisKeys
  include Redis::TicketsRedis
  include Release::ReleasesHelper
  include Itil::FilterIndexHelperMethods
  include Itil::ItilQuickActionHelper
  include Itil::AdvancedFilterMethods

  include DataVersion::ETag
  include DataVersion::ControllerCaching

  skip_before_action :check_privilege, if: -> { [:form_fields, :api_form_fields].include?(action_name.to_sym) }
  before_action :set_current_workspace, :check_user_workspace, only: [:form_fields]
  before_action :api_set_locale, only: [:index, :api_form_fields, :show, :quick_action, :activities, :update]

  # render_etag should only be after api_set_locale filter, since ETag is constructed using locale
  render_etag(action_entity_map: { api_form_fields: Itil::ReleaseField.name })

  # let other filters run, this should always be the last filter.
  cached_response(action_entity_map: { api_form_fields: Itil::ReleaseField.name })

  # TODO: migrate release module activities to hypertrail
  # fetch activities from db table because we have not migrated activities for release module to hypertrail
  def load_activities
    @page_size = 20  # this is the page size as present in the newer mechanism (hypertrail)
    if params[:start_token].present?
      # fetch an extra activity to avoid extra api call when activity count == page size
      @activities = @item.activities.includes(:user).where('id < :offset', offset: params[:start_token].to_i).order(id: :desc).limit(@page_size + 1)
    else
      # fetch an extra activity to avoid extra api call when activity count == page size
      @activities = @item.activities.includes(:user).order(id: :desc).limit(@page_size + 1)
    end
  end

  # mimic the structure of activites response from hypertrail
  # and keep the content as it was present in legacy
  def activities_response
    activity_data = {}
    last_activity_id = 0
    @activities.each do |activity|
      activity_data[activity.id] = eval_activity_data(activity.activity_data)
      last_activity_id = activity.id
    end
    {
      activities: Release::ActivityBlueprint.render_as_hash(
        @activities,
        { activity_data: activity_data, view: :index }
      )[0..@page_size]  # we would have fetched one extra activity to determine whether to add next_page_url, so trim it
    }.tap do |result|
      next if activity_data.length <= @page_size  # if we get less activities, we would have exhausted all activities
      result[:next_page_url] = "#{request.protocol}#{request.host_with_port}/api/_/#{cname.pluralize}/#{@item.display_id}/activities?start_token=#{last_activity_id}"
    end
  end

  def worker_enqueue_enabled
    @worker_enqueue_enabled ||= true
  end

  private

  def ember_view?
    return @ember_enabled if defined?(@ember_enabled)
    @ember_enabled = ember_source? && !action.eql?(:filtered_index)
  end

  def filters_v2?
    return @adv_filters if defined?(@adv_filters)
    @adv_filters = ember_source? && action.eql?(:index)
  end

  def query_hash_class
    Release::ReleaseFilterQueryHash
  end

  def associate_changes
    if params[cname][:associated_change_ids].present?
      changes = current_account.itil_changes.visible.permissible(current_user).where(display_id: params[cname][:associated_change_ids])
      changes.each { |item| item.update(release_id: @item.id) } if changes.present?
    end
  end

  def itil_current_filter
    current_filter
  end

  def redis_key
    session_id = session[:session_id]
    ITIL_RELEASE_FILTERS % { account_id: current_account.id, user_id: current_user.id, session_id: session_id }
  end

  def cname
    params[:type].downcase
  end

  def blue_print
    Release::ReleaseBlueprint
  end

  def filter_type
    Itil::Filters::CustomReleaseFilter
  end

  def table_name
    "releases"
  end

  def customized_columns
    non_custom_columns
  end

  def default_columns
    ember_view? ? Itil::ApiReleaseConstants.default_selected_columns : Itil::ApiItilConstants::RELEASE_SELECTED_TABLE_UI_COLUMNS_AND_ASSOC
  end

  def release_associations_count
    count = @item.list_changes.visible.size
    return unless count > 0
    @assoc_modules << 'change'
    @associations_count += count
  end

  def fetch_assets_count
    @item.cmdb_requests.exclude_archived_ws({ join_table: :item, association_name: 'cmdb_config_items' }).size
  end

  def admin_module
    Workspace.multi_workspace_mode? && current_action?('api_form_fields')
  end

  def self.wrap_params
    Itil::ApiItilConstants::RELEASE_WRAP_PARAMS
  end

  def sanitize_view_pref_params
    return super unless ember_view?
    @view_preference = params.delete(:view_preference)&.to_sym
    render_request_error(:bad_request, 400) unless Itil::ApiItilConstants::VIEW_PREFERENCES_EMBER.include? @view_preference
  end

  def set_work_dates
    return unless @item.status == Itil::ReleaseConstants::COMPLETED

    # if release is completed, only then we should allow work_start_date and work_end_date to be different from
    # planned_start_date and planned_end_date
    work_start_date = params[cname].key?(:work_start_date) ? Time.zone.parse(params[cname][:work_start_date]) : @item.work_start_date
    work_end_date = params[cname].key?(:work_end_date) ? Time.zone.parse(params[cname][:work_end_date]) : @item.work_end_date

    @item.work_start_date_date = work_start_date.strftime("%Y-%m-%d") if work_start_date
    @item.work_start_date_time = work_start_date.strftime("%H:%M:%S") if work_start_date

    @item.work_end_date_date = work_end_date.strftime("%Y-%m-%d") if work_end_date
    @item.work_end_date_time = work_end_date.strftime("%H:%M:%S") if work_end_date
  end

  wrap_parameters(*wrap_params)
end
