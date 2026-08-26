# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ConversationHelperMethods, type: :unit do
  # Minimal Liquid drop that mirrors how TicketDrop#url uses the registers
  # populated by PlaceholderMethods.fetch('resolve_template_metadata', ...).
  # Lets the spec assert that the resolved host AND protocol flow through to
  # the rendered ticket URL.
  ticket_drop_class = Class.new(Liquid::Drop) do
    attr_reader :subject

    def initialize(subject)
      super()
      @subject = subject
    end

    def url
      host = @context&.registers&.dig(:recipient_host) || 'fallback.example.com'
      protocol = @context&.registers&.dig(:host_protocol) || 'http'
      "#{protocol}://#{host}/helpdesk/tickets/1"
    end
  end

  let(:host_class) do
    Class.new do
      include ConversationHelperMethods
    end
  end
  let(:helper) { host_class.new }
  let(:requester) { instance_double('User') }
  let(:portal) { double('Portal', host: 'tenant.example.com') }
  let(:workspace) { double('Workspace', email_notifications: workspace_notifications) }
  let(:workspace_notifications) { double('Notifications') }
  let(:email_notification) { double('EmailNotification') }
  let(:ticket_drop) { ticket_drop_class.new('Test Subject') }
  let(:ticket) do
    double('Ticket',
           workspace: workspace,
           requester: requester,
           source_portal: portal,
           subject: 'Test Subject',
           to_liquid: ticket_drop)
  end

  before do
    # Return a fresh, non-frozen string each call because parsed_reply_template
    # mutates the template via `gsub!`.
    allow(email_notification).to receive(:get_reply_template) {
      +'Hello {{ticket.subject}} - URL: {{ticket.url}}'
    }
    allow(workspace_notifications).to receive(:find_by)
      .with(notification_type: EmailNotification::DEFAULT_REPLY_TEMPLATE)
      .and_return(email_notification)
  end

  describe '#parsed_reply_template' do
    before do
      # service_desk_name is invoked by Liquid render via service_desk_name_source;
      # stub it generically to avoid coupling to Account.current internals.
      allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch)
        .with('service_desk_name', any_args).and_return('Service Desk')
    end

    it 'renders the ticket URL with the resolved host and protocol when multiple_portals_itsm_enabled? is true' do
      account = double('Account', multiple_portals_itsm_enabled?: true)
      allow(Account).to receive(:current).and_return(account)

      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
        'resolve_template_metadata',
        requester,
        hash_including(
          resolution_type: :requester,
          requester: requester,
          workspace: workspace,
          source_portal: portal
        )
      ).and_return(registers: { recipient_host: 'p.example.com', host_protocol: 'https' })

      result = helper.parsed_reply_template(ticket, '')
      expect(result).to include('Hello Test Subject')
      expect(result).to match(%r{URL: https:\/\/p\.example\.com\/helpdesk\/tickets\/1})
    end

    it 'uses preloaded template metadata without calling resolve_template_metadata again' do
      account = double('Account', multiple_portals_itsm_enabled?: true)
      allow(Account).to receive(:current).and_return(account)

      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with('resolve_template_metadata', anything, anything)

      preloaded = { registers: { recipient_host: 'preloaded.example.com', host_protocol: 'https' } }
      result = helper.parsed_reply_template(ticket, '', false, preloaded)
      expect(result).to include('Hello Test Subject')
      expect(result).to match(%r{URL: https:\/\/preloaded\.example\.com\/helpdesk\/tickets\/1})
    end

    it 'renders the fallback URL host and protocol when multiple_portals_itsm_enabled? is false' do
      account = double('Account', multiple_portals_itsm_enabled?: false)
      allow(Account).to receive(:current).and_return(account)

      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with('resolve_template_metadata', anything, anything)

      result = helper.parsed_reply_template(ticket, '')
      expect(result).to include('Hello Test Subject')
      expect(result).to match(%r{URL: http:\/\/fallback\.example\.com\/helpdesk\/tickets\/1})
    end

    it 'ignores a fourth template_metadata argument when multiple_portals_itsm_enabled? is false' do
      account = double('Account', multiple_portals_itsm_enabled?: false)
      allow(Account).to receive(:current).and_return(account)

      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with('resolve_template_metadata', anything, anything)

      ignored_if_flag_off = { registers: { recipient_host: 'ignored.example.com', host_protocol: 'https' } }
      result = helper.parsed_reply_template(ticket, '', false, ignored_if_flag_off)
      expect(result).to include('Hello Test Subject')
      expect(result).to match(%r{URL: http:\/\/fallback\.example\.com\/helpdesk\/tickets\/1})
    end

    it 'renders the fallback URL host and protocol when Account.current is nil' do
      allow(Account).to receive(:current).and_return(nil)

      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with('resolve_template_metadata', anything, anything)

      result = helper.parsed_reply_template(ticket, '')
      expect(result).to include('Hello Test Subject')
      expect(result).to match(%r{URL: http:\/\/fallback\.example\.com\/helpdesk\/tickets\/1})
    end
  end
end
