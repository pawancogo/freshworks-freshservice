# frozen_string_literal: true
module Itil
  module WatchersConcern
    extend ActiveSupport::Concern

    included do
      include Itil::ApiChildObjectHelper
      include Itil::ApiBulkActionsHelper

      skip_before_action :load_object, :after_load_object
      before_action :load_parent_meta, :load_parent_object, except: [:unwatch_multiple]
      before_action :check_privilege
      before_action :validate_params, only: [:create, :destroy, :unwatch_multiple]
      before_action :load_object, only: [:destroy]
      before_action :delegator_validation, :build_object, only: [:create]
      before_action :validate_filter_params, :load_objects, only: [:index]
      before_action :load_objects_for, only: [:unwatch_multiple]
    end

    def index
      render_data({ watcher_ids: @items })
    end

    def create
      @item.save!
      Itil::WatcherNotifier.send_with_sidekiq(:notify_new_watcher, @parent,  @item, current_user.name) if notify_watcher?
      head :no_content
    end

    def destroy
      unwatch
      head :no_content
    end

    # will be used from bulk actions in list page
    def unwatch_multiple
      if worker_enqueue_enabled
        SidekiqWorker.enqueue(Itil::BulkActions::UnwatchItilItemsWorker, watchable_id: @items.ids, watchable_type: "Itil::#{params[:type].capitalize}", user_id: current_user.id)
      else
        Itil::Watcher.where(watchable_id: @items.ids, watchable_type: "Itil::#{params[:type].capitalize}", user_id: current_user.id).destroy_all
      end
      render_bulk_action_response
    end

    private

    def scoper
      unwatch_multiple? ? current_account.send(Itil::ApiItilConstants::PARENT_MAPPING[params[:type]]) : @parent.watchers
    end

    def unwatch
      @item.destroy!
      Itil::WatcherNotifier.send_with_sidekiq(:notify_watcher_on_removal, @parent, @item.user) if notify_watcher?
    end

    def load_object
      @item = scoper.find_by(user_id: params[:user_id])
      render_errors({ user_id: :invalid_user_id }, { code: :user_not_subscribed }) if @item.blank?
    end

    def load_objects
      @items = scoper.map(&:user_id)
    end

    def notify_watcher?
      current_user.id != @item.user_id && !@item.user.deactivated_agent?
    end

    def validate_params
      bulk_action_params = get_validation_params || params[cname]
      bulk_action_params[:type] = params[:type]
      @itil_watchers_validation = Itil::WatchersValidation.new(bulk_action_params)
      render_errors(@itil_watchers_validation.errors, @itil_watchers_validation.error_options) unless @itil_watchers_validation.valid?(action)
    end

    def get_validation_params
      case
      when create?
        params[cname].permit(Itil::ApiItilConstants::USER_ID)
      when unwatch_multiple?
        params[cname].permit(:ids)
      else
        { user_id: params[:user_id].to_i } if params[:user_id]
      end
    end

    def unwatch_multiple?
      @unwatch_multiple ||= current_action?('unwatch_multiple')
    end

    def validate_filter_params(additional_fields = [@parent_attr.to_s, Itil::ApiChildObjectConstants::TYPE])
      super
    end

    def delegator_validation
      @watcher_delegator = Itil::WatchersDelegator.new(@parent, params[cname])
      render_custom_errors(@watcher_delegator, true) unless @watcher_delegator.valid?
    end
  end
end
