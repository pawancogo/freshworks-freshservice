# frozen_string_literal: true

module Ticket
  class SharersController < Ticket::ApplicationController
    include ::Helpdesk::Permission::Ticket
    include Ticket::TicketConcern
    include ArchivalConcern

    skip_before_action :build_object, :load_object, only: [:index, :create, :destroy, :email_notification, :auto_suggest]

    def index
      @response_data = {
        sharers: UserBlueprint.render_as_hash(@item.shared_users, view: :sharer_fields, cc_emails: @item.cc_email_hash[:cc_emails])
      }
      render '/response'
    end

    def create
      if add_sharer_info
        sharers = @item.shared_users.where(id: @added_sharers)
        user_emails = sharers.map(&:email)
        Ticket::AddCcEmail.new(user_emails, @item, [:cc_emails, :reply_cc]).call
        @response_data = {
          sharers: UserBlueprint.render_as_hash(sharers, view: :sharer_fields, cc_emails: @item.cc_email[:cc_emails])
        }
        render '/response'
      else
        render_errors(@item.errors)
      end
    end

    def destroy
      sharer_subscription = @item.sharer_subscriptions.find_by(user_id: params[:id])
      render_data({ errors: 'Sharer not found' }, status: :not_found) and return if sharer_subscription.blank?
      user_email = sharer_subscription.user.email
      @item.cc_email[:cc_emails].delete(user_email)
      @item.cc_email[:reply_cc].delete(user_email)
      sharer_subscription.destroy
      if @item.save
        head :no_content
      else
        render_errors(@item.errors)
      end
    end

    def email_notification
      sharer = @item.shared_users.find_by(id: params[:id])
      render_data({ errors: 'Sharer not found' }, status: :not_found) and return if sharer.blank?
      render_data({ errors: I18n.t('portal.max_cc_emails_added', max_count: TicketConstants.max_email_count) }, status: :unprocessable_entity) and return if email_notification_params[:enabled] == true && @item.cc_email.length >= TicketConstants.max_email_count

      add_or_remove_email(sharer.email)
      if @item.save
        @response_data = {
          sharer: UserBlueprint.render_as_hash(sharer, view: :sharer_fields, cc_emails: @item.cc_email[:cc_emails])
        }
        render '/response', status: :ok
      else
        render_errors(@item.errors)
      end
    end

    def auto_suggest
      conversation_emails = if Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'] == conversation.source
        (conversation.to_emails.map { |e| extract_email(e) } + conversation.cc_emails.map { |e| extract_email(e) }).uniq
      else
        conversation.cc_emails.map { |e| extract_email(e) }
      end
      users_without_access = users_without_ticket_access(conversation_emails)
      @response_data = {
        users: UserBlueprint.render_as_hash(users_without_access, view: :sharer_fields, cc_emails: @item.cc_email_hash[:cc_emails])
      }
      render '/response'
    end

    private

    def load_archive_supported_actions
      []
    end

    def restricted_entity_access(user)
      user.ticket_group_access?(@item) && user.object_workspace_access?(@item)
    end

    def users_without_ticket_access(conversation_emails)
      users = []
      users_without_shared = current_account.users.where(email: conversation_emails).where.not(id: @item.shared_users.ids)
      users_without_shared.find_each do |user|
        next if !current_account.account_additional_settings.additional_settings[:ticket_sharing_restricted_group_or_workspace] && !restricted_entity_access(user)
        if user.agent?
          users << user unless verify_ticket_permission(user, @item, false)
        else
          users << user unless user.support_ticket_accessible_without_share?(@item)
        end
      end
      users
    end

    def conversation
      @_conversation ||= @item.notes.find(params[:conversation_id])
    end

    def validate_filter_params
      super([:ticket_id])
    end

    def check_privilege
      return unless load_ticket_object
      return true if shared_ticket_access? && (index? || current_user_email_notification?)
      super
      verify_ticket_permission
    end

    def current_user_email_notification?
      current_action?('email_notification') && api_current_user.id == params[:id].to_i
    end

    def shared_ticket_access?
      @item.sharer_access?(api_current_user)
    end

    def email_notification_params
      @email_notification_params ||= params.require(:sharer).permit(:enabled)
    end

    def create_params
      @create_params ||= params.require(:sharer).permit(:sharer_ids)
    end

    def load_ticket_object
      @item = current_account.tickets.find_by(display_id: params[:ticket_id]) || fetch_archived_entity(params[:ticket_id])
      log_and_render_404(params[:ticket_id]) and return unless @item
      @item
    end

    def add_sharer_info
      return true if create_params[:sharer_ids].blank?
      @added_sharers = create_params[:sharer_ids] - @item.sharer_subscriptions.pluck(:user_id)
      @added_sharers.each do |sharer_id|
        unless current_account.account_additional_settings.additional_settings[:ticket_sharing_restricted_group_or_workspace]
          sharer = current_account.users.find(sharer_id)
          next unless restricted_entity_access(sharer)
        end
        @item.sharer_subscriptions.create(user_id: sharer_id)
      end
      notify_sharers_via_email( { ticket_id: @item.id, user_id: User.current.id, shared_user_ids: @added_sharers } )  if @added_sharers.present?
      true
    end

    def sanitize_params
      sharer_ids = create_params[:sharer_ids].split(',').map(&:strip).map(&:to_i)
      sharer_ids = current_account.users.where(id: sharer_ids).ids
      create_params[:sharer_ids] = sharer_ids
      render_errors({ message: I18n.t('portal.max_sharer_emails_added')  }, { code: :max_sharer_emails_added}) and return if (sharer_ids.length > TicketConstants.max_email_count) || ((sharer_ids.length + @item.sharer_subscriptions.count) > TicketConstants.max_email_count)
    end

    def notify_sharers_via_email(options)
      Helpdesk::TicketNotifier.send_with_sidekiq(:send_sharer_email, options)
    end

    def add_or_remove_email(user_email)
      if email_notification_params[:enabled] == true && !@item.cc_email[:cc_emails].include?(user_email)
        @item.cc_email[:cc_emails].push(user_email)
        @item.cc_email[:reply_cc].push(user_email)
      elsif email_notification_params[:enabled] == false && @item.cc_email[:cc_emails].include?(user_email)
        @item.cc_email[:cc_emails].delete(user_email)
        @item.cc_email[:reply_cc].delete(user_email)
      end
    end

    def validatable_workspace_id
      @item.workspace_id
    end
  end
end
