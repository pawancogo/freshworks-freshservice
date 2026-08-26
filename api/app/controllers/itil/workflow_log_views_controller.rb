# frozen_string_literal: true
module Itil
  class WorkflowLogViewsController < ::PersonalisedColumnsViewsController
    include ::Workflow::TransactionalViewConstants

  before_action :sanitize_sort_params, only: [:save_sort]
  before_action :load_sort_info, only: [:save]

  def save_sort
    view = current_user.wf_log_personalised_columns_view
    if view.present?
      data_set = view.data_set
    else
      view = current_user.build_wf_log_personalised_columns_view
      data_set = { columns: DEFAULT_COLUMN_CONFIG }
    end
    data_set['sort'] = params[:sort]
    view.data_set = data_set
    view.save
    @response_data = {success: 'success'}
    render '/response'
  end

  def requires_feature(feature_name)
    render_request_error(:require_feature, 403, feature: feature_name) unless current_account.workflow_feature_enabled?
  end

  private

  def load_sort_info
    params[:sort] = @view.data_set['sort'] if @view
  end

  def cname
    'wf_log'
  end

  def feature_name
    'workflow'
  end

  def sanitize_columns
    return false unless params[:columns].size <= TABLE_COLUMN_LIMITS
    params[:columns].keys.all? { |column_name| WF_TABLE_VIEW_COLUMNS.include?(column_name) }
  end

  def sanitize_sort_params
    data = params[:sort].first
    return false unless data.first.eql?('ts') && data.last.in?('asc', 'desc')
  end

  def load_personalised_columns
    @personalised_columns_view = current_user.safe_send("#{cname}_personalised_columns_view")
  end

  def build_view(col_data)
    data_set = { columns: col_data }
    data_set[:frozen_columns] = params[:frozen_columns] if params[:frozen_columns]
    data_set[:sort] = params[:sort] if params[:sort]
    unless @personalised_columns_view
      @personalised_columns_view = current_user.safe_send("build_#{cname}_personalised_columns_view", data_set: data_set)
    else
      @personalised_columns_view.assign_attributes({data_set: data_set})
    end
  end
  end
end
