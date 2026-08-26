# frozen_string_literal: true
module Sandbox
  class DestroyEmailNotification
    INTERVALS = [Float::INFINITY, 20, 10, 5, -Float::INFINITY]

    def initialize(account, workspace_id = nil)
      @account = account
      @now = DateTime.now
      @current_interval = Float::INFINITY
      @next_interval = -Float::INFINITY
      @workspace = @account.workspaces.find_by(display_id: workspace_id)  if workspace_id.present?
      sb_config = Config.sandbox_config
      sb_config ||= @account.configs.sandbox_config

      sb_config ||= ::Config.find_by(account_id: @account.id, config_type: ::Config::TYPES[:sandbox_config])

      @config = sb_config.config
      if @workspace.nil?
        @expiry = @config.dig(:sandbox, :expiry_date).to_datetime
      else
        @expiry = @config.dig(:sandbox, :workspace_info)[@workspace.display_id.to_i][:expiry_date].to_datetime
      end
      rdays = (@expiry - @now).to_i
      INTERVALS.each_with_index do |cint, idx|
        nint = INTERVALS[idx + 1]
        if cint > rdays && rdays >= nint
          @current_interval, @next_interval = cint, nint
          break
        end
      end
    end

    def enqueue
      return if  @next_interval.infinite?

      kairos_args = {
        method: 'enque_job',
        id: "#{@account.id}_#{@workspace.display_id}",
        scheduled_time: ((@expiry - @next_interval.days) + 5.minutes).iso8601,
        partition: KairosWrapper::LOW_RPM,
        webhook_params: {
          account_id: @account.id,
          workspace_id: @workspace.display_id,
          to_invoke: 'sandbox_destroy_notify'
        }
      }
      Rails.logger.info "Enqueing #{@next_interval.days} days before #{@workspace.name} sandbox expires -- Exp Date: #{@expiry}"
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, kairos_args)
    end

    def dequeue

      kairos_args = {
        method: 'deque_job',
        id: "#{@account.id}_#{@workspace.display_id}",
        partition: KairosWrapper::LOW_RPM,
        webhook_params: {
          account_id: @account.id,
          workspace_id: @workspace.display_id,
          to_invoke: 'sandbox_destroy_notify'
        }
      }
      Rails.logger.info "Dequeue job initiated for #{@workspace.name} sandbox expiry reminder"
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, kairos_args)
    end

    def send_expiry_notification
      return if  @current_interval.infinite?

      if @workspace.present? && @account.workspaces_from_cache_by_display_ids[@workspace.display_id.to_i].restricted?
        to_emails = @account.workspace_privileges.includes(:user).where(leader: true).where(workspace_id: @workspace.display_id).map(&:user).map(&:email)
      else
        to_emails = @account.roles.account_admin_role.users.map(&:email)
        to_emails.concat(@account.roles.find_by(name: 'Admin').users.map(&:email)).uniq! if @account.roles.find_by(name: 'Admin')
        to_emails.concat(@account.workspace_admins([@workspace.display_id]).users.map(&:email)).uniq! if @workspace.present?
      end

      if @workspace.blank?
        subject = I18n.t('sandbox.mail.destroy_mail_subject', days: @current_interval)
      else
        subject = I18n.t('sandbox.mail.destroy_mail_subject_esm',  workspace: @workspace.name, days: @current_interval )
      end

      params = {subject: subject, link: @account.full_domain, to_email: to_emails, from_email: Freshservice::Support.email, type: Sandbox::Helper::EmailHelper::SB_EXPIRY_EMAIL, days_before_expiry: @current_interval}
      params[:workspace_name] = @workspace.name if @workspace.present?
      params[:bcc_email] = CreSandboxConfig['email'] if BaseRedis.sismember?(Redis::RedisKeys::FS_CRE_ACCOUNTS, @account.id)
      SandboxNotifier.send_with_sidekiq(
        :send_mail, params
      )
    end
  end
end
