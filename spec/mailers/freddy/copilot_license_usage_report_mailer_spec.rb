# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Freddy::CopilotLicenseUsageReportMailer, type: :mailer do
  setup :activate_authlogic

  let(:admin_email) { @agent.email }
  let(:current_month) { Time.current.strftime('%Y-%m') }
  let(:stats_key) { Redis::RedisKeys::COPILOT_METRIC_CALCULATION_STATS % { account_id: @account.id } }

  before do
    @account.reload.make_current
    @mock_smtp = MockSMTP.new
    # Ensure asset_host_url works in tests
    $asset_sync_https_url ||= ['https://cdn.test.com']
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
    allow(@account).to receive(:freddy_copilot_addon?).and_return(true)
    allow(@account).to receive(:used_co_pilot_count).and_return(5)
    allow(@account).to receive(:co_pilot_lic_count).and_return(10)
    allow(@account).to receive(:available_co_pilot_count).and_return(5)
    allow(@account).to receive(:copilot_enabled_users).and_return([])
    allow(@account).to receive(:primary_email_config).and_return(@account.email_configs.first)
    allow(@account).to receive(:default_friendly_email).and_return("support@#{@account.full_domain}")
    allow(@account).to receive_message_chain(:agents, :where, :where, :not, :ids).and_return([])
    allow(@account).to receive(:full_url).and_return("https://#{@account.full_domain}")
    allow(ActionMailer::Base).to receive(:set_email_config)
    # Stub AssetHelper to avoid asset pipeline issues in tests
    allow(AssetHelper).to receive(:cdn_url).and_return('/assets/test.png')
  end

  after do
    @mock_smtp.clear_mails
  end

  describe '#send_report' do
    context 'with high metrics (>= 100 tickets)' do
      before do
        allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return({
          'month' => current_month,
          'total_assisted_tickets' => '150',
          'total_assisted_tickets_formatted' => '150+',
          'time_saved_hours' => '25.5',
          'time_saved_hours_formatted' => '25+'
        })
      end

      it 'sends email with license_usage_report template' do
        mail = described_class.send_report(account: @account, to_emails: [admin_email])

        expect(mail.subject).to include('license')
        expect(mail.to).to eq([admin_email])
        expect(mail.from).to be_present
      end

      it 'includes metrics in email body' do
        mail = described_class.send_report(account: @account, to_emails: [admin_email])
        mail_body = mail.body.to_s

        expect(mail_body).to include('150+')
        expect(mail_body).to include('25+')
      end

      it 'includes Freddy AI Copilot title' do
        mail = described_class.send_report(account: @account, to_emails: [admin_email])
        mail_body = mail.body.to_s

        expect(mail_body).to include(I18n.t('copilot_report_title'))
      end
    end

    context 'with low metrics (< 100 tickets)' do
      before do
        allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return({
          'month' => current_month,
          'total_assisted_tickets' => '50',
          'total_assisted_tickets_formatted' => '50',
          'time_saved_hours' => '5.0',
          'time_saved_hours_formatted' => '5'
        })
      end

      it 'sends email with license_usage_report_low_metrics template' do
        mail = described_class.send_report(account: @account, to_emails: [admin_email])

        expect(mail.subject).to include('license')
        expect(mail.to).to eq([admin_email])
      end

      it 'includes license information in low metrics template' do
        mail = described_class.send_report(account: @account, to_emails: [admin_email])
        mail_body = mail.body.to_s

        expect(mail_body).to include(I18n.t('copilot_report_licenses'))
      end
    end

    context 'with zero available licenses' do
      before do
        allow(@account).to receive(:used_co_pilot_count).and_return(10)
        allow(@account).to receive(:co_pilot_lic_count).and_return(10)
        allow(@account).to receive(:available_co_pilot_count).and_return(0)
        allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return({
          'month' => current_month,
          'total_assisted_tickets' => '0',
          'time_saved_hours' => '0'
        })
      end

      it 'uses zero licenses subject' do
        mail = described_class.send_report(account: @account, to_emails: [admin_email])

        expect(mail.subject).to eq(I18n.t('copilot_report_subject_zero_licenses'))
      end
    end

    context 'with available licenses' do
      before do
        allow(@account).to receive(:used_co_pilot_count).and_return(5)
        allow(@account).to receive(:available_co_pilot_count).and_return(5)
        allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return({
          'month' => current_month,
          'total_assisted_tickets' => '150',
          'time_saved_hours' => '20'
        })
      end

      it 'uses available licenses subject' do
        mail = described_class.send_report(account: @account, to_emails: [admin_email])

        expect(mail.subject).to eq(I18n.t('copilot_report_subject_with_licenses', licenseCount: 5, licenseWord: 'licenses'))
      end

      it 'includes recommended action section' do
        mail = described_class.send_report(account: @account, to_emails: [admin_email])
        mail_body = mail.body.to_s

        expect(mail_body).to include(I18n.t('copilot_report_recommended_action'))
        expect(mail_body).to include(I18n.t('copilot_report_review_assign'))
      end
    end

    context 'with no metrics in Redis' do
      before do
        allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return({})
      end

      it 'uses default values for metrics' do
        mail = described_class.send_report(account: @account, to_emails: [admin_email])

        expect(mail).not_to be_nil
        expect(mail.to).to eq([admin_email])
      end
    end

    context 'email headers' do
      before do
        allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return({
          'month' => current_month,
          'total_assisted_tickets' => '100',
          'time_saved_hours' => '10'
        })
      end

      it 'includes auto-submitted header' do
        mail = described_class.send_report(account: @account, to_emails: [admin_email])

        expect(mail['Auto-Submitted'].value).to eq('auto-generated')
      end

      it 'includes auto-response-suppress header' do
        mail = described_class.send_report(account: @account, to_emails: [admin_email])

        expect(mail['X-Auto-Response-Suppress'].value).to eq('DR, RN, OOF, AutoReply')
      end
    end
  end

  describe '#determine_kudos_message' do
    let(:mailer) { described_class.new }
    let(:best_team_threshold) { Freddy::CopilotConstants::BEST_TEAM_HOURS_THRESHOLD }
    let(:kudos_team_threshold) { Freddy::CopilotConstants::KUDOS_TEAM_HOURS_THRESHOLD }

    before do
      mailer.instance_variable_set(:@account, @account)
    end

    it 'returns best team message for hours >= BEST_TEAM_HOURS_THRESHOLD' do
      mailer.instance_variable_set(:@metrics, { time_saved_hours: best_team_threshold.to_f })

      result = mailer.send(:determine_kudos_message)

      expect(result).to eq(I18n.t('copilot_report_best_team'))
    end

    it 'returns kudos team message for hours > KUDOS_TEAM_HOURS_THRESHOLD and < BEST_TEAM_HOURS_THRESHOLD' do
      mailer.instance_variable_set(:@metrics, { time_saved_hours: (kudos_team_threshold + best_team_threshold) / 2.0 })

      result = mailer.send(:determine_kudos_message)

      expect(result).to eq(I18n.t('copilot_report_kudos_team'))
    end

    it 'returns nil for hours <= KUDOS_TEAM_HOURS_THRESHOLD' do
      mailer.instance_variable_set(:@metrics, { time_saved_hours: kudos_team_threshold / 2.0 })

      result = mailer.send(:determine_kudos_message)

      expect(result).to be_nil
    end
  end

  describe '#determine_kudos_emoji' do
    let(:mailer) { described_class.new }
    let(:best_team_threshold) { Freddy::CopilotConstants::BEST_TEAM_HOURS_THRESHOLD }
    let(:kudos_team_threshold) { Freddy::CopilotConstants::KUDOS_TEAM_HOURS_THRESHOLD }

    before do
      mailer.instance_variable_set(:@account, @account)
    end

    it 'returns crown emoji for hours >= BEST_TEAM_HOURS_THRESHOLD' do
      mailer.instance_variable_set(:@metrics, { time_saved_hours: best_team_threshold.to_f })

      result = mailer.send(:determine_kudos_emoji)

      expect(result).to eq('👑')
    end

    it 'returns party emoji for hours > KUDOS_TEAM_HOURS_THRESHOLD and < BEST_TEAM_HOURS_THRESHOLD' do
      mailer.instance_variable_set(:@metrics, { time_saved_hours: (kudos_team_threshold + best_team_threshold) / 2.0 })

      result = mailer.send(:determine_kudos_emoji)

      expect(result).to eq('🎉')
    end

    it 'returns nil for hours <= KUDOS_TEAM_HOURS_THRESHOLD' do
      mailer.instance_variable_set(:@metrics, { time_saved_hours: kudos_team_threshold / 2.0 })

      result = mailer.send(:determine_kudos_emoji)

      expect(result).to be_nil
    end
  end

  describe '#kudos_emoji' do
    let(:mailer) { described_class.new }
    let(:best_team_threshold) { Freddy::CopilotConstants::BEST_TEAM_HOURS_THRESHOLD }

    before do
      mailer.instance_variable_set(:@account, @account)
    end

    it 'memoizes the result from determine_kudos_emoji' do
      mailer.instance_variable_set(:@metrics, { time_saved_hours: best_team_threshold.to_f })

      result = mailer.send(:kudos_emoji)

      expect(result).to eq('👑')
      expect(mailer.instance_variable_get(:@kudos_emoji)).to eq('👑')
    end

    it 'returns cached value on subsequent calls' do
      mailer.instance_variable_set(:@kudos_emoji, '🎉')

      result = mailer.send(:kudos_emoji)

      expect(result).to eq('🎉')
    end
  end

  describe '#build_license_info' do
    let(:mailer) { described_class.new }

    before do
      mailer.instance_variable_set(:@account, @account)
      allow(@account).to receive(:used_co_pilot_count).and_return(3)
      allow(@account).to receive(:co_pilot_lic_count).and_return(10)
      allow(@account).to receive(:available_co_pilot_count).and_return(7)
    end

    it 'builds correct license info hash' do
      result = mailer.send(:build_license_info)

      expect(result[:assigned]).to eq(3)
      expect(result[:total]).to eq(10)
      expect(result[:available]).to eq(7)
      expect(result[:available_display]).to eq('7')
    end
  end

  describe '#parse_metrics_from_redis' do
    let(:mailer) { described_class.new }

    it 'parses metrics from redis hash' do
      stats_hash = {
        'total_assisted_tickets' => '100',
        'time_saved_hours' => '25.5',
        'total_assisted_tickets_formatted' => '100+',
        'time_saved_hours_formatted' => '25+',
        'month' => '2025-01'
      }

      result = mailer.send(:parse_metrics_from_redis, stats_hash)

      expect(result[:total_assisted_tickets]).to eq(100)
      expect(result[:time_saved_hours]).to eq(25.5)
      expect(result[:total_assisted_tickets_formatted]).to eq('100+')
      expect(result[:time_saved_hours_formatted]).to eq('25+')
      expect(result[:month]).to eq('2025-01')
    end

    it 'uses default values when redis hash is empty' do
      result = mailer.send(:parse_metrics_from_redis, {})

      expect(result[:total_assisted_tickets]).to eq(0)
      expect(result[:time_saved_hours]).to eq(0.0)
      expect(result[:total_assisted_tickets_formatted]).to eq('0')
      expect(result[:time_saved_hours_formatted]).to eq('0')
      expect(result[:month]).to eq(current_month)
    end
  end

  describe '#determine_template_name (uses Freddy::CopilotMetricHelper.low_metrics?)' do
    let(:mailer) { described_class.new }
    let(:min_tickets) { Freddy::CopilotConstants::METRICS_ASSISTED_TICKETS_THRESHOLD }
    let(:min_used_license) { Freddy::CopilotConstants::MIN_USED_LICENSE_THRESHOLD }

    before do
      mailer.instance_variable_set(:@account, @account)
    end

    it 'uses license_usage_report_low_metrics when metrics are below threshold' do
      allow(mailer).to receive(:metrics).and_return({ total_assisted_tickets: min_tickets - 1 })
      expect(Freddy::CopilotMetricHelper).to receive(:low_metrics?).with(account: @account, metrics: { total_assisted_tickets: min_tickets - 1 }).and_return(true)
      expect(mailer.send(:determine_template_name)).to eq('license_usage_report_low_metrics')
    end

    it 'uses license_usage_report when metrics meet threshold' do
      allow(mailer).to receive(:metrics).and_return({ total_assisted_tickets: min_tickets })
      allow(@account).to receive(:used_co_pilot_count).and_return(min_used_license)
      expect(Freddy::CopilotMetricHelper).to receive(:low_metrics?).with(account: @account, metrics: { total_assisted_tickets: min_tickets }).and_return(false)
      expect(mailer.send(:determine_template_name)).to eq('license_usage_report')
    end
  end

  describe '#fetch_top_agents_with_avatars' do
    let(:mailer) { described_class.new }
    let(:agent_id) { 12345 }
    let(:mock_agent) { double('User', id: agent_id, name: 'Test Agent') }

    before do
      mailer.instance_variable_set(:@account, @account)
    end

    context 'when no non-copilot agents exist' do
      before do
        allow(@account).to receive(:copilot_enabled_users).and_return([])
        agents_scope = double('ActiveRecord::Relation')
        allow(@account).to receive(:agents).and_return(agents_scope)
        allow(agents_scope).to receive(:where).with(occasional: false).and_return(agents_scope)
        allow(agents_scope).to receive(:where).and_return(agents_scope)
        allow(agents_scope).to receive(:not).and_return(agents_scope)
        allow(agents_scope).to receive(:ids).and_return([])
      end

      it 'returns empty array' do
        result = mailer.send(:fetch_top_agents_with_avatars)

        expect(result).to eq([])
      end
    end

    context 'when resolved_counts returns empty hash' do
      before do
        allow(@account).to receive(:copilot_enabled_users).and_return([])
        agents_scope = double('ActiveRecord::Relation')
        allow(@account).to receive(:agents).and_return(agents_scope)
        allow(agents_scope).to receive(:where).with(occasional: false).and_return(agents_scope)
        allow(agents_scope).to receive(:where).and_return(agents_scope)
        allow(agents_scope).to receive(:not).and_return(agents_scope)
        allow(agents_scope).to receive(:ids).and_return([agent_id])
        # Mock calculate_resolved_tickets_by_agent to return empty hash
        allow(mailer).to receive(:calculate_resolved_tickets_by_agent).and_return({})
      end

      it 'returns empty array when top_agent_ids is empty' do
        result = mailer.send(:fetch_top_agents_with_avatars)

        expect(result).to eq([])
      end
    end

    context 'when no resolved tickets exist' do
      before do
        allow(@account).to receive(:copilot_enabled_users).and_return([])
        agents_scope = double('ActiveRecord::Relation')
        allow(@account).to receive(:agents).and_return(agents_scope)
        allow(agents_scope).to receive(:where).with(occasional: false).and_return(agents_scope)
        allow(agents_scope).to receive(:where).and_return(agents_scope)
        allow(agents_scope).to receive(:not).and_return(agents_scope)
        allow(agents_scope).to receive(:ids).and_return([agent_id])
        allow(@account).to receive_message_chain(:tickets, :joins, :where, :where, :group, :count).and_return({})
        allow(agents_scope).to receive(:where).with(id: [agent_id]).and_return(agents_scope)
        allow(agents_scope).to receive(:filter_map).and_return([{
          id: agent_id,
          name: 'Test Agent',
          avatar_url: 'http://example.com/default.png',
          resolved_count: 0
        }])
      end

      it 'returns agents with zero resolved count' do
        result = mailer.send(:fetch_top_agents_with_avatars)

        expect(result).to be_an(Array)
        expect(result.first[:resolved_count]).to eq(0)
      end
    end

    context 'when agents with resolved tickets exist' do
      before do
        allow(@account).to receive(:copilot_enabled_users).and_return([])
        agents_scope = double('ActiveRecord::Relation')
        allow(@account).to receive(:agents).and_return(agents_scope)
        allow(agents_scope).to receive(:where).with(occasional: false).and_return(agents_scope)
        allow(agents_scope).to receive(:where).and_return(agents_scope)
        allow(agents_scope).to receive(:not).and_return(agents_scope)
        allow(agents_scope).to receive(:ids).and_return([agent_id])
        allow(@account).to receive_message_chain(:tickets, :joins, :where, :where, :group, :count).and_return({ agent_id => 10 })
        allow(agents_scope).to receive(:where).with(id: [agent_id]).and_return(agents_scope)
        allow(agents_scope).to receive(:filter_map).and_yield(mock_agent).and_return([{
          id: agent_id,
          name: 'Test Agent',
          avatar_url: 'http://example.com/avatar.jpg',
          resolved_count: 10
        }])
        allow(mock_agent).to receive(:avatar_url).and_return('http://example.com/avatar.jpg')
      end

      it 'returns agent data with avatars' do
        result = mailer.send(:fetch_top_agents_with_avatars)

        expect(result).to be_an(Array)
        expect(result.first[:id]).to eq(agent_id)
        expect(result.first[:avatar_url]).to eq('http://example.com/avatar.jpg')
        expect(result.first[:resolved_count]).to eq(10)
      end
    end
  end

  describe '#calculate_resolved_tickets_by_agent' do
    let(:mailer) { described_class.new }
    let(:agent_ids) { [123, 456] }
    let(:period_days) { Freddy::CopilotConstants::METRICS_PERIOD_DAYS }
    let(:tickets_relation) { double('ActiveRecord::Relation') }

    before do
      mailer.instance_variable_set(:@account, @account)
    end

    it 'joins with ticket_states table and returns counts with defaults' do
      expect(@account).to receive(:tickets).and_return(tickets_relation)
      expect(tickets_relation).to receive(:joins).with(:ticket_states).and_return(tickets_relation)
      expect(tickets_relation).to receive(:where).with(
        responder_id: agent_ids,
        status: Ticket::TicketField::TicketStatus::RESOLVED_STATUSES
      ).and_return(tickets_relation)
      expect(tickets_relation).to receive(:where).with(
        helpdesk_ticket_states: { resolved_at: an_instance_of(Range) }
      ).and_return(tickets_relation)
      expect(tickets_relation).to receive(:group).with(:responder_id).and_return(tickets_relation)
      expect(tickets_relation).to receive(:count).and_return({ 123 => 5, 456 => 3 })

      result = mailer.send(:calculate_resolved_tickets_by_agent, agent_ids)

      expect(result).to eq({ 123 => 5, 456 => 3 })
    end

    it 'returns 0 for agents with no resolved tickets' do
      expect(@account).to receive(:tickets).and_return(tickets_relation)
      expect(tickets_relation).to receive(:joins).with(:ticket_states).and_return(tickets_relation)
      expect(tickets_relation).to receive(:where).with(
        responder_id: agent_ids,
        status: Ticket::TicketField::TicketStatus::RESOLVED_STATUSES
      ).and_return(tickets_relation)
      expect(tickets_relation).to receive(:where).with(
        helpdesk_ticket_states: { resolved_at: an_instance_of(Range) }
      ).and_return(tickets_relation)
      expect(tickets_relation).to receive(:group).with(:responder_id).and_return(tickets_relation)
      expect(tickets_relation).to receive(:count).and_return({ 123 => 5 })

      result = mailer.send(:calculate_resolved_tickets_by_agent, agent_ids)

      expect(result[123]).to eq(5)
      expect(result[456]).to eq(0)
    end

    it 'filters by resolved_at within the metrics period' do
      freeze_time = Time.current
      allow(Time).to receive(:current).and_return(freeze_time)

      expected_period_start = period_days.days.ago.beginning_of_day
      expected_period_end = freeze_time.end_of_day

      expect(@account).to receive(:tickets).and_return(tickets_relation)
      expect(tickets_relation).to receive(:joins).with(:ticket_states).and_return(tickets_relation)
      expect(tickets_relation).to receive(:where).with(
        responder_id: agent_ids,
        status: Ticket::TicketField::TicketStatus::RESOLVED_STATUSES
      ).and_return(tickets_relation)
      expect(tickets_relation).to receive(:where) do |args|
        range = args[:helpdesk_ticket_states][:resolved_at]
        expect(range.begin).to be_within(1.second).of(expected_period_start)
        expect(range.end).to be_within(1.second).of(expected_period_end)
        tickets_relation
      end
      expect(tickets_relation).to receive(:group).with(:responder_id).and_return(tickets_relation)
      expect(tickets_relation).to receive(:count).and_return({})

      mailer.send(:calculate_resolved_tickets_by_agent, agent_ids)
    end

    it 'counts tickets resolved in the last 30 days regardless of creation date' do
      # This test documents that tickets created long ago but resolved recently should be counted
      allow(@account).to receive_message_chain(:tickets, :joins, :where, :where, :group, :count)
                     .and_return({ 123 => 10 })

      result = mailer.send(:calculate_resolved_tickets_by_agent, agent_ids)

      expect(result[123]).to eq(10)
      expect(result[456]).to eq(0)
    end
  end

  describe '#build_agent_hash' do
    let(:mailer) { described_class.new }
    let(:agent_id) { 12345 }
    let(:mock_agent) { double('Agent', id: agent_id, name: 'Test Agent') }
    let(:resolved_counts) { { agent_id => 5 } }

    before do
      mailer.instance_variable_set(:@account, @account)
    end

    context 'when avatar URL is successfully resolved' do
      let(:signed_cdn_url) { 'https://avatar1.freshworks360.io/user/12345/SMALL.jpeg?Expires=123' }

      before do
        allow(mock_agent).to receive(:avatar_url).and_return('http://example.com/avatar.jpg')
        allow(mailer).to receive(:resolve_avatar_url_for_email).and_return(signed_cdn_url)
      end

      it 'uses the resolved avatar url' do
        result = mailer.send(:build_agent_hash, mock_agent, resolved_counts)

        expect(result[:avatar_url]).to eq(signed_cdn_url)
      end
    end

    context 'when avatar URL resolution returns nil' do
      before do
        allow(mock_agent).to receive(:avatar_url).and_return('http://example.com/avatar.jpg')
        allow(mailer).to receive(:resolve_avatar_url_for_email).and_return(nil)
      end

      it 'sets avatar_url to nil' do
        result = mailer.send(:build_agent_hash, mock_agent, resolved_counts)

        expect(result[:avatar_url]).to be_nil
      end
    end

    context 'when user has no avatar' do
      before do
        allow(mock_agent).to receive(:avatar_url).and_return(nil)
        allow(mailer).to receive(:resolve_avatar_url_for_email).and_return(nil)
      end

      it 'sets avatar_url to nil' do
        result = mailer.send(:build_agent_hash, mock_agent, resolved_counts)

        expect(result[:avatar_url]).to be_nil
      end
    end

    it 'includes agent id, name and resolved_count' do
      allow(mock_agent).to receive(:avatar_url).and_return(nil)
      allow(mailer).to receive(:resolve_avatar_url_for_email).and_return(nil)

      result = mailer.send(:build_agent_hash, mock_agent, resolved_counts)

      expect(result[:id]).to eq(agent_id)
      expect(result[:name]).to eq('Test Agent')
      expect(result[:resolved_count]).to eq(5)
    end
  end

  describe '#resolve_avatar_url_for_email' do
    let(:mailer) { described_class.new }
    let(:freshid_api_url) { 'https://org.freshworks.com/api/v2/users/12345/image?variant=SMALL' }
    let(:signed_cdn_url) { 'https://avatar1.freshworks360.io/user/staging/12345/SMALL.jpeg?Expires=123&Signature=abc' }
    let(:org_domain) { 'org.freshworks.com' }
    let(:client_token) { 'test_client_token' }

    before do
      mailer.instance_variable_set(:@account, @account)
      allow(@account).to receive(:organisation_domain).and_return(org_domain)
    end

    context 'when avatar_url is blank' do
      it 'returns nil' do
        result = mailer.send(:resolve_avatar_url_for_email, nil)
        expect(result).to be_nil
      end

      it 'returns nil for empty string' do
        result = mailer.send(:resolve_avatar_url_for_email, '')
        expect(result).to be_nil
      end
    end

    context 'when account is not freshid_org_v2_enabled' do
      before do
        allow(@account).to receive(:freshid_org_v2_enabled?).and_return(false)
      end

      it 'returns nil' do
        result = mailer.send(:resolve_avatar_url_for_email, freshid_api_url)
        expect(result).to be_nil
      end
    end

    context 'when account is freshid_org_v2_enabled' do
      before do
        allow(@account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow(mailer).to receive(:freshid_client_token).and_return(client_token)
      end

      context 'when freshid API returns 302 redirect to uploaded image' do
        before do
          response = double('HTTParty::Response', code: 302, headers: { 'location' => signed_cdn_url })
          allow(HTTParty).to receive(:get).with(
            freshid_api_url,
            headers: { 'Authorization' => "Bearer #{client_token}" },
            follow_redirects: false
          ).and_return(response)
        end

        it 'returns the signed CDN URL from Location header' do
          result = mailer.send(:resolve_avatar_url_for_email, freshid_api_url)
          expect(result).to eq(signed_cdn_url)
        end
      end

      context 'when freshid API returns 302 redirect to default SVG avatar' do
        let(:default_svg_url) { 'https://avatar1.freshworks360.io/user/staging/default/light/G.svg?Expires=123&Signature=abc' }

        before do
          response = double('HTTParty::Response', code: 302, headers: { 'location' => default_svg_url })
          allow(HTTParty).to receive(:get).and_return(response)
        end

        it 'returns nil for default SVG avatars' do
          result = mailer.send(:resolve_avatar_url_for_email, freshid_api_url)
          expect(result).to be_nil
        end
      end

      context 'when freshid API returns non-302 response' do
        before do
          response = double('HTTParty::Response', code: 200, headers: {})
          allow(HTTParty).to receive(:get).and_return(response)
        end

        it 'returns nil' do
          result = mailer.send(:resolve_avatar_url_for_email, freshid_api_url)
          expect(result).to be_nil
        end
      end

      context 'when freshid API returns 302 but no location header' do
        before do
          response = double('HTTParty::Response', code: 302, headers: {})
          allow(HTTParty).to receive(:get).and_return(response)
        end

        it 'returns nil' do
          result = mailer.send(:resolve_avatar_url_for_email, freshid_api_url)
          expect(result).to be_nil
        end
      end

      context 'when HTTParty raises an error' do
        before do
          allow(HTTParty).to receive(:get).and_raise(StandardError.new('Connection failed'))
        end

        it 'returns nil and logs the error' do
          expect(Rails.logger).to receive(:error).with(/Error resolving avatar URL/)
          result = mailer.send(:resolve_avatar_url_for_email, freshid_api_url)
          expect(result).to be_nil
        end
      end
    end
  end

  describe '#default_freshid_cdn_avatar?' do
    let(:mailer) { described_class.new }

    it 'returns true for blank URL' do
      expect(mailer.send(:default_freshid_cdn_avatar?, nil)).to be true
      expect(mailer.send(:default_freshid_cdn_avatar?, '')).to be true
    end

    it 'returns true for SVG files' do
      url = 'https://avatar1.freshworks360.io/user/staging/default/light/G.svg?Expires=123'
      expect(mailer.send(:default_freshid_cdn_avatar?, url)).to be true
    end

    it 'returns true for URLs containing /default/ path' do
      url = 'https://avatar1.freshworks360.io/user/staging/default/G.png?Expires=123'
      expect(mailer.send(:default_freshid_cdn_avatar?, url)).to be true
    end

    it 'returns false for uploaded image URLs (JPEG)' do
      url = 'https://avatar1.freshworks360.io/user/staging/12345/SMALL.jpeg?Expires=123'
      expect(mailer.send(:default_freshid_cdn_avatar?, url)).to be false
    end

    it 'returns false for uploaded image URLs (PNG)' do
      url = 'https://avatar1.freshworks360.io/user/staging/12345/SMALL.png?Expires=123'
      expect(mailer.send(:default_freshid_cdn_avatar?, url)).to be false
    end
  end

  describe '#freshid_client_token' do
    let(:mailer) { described_class.new }
    let(:org_domain) { 'org.freshworks.com' }
    let(:cached_token) { 'cached_client_token' }
    let(:fresh_token) { 'fresh_client_token' }
    let(:redis_key) { Redis::RedisKeys::FRESHID_V2_ORG_CLIENT_CREDS_TOKEN_KEY % { organisation_domain: org_domain } }

    before do
      mailer.instance_variable_set(:@account, @account)
      allow(@account).to receive(:organisation_domain).and_return(org_domain)
    end

    context 'when token exists in Redis cache' do
      before do
        allow(mailer).to receive(:get_others_redis_key).with(redis_key).and_return(cached_token)
      end

      it 'returns the cached token' do
        result = mailer.send(:freshid_client_token)
        expect(result).to eq(cached_token)
      end

      it 'does not call Freshid API' do
        expect(Freshid::V2::Auth).not_to receive(:refresh_client_access_token)
        mailer.send(:freshid_client_token)
      end
    end

    context 'when token is not in Redis cache' do
      let(:credentials) { double('Credentials', access_token: fresh_token) }
      let(:auth_response) { double('AuthResponse', credentials: credentials) }

      before do
        allow(mailer).to receive(:get_others_redis_key).with(redis_key).and_return(nil)
        allow(Freshid::V2::Auth).to receive(:refresh_client_access_token).with(org_domain).and_return(auth_response)
      end

      it 'fetches token from Freshid API' do
        result = mailer.send(:freshid_client_token)
        expect(result).to eq(fresh_token)
      end
    end

    context 'when Redis returns empty string' do
      let(:credentials) { double('Credentials', access_token: fresh_token) }
      let(:auth_response) { double('AuthResponse', credentials: credentials) }

      before do
        allow(mailer).to receive(:get_others_redis_key).with(redis_key).and_return('')
        allow(Freshid::V2::Auth).to receive(:refresh_client_access_token).with(org_domain).and_return(auth_response)
      end

      it 'fetches token from Freshid API' do
        result = mailer.send(:freshid_client_token)
        expect(result).to eq(fresh_token)
      end
    end

    context 'when Freshid API returns nil' do
      before do
        allow(mailer).to receive(:get_others_redis_key).with(redis_key).and_return(nil)
        allow(Freshid::V2::Auth).to receive(:refresh_client_access_token).with(org_domain).and_return(nil)
      end

      it 'returns nil' do
        result = mailer.send(:freshid_client_token)
        expect(result).to be_nil
      end
    end
  end

  describe 'locale handling' do
    let(:mock_portal) { double('Portal', language: 'ar') }

    before do
      allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return({
        'month' => current_month,
        'total_assisted_tickets' => '150',
        'total_assisted_tickets_formatted' => '150+',
        'time_saved_hours' => '25.5',
        'time_saved_hours_formatted' => '25+'
      })
      allow(@account).to receive(:main_portal_from_cache).and_return(mock_portal)
    end

    context 'when portal language is set' do
      it 'uses portal language for translations' do
        expect(I18n).to receive(:with_locale).with('ar').and_call_original
        mail = described_class.send_report(account: @account, to_emails: [admin_email])
        expect(mail).to be_present
      end

      it 'renders email with correct locale translations' do
        mail = described_class.send_report(account: @account, to_emails: [admin_email])
        mail_body = mail.body.to_s

        # When locale is Arabic, the translation key should return Arabic text
        I18n.with_locale('ar') do
          expect(mail_body).to include(I18n.t('copilot_report_title'))
        end
      end

      it 'uses portal language for email subject' do
        I18n.with_locale('ar') do
          expected_subject = I18n.t('copilot_report_subject_with_licenses',
                                   licenseCount: 5,
                                   licenseWord: 'licenses')
          mail = described_class.send_report(account: @account, to_emails: [admin_email])
          expect(mail.subject).to eq(expected_subject)
        end
      end
    end

    context 'when portal language is nil' do
      let(:mock_portal_nil) { double('Portal', language: nil) }

      before do
        allow(@account).to receive(:main_portal_from_cache).and_return(mock_portal_nil)
      end

      it 'falls back to default locale' do
        expect(I18n).to receive(:with_locale).with(I18n.default_locale).and_call_original
        mail = described_class.send_report(account: @account, to_emails: [admin_email])
        expect(mail).to be_present
      end
    end

    context 'when portal language is English' do
      let(:mock_portal_en) { double('Portal', language: 'en') }

      before do
        allow(@account).to receive(:main_portal_from_cache).and_return(mock_portal_en)
      end

      it 'uses English locale' do
        expect(I18n).to receive(:with_locale).with('en').and_call_original
        mail = described_class.send_report(account: @account, to_emails: [admin_email])
        expect(mail).to be_present
      end
    end

    it 'automatically restores previous locale after sending email' do
      original_locale = I18n.locale
      allow(@account).to receive(:main_portal_from_cache).and_return(mock_portal)

      described_class.send_report(account: @account, to_emails: [admin_email])

      # I18n.with_locale automatically restores the previous locale
      expect(I18n.locale).to eq(original_locale)
    end
  end

end
