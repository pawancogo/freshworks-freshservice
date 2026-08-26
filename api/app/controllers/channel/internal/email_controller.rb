# frozen_string_literal: true

module Channel
  module Internal
    class EmailController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern

      skip_before_action :load_object
      before_action :validate_to_roles, :sanitize_to_roles, only: [:outbound], if: -> { params[cname][:to_roles].present? }
      before_action :validate_user_ids, :sanitize_user_ids, only: [:outbound], if: -> { params[cname][:user_ids].present? }
      before_action :validate_to_workspace_roles, :sanitize_to_workspace_roles, only: [:outbound], if: -> { params[cname][:to_workspace_roles].present? }
      before_action :sanitize_email_config, only: [:outbound]
      before_action :validate_params
      before_action :set_friendly_email, only: [:outbound]

      # POST 'channel/internal/email/send'
      def outbound
        EmailNotifier.send_with_sidekiq(:trigger, params_hash(permitted_params))
        head :accepted
      end

      # POST 'channel/internal/email/templates/:id/send'
      # POST 'channel/internal/email/ws/:workspace_id/templates/:id/send'
      def templated_outbound
        EmailNotifier.send_with_sidekiq(:trigger_template, params_hash(permitted_params), notification.notification_type, params[:workspace_id])
        head :accepted
      end

      # POST 'channel/internal/email/file-templates/send'
      def outbound_email_by_user_id
        EmailNotifier.send_with_sidekiq(:trigger_file_template, params_hash(permitted_params.merge(user_id: current_user.id)))
        head :accepted
      end

      private

      def validate_params
        email_validation = OutboundEmailValidation.new(permitted_params, nil, false, action)
        render_errors(email_validation.errors, email_validation.error_options) unless email_validation.valid?(action)
      end

      def validate_to_roles
        render_request_error :unprocessable_entity, 422 unless params[cname][:to_roles].is_a?(Array)
      end

      def validate_to_workspace_roles
        render_request_error :unprocessable_entity, 422 unless params[cname][:to_workspace_roles].is_a?(Array)
      end

      def validate_user_ids
        render_request_error :unprocessable_entity, 422 unless params[cname][:user_ids].is_a?(Array)
      end

      def sanitize_user_ids
        params[cname][:to] ||= []
        user_emails = get_user_emails_from_ids(params[cname][:user_ids])
        params[cname][:to].concat(user_emails)
      end

      def sanitize_to_roles
        params[cname][:to] ||= []
        sanitize_to_roles_account
        params[cname][:to].uniq!
      end

      def sanitize_to_roles_account
        params[cname][:to_roles].each  do |role|
          render_request_error :unprocessable_entity, 422 and return if PRIVILEGES[role.to_sym].blank?
          users_for_role = get_user_emails_from_role(role)
          params[cname][:to].concat(users_for_role)
        end
      end

      def sanitize_to_workspace_roles
        params[cname][:to_workspace_roles].each  do |current_workspace_role|
          return if performed?
          process_workspace_for_emails(current_workspace_role)
        end
        params[cname][:to].uniq!
      end

      def process_workspace_for_emails(current_workspace_role)
        return unless current_account.workspaces_from_cache_by_display_ids.key?(current_workspace_role[:workspace_id].to_i)
        current_workspace = current_account.workspaces_from_cache_by_display_ids.fetch(current_workspace_role[:workspace_id].to_i)
        current_workspace_role[:roles].each do |role|
          render_request_error :unprocessable_entity, 422 and return if PRIVILEGES[role.to_sym].blank?
          users_for_role = get_user_emails_from_role(role, current_workspace)
          params[cname][:to].concat(users_for_role) if users_for_role.present?
        end
        # avoid adding any more logic here, since there is a chance that the request would already be responded to within the loop
        # however, if you must, add a `performed?` check.
      end

      def get_user_emails_from_ids(user_ids)
        current_account.agents_from_cache.collect do |agent|
          agent.email if user_ids.include?(agent.user_id)
        end.compact
      end

      def get_user_emails_from_role(role, local_context = current_account)
        local_context.agents_from_cache.collect do |agent|
          agent.user.email if agent.user.privilege?(role.to_sym)
        end.compact
      end

      # This method is responsible for converting the email_config id to email_config reply_email.
      def sanitize_email_config
        @email_config = current_account.email_configs.find_by(id: params[cname][:email_config_id])
        params[cname][:from] = @email_config&.reply_email || current_context.default_email
      end

      def set_friendly_email
        params[cname][:from] = @email_config&.friendly_email if params[cname][:set_friendly_email]
      end

      def permitted_params
        params.require(:email).permit(params_allow_list[action])
      end

      def params_allow_list
        @@params_allow_list ||= {
          outbound: %i[from to user_ids cc bcc reply_to subject body to_roles to_workspace_roles attachments email_config_id workspace_id set_friendly_email attachment_ids],
          templated_outbound: [:from, :to, :cc, :bcc, :reply_to, :agent_notification, placeholders:{}],
          outbound_email_by_user_id: [:s3_file_path, :template, :error_message, :app_name, :installed_application_id, :attachment_id, import_metrics: {}]
        }
      end

      def notification
        @_notification ||= (current_context.email_notifications.find_by(notification_type: params[:id]) || raise(ActiveRecord::RecordNotFound))
      end

      # overridden method to send 422 http status, instead of 400 when missing/invalid params are in request
      # Its a temp Hack. Permanent solution would be to rewrite `ErrorHelper.format_error`
      # without breaking existing API behaviour
      def error_response_status
        :unprocessable_entity
      end
    end
  end
end
