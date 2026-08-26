# frozen_string_literal: true

module Freddy
  class CopilotLicenseUsageReportMailer < ApplicationMailer
    include EmailHelper
    include Freddy::CopilotConstants
    include Redis::OthersRedis

    helper_method :metrics, :license_info, :top_agents, :kudos_message, :kudos_emoji

    def send_report(args = {})
      @account = args[:account]
      @to_emails = args[:to_emails]
      @account.make_current
      set_email_config(@account.primary_email_config)

      language = @account.main_portal_from_cache.language || I18n.default_locale

      I18n.with_locale(language) do
        mail(email_headers.except(:template_name)) do |format|
          format.html do
            Premailer.new(
              render(template: "freddy/copilot_license_usage_report_mailer/#{determine_template_name}"),
              with_html_string: true,
              input_encoding: 'UTF-8'
            ).to_inline_css
          end
        end
      end
    end

    private

    # Memoized helper methods for lazy loading (exposed to templates via helper_method)
    def metrics
      @metrics ||= parse_metrics_from_redis(load_metrics_from_redis)
    end

    def license_info
      @license_info ||= build_license_info
    end

    def top_agents
      @top_agents ||= fetch_top_agents_with_avatars
    end

    def kudos_message
      @kudos_message ||= determine_kudos_message
    end

    def kudos_emoji
      @kudos_emoji ||= determine_kudos_emoji
    end

    def email_headers
      {
        to: @to_emails,
        from: @account.default_friendly_email,
        subject: email_subject,
        sent_on: Time.zone.now,
        'Auto-Submitted': 'auto-generated',
        'X-Auto-Response-Suppress': 'DR, RN, OOF, AutoReply',
        template_name: determine_template_name
      }.merge(make_header('Copilot License Usage Report', @account.id, TRANSACTION))
    end

    def determine_template_name
      Freddy::CopilotMetricHelper.low_metrics?(account: @account, metrics: metrics) ? 'license_usage_report_low_metrics' : 'license_usage_report'
    end

    def determine_kudos_message
      time_saved_hours = metrics[:time_saved_hours].to_f
      return I18n.t('copilot_report_best_team') if time_saved_hours >= BEST_TEAM_HOURS_THRESHOLD
      return I18n.t('copilot_report_kudos_team') if time_saved_hours > KUDOS_TEAM_HOURS_THRESHOLD

      nil
    end

    def determine_kudos_emoji
      time_saved_hours = metrics[:time_saved_hours].to_f
      return '👑' if time_saved_hours >= BEST_TEAM_HOURS_THRESHOLD
      return '🎉' if time_saved_hours > KUDOS_TEAM_HOURS_THRESHOLD

      nil
    end

    def load_metrics_from_redis
      stats_key = Redis::RedisKeys::COPILOT_METRIC_CALCULATION_STATS % { account_id: @account.id }
      BaseRedis.get_full_hash(stats_key) || {}
    end

    def parse_metrics_from_redis(stats)
      {
        total_assisted_tickets:           stats.fetch('total_assisted_tickets', 0).to_i,
        time_saved_hours:                 stats.fetch('time_saved_hours', 0.0).to_f,
        total_assisted_tickets_formatted: stats.fetch('total_assisted_tickets_formatted', '0'),
        time_saved_hours_formatted:       stats.fetch('time_saved_hours_formatted', '0'),
        month:                            stats.fetch('month') { Time.current.strftime('%Y-%m') }
      }
    end

    def build_license_info
      assigned = @account.used_co_pilot_count
      total = @account.co_pilot_lic_count
      available = @account.available_co_pilot_count

      {
        assigned: assigned,
        total: total,
        available: available,
        available_display: available.to_s
      }
    end

    def fetch_top_agents_with_avatars
      non_copilot_agent_ids = @account.agents.where(occasional: false).where.not(user_id: @account.copilot_enabled_users).ids
      return [] if non_copilot_agent_ids.empty?

      resolved_counts = calculate_resolved_tickets_by_agent(non_copilot_agent_ids)
      top_agent_ids = resolved_counts.sort_by { |_id, count| -count }.map(&:first).first(TOP_AGENTS_LIMIT)
      return [] if top_agent_ids.empty?

      build_agent_data_with_avatars(top_agent_ids, resolved_counts)
    end

    def calculate_resolved_tickets_by_agent(agent_ids)
      period_end = Time.current.end_of_day
      period_start = METRICS_PERIOD_DAYS.days.ago.beginning_of_day

      agent_ids.index_with(0).merge(
        @account.tickets
                .joins(:ticket_states)
                .where(responder_id: agent_ids, status: Ticket::TicketField::TicketStatus::RESOLVED_STATUSES)
                .where(helpdesk_ticket_states: { resolved_at: period_start..period_end })
                .group(:responder_id)
                .count
      )
    end

    def build_agent_data_with_avatars(agent_ids, resolved_counts)
      agents = @account.agents.where(id: agent_ids)
      agents.filter_map { |agent| build_agent_hash(agent, resolved_counts) }
    end

    def build_agent_hash(agent, resolved_counts)
      {
        id: agent.id,
        name: agent.name,
        avatar_url: resolve_avatar_url_for_email(agent.avatar_url),
        resolved_count: resolved_counts[agent.id]
      }
    end

    # Resolves freshid API URL to signed CDN URL. Returns nil for default avatars (SVG).
    def resolve_avatar_url_for_email(avatar_url)
      return nil if avatar_url.blank? || !@account.freshid_org_v2_enabled?

      headers = { 'Authorization' => "Bearer #{freshid_client_token}" }
      response = HTTParty.get(avatar_url, headers: headers, follow_redirects: false)
      cdn_url = response.headers['location'] if response.code == 302
      cdn_url unless default_freshid_cdn_avatar?(cdn_url)
    rescue StandardError => e
      Rails.logger.error("Error resolving avatar URL for account #{@account.id}: #{e.message}")
      nil
    end

    # Default freshid CDN avatars are SVG (e.g., .../default/light/G.svg), unsupported by email clients.
    def default_freshid_cdn_avatar?(cdn_url)
      cdn_url.blank? || cdn_url.include?('/default/') || cdn_url.match?(/\.svg(\?|$)/i)
    end

    def freshid_client_token
      org_domain = @account.organisation_domain
      redis_key = ::Redis::RedisKeys::FRESHID_V2_ORG_CLIENT_CREDS_TOKEN_KEY % { organisation_domain: org_domain }
      cached_token = get_others_redis_key(redis_key)
      return cached_token if cached_token.present?

      ::Freshid::V2::Auth.refresh_client_access_token(org_domain)&.credentials&.access_token
    end

    def email_subject
      if license_info[:available].zero?
        I18n.t('copilot_report_subject_zero_licenses')
      else
        I18n.t('copilot_report_subject_with_licenses',
             licenseCount: license_info[:available],
             licenseWord: 'license'.pluralize(license_info[:available]))
      end
    end
  end
end
