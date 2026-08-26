# frozen_string_literal: true

module Csat
  class SurveyTriggersController < Csat::ApplicationController
    include ReorderUtilityConcern
    include SurveyServHelper

    before_action :validate_subscription, only: [:create, :update, :quick_assign]
    # callback order should be maintained
    before_action :validate_params, only: [:create, :update, :quick_assign, :delete_channels]
    before_action :sanitize_params, only: [:create, :update]
    before_action :build_object, only: [:create]
    before_action :load_reply_template, only: :reply_template
    skip_before_action :load_object, only: :reorder

    def index
      super
      render_response(records: @items)
    end

    def show
      render_response
    end

    def reorder
      compare_and_reorder
    end

    def update
      super
      return if performed?

      render_response
    end

    def quick_assign
      @item.update(active: params[cname][:active]) if @item.active.to_s.to_bool != params[cname][:active]
      render_response
    end

    def delete_channels
      SidekiqWorker.enqueue(ChannelWorker, action: :delete, params: { survey_id: params[:survey_id], current_user_id: User.current.id, workspace_id: Workspace.current.display_id, channels: params[:channel_ids].map { |id| { 'id' => id } } })
      render_response(status: :accepted)
    end

    def reply_template
      subject, content = @email_notification.get_requester_template(current_user)
      render_data({ email_template: { subject: subject, body: content, enabled: @email_notification.requester_notification? }})
    end

    private

    def allowed_permit_action?
      super || [:quick_assign, :delete_channels].include?(action_name.to_sym)
    end

    def load_object
      id = current_action?('delete_channels') ? :trigger_id : :id
      @item = scoper.find_by(id: params[id])
      log_and_render_404 unless @item
    end

    def render_201_with_location
      render_response(status: :created)
    end

    def assign_protected
      @item.updated_by_user = User.current
      return unless create?

      @item.user = User.current
      @item.module_id = Constants::MODULE_TYPES[:ticket]
    end

    def scoper
      Workspace.current.survey_triggers
    end

    def reorder_scoper
      ids = params[:reorderlist].keys.map!(&:to_i)
      scoper.active.where(id: ids)
    end

    def load_objects
      @filter_query = FilterTriggers.new(params).filter_records
      super(@filter_query)
    end

    def validate_params
      validator = SurveyTriggerValidation.new(params[cname], @item, true)
      render_custom_errors(validator, true) unless validator.valid?(action)
    end

    def validate_filter_params
      params.permit(allowed_filter_params)
      sanitize_params_for_index
      return if performed?

      @filter = SurveyTriggerFilterValidation.new(params, nil, true)
      render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
    end

    def allowed_filter_params
      ApiConstants::DEFAULT_INDEX_FIELDS | ApiConstants::WORKSPACE_FIELD | [:query_hash, Constants::FILTER, Constants::MAX_TRIGGER_LIMIT]
    end

    def sanitize_params_for_index
      return if params[:query_hash].blank?

      params[:query_hash] = JSON.parse(params[:query_hash])
    rescue JSON::ParserError => e
      Rails.logger.error("Error occurred while parsing query hash params with message #{e.message}")
      render_errors({ query_hash: 'Incorrect query hash format'})
    end

    def blue_print
      SurveyTriggerBlueprint
    end

    def sanitize_params
      params[cname][:name].strip! if params[cname][:name]
      config_data = @item&.config || {}

      config_keys = %i[condition_data regulate survey_link_expiry_in_days reminder_days schedule]
      config_keys.each do |key|
        config_data[key] = params[cname].delete(key) if params[cname].key?(key)
      end

      params[cname][:config] = config_data unless config_data.empty?
      survey_info = params[cname].delete(:survey)
      return unless survey_info

      params[cname][:survey_info] = survey_info
    end

    def validate_subscription
      trigger_type = params[cname][:trigger_type] || SurveyTrigger.trigger_types[@item&.trigger_type]
      return unless trigger_type  # if trigger_type is not there in payload, return from here, validation method will take care of raising error

      is_scheduled_trigger = trigger_type == SurveyTrigger.trigger_types[:scheduled]
      render_error_and_return(:access_denied, 403) if is_scheduled_trigger && !pro_enterprise_account?
    end

    def accessible_permit_keys
      permitted_fields = "Csat::Constants::#{action_name.upcase}_FIELDS".constantize
      permitted_fields |= SurveyTrigger.trigger_types['transactional'].eql?(params[cname][:trigger_type]) ? [{ audience: [], event: [:name, :from, :to] }] : [:audience, :event]
      permitted_fields
    end

    def meta_options
      meta = paginate_options(true)
      meta[:count] = @filter_query.count
      meta[:has_next] = response.headers['Link'].present?
      meta[:max_limit] = survey_trigger_limit if params[Constants::MAX_TRIGGER_LIMIT].eql?('true')
      meta
    end

    def admin_module
      true
    end

    def permissible(workspace_id, permissible_workspace_ids)
      return super unless index? && Workspace.current.global_workspace?
      return permissible_workspace_ids.present?
    end

    def render_response(records: @item, status: :ok)
      render_view(blue_print, records, status, blueprinter_options)
    end

    def blueprinter_options
      return { view: :table_ui_private, root: :survey_triggers, meta: meta_options } if index?

      { view: :private_show, root: :survey_trigger }
    end

    def load_reply_template
      @email_notification = Workspace.current.email_notifications.find_by(notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE) || Workspace.primary_workspace.email_notifications.find_by(notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE)
    end

    def survey_trigger_limit
      survey_trigger_limit = Itil::RedisKeys::CSAT_SURVEY_TRIGGER_LIMIT % { account_id: Account.current.id }
      $redis_others.get(survey_trigger_limit)&.to_i || Constants::MAX_SURVEY_TRIGGER_LIMIT
    end
  end
end
