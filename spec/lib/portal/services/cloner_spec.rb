# frozen_string_literal: true
require 'spec_helper'

LOGIN_TYPE_ALL = Portal::LoginConfig.login_types.key(Portal::LoginConfig::LOGIN_TYPES.fetch(:all))
LOGIN_TYPE_SPECIFIC = Portal::LoginConfig.login_types.key(Portal::LoginConfig::LOGIN_TYPES.fetch(:specific))

LOGIN_CONFIG_LEAF_VIP_USER = { 'name' => 'vip_user', 'operator' => 'not_selected', 'value' => nil }.freeze
LOGIN_CONFIG_LEAF_HELPDESK_AGENT = { 'name' => 'helpdesk_agent', 'operator' => 'is', 'value' => 'false' }.freeze
LOGIN_CONFIGS_SAMPLE = {
  'all' => [LOGIN_CONFIG_LEAF_VIP_USER, LOGIN_CONFIG_LEAF_HELPDESK_AGENT]
}.freeze
LOGIN_CONFIGS_EMPTY = {}.freeze

RSpec.describe Portal::Services::Cloner, type: :unit do
  include WorkspaceTestHelper

  def login_config_double(login_configs:, login_type: LOGIN_TYPE_SPECIFIC, login_type_specific: true, present: true)
    double(
      'LoginConfig',
      present?: present,
      login_type_specific?: login_type_specific,
      login_type: login_type,
      login_configs: login_configs
    )
  end

  let(:account) { Account.current }
  let(:cloned_instance) do
    double('ClonedPortal',
      save: true).tap do |d|
        allow(d).to receive(:name=)
        allow(d).to receive(:main_portal=)
        allow(d).to receive(:portal_url=)
        allow(d).to receive(:ssl_enabled=)
        allow(d).to receive(:workspaces=)
        allow(d).to receive(:logo_attributes=)
        allow(d).to receive(:fav_icon_attributes=)
        allow(d).to receive(:account_id).and_return(7001)
        allow(d).to receive(:build_login_config)
      end
  end
  let(:workspaces_assoc) do
    double('Workspaces').tap do |ws|
      allow(ws).to receive(:pluck).with(:display_id).and_return([1, 2])
    end
  end
  let(:original_portal) do
    double('Portal',
      name: 'Original Portal',
      dup: cloned_instance,
      workspaces: workspaces_assoc,
      logo: nil,
      fav_icon: nil)
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Portal::PortalUrl::Generator).to receive(:new).and_return(double(call: 'clone-url.example.com'))
    allow(original_portal).to receive(:login_config).and_return(nil)
  end

  describe '#call' do
    it 'returns cloned portal and assigns name and url' do
      cloner = described_class.new(original_portal)
      result = cloner.call

      expect(result).to eq(cloned_instance)
      expect(cloned_instance).to have_received(:name=).with('Clone of Original Portal')
      expect(cloned_instance).to have_received(:portal_url=).with('clone-url.example.com')
      expect(cloned_instance).to have_received(:ssl_enabled=).with(true)
    end

    it 'assigns workspaces from original when save succeeds' do
      cloner = described_class.new(original_portal)
      cloner.call

      expect(cloned_instance).to have_received(:workspaces=).with([1, 2])
    end

    it 'does not assign workspaces when original has none (guard on blank workspace ids)' do
      allow(workspaces_assoc).to receive(:pluck).with(:display_id).and_return([])

      described_class.new(original_portal).call

      expect(cloned_instance).not_to have_received(:workspaces=)
    end

    it 'clones login_config, logo, and fav_icon as new assignable payloads with distinct storage paths (not source .content)' do
      login_config = login_config_double(login_configs: LOGIN_CONFIGS_SAMPLE)
      allow(original_portal).to receive(:login_config).and_return(login_config)

      expect(cloned_instance).to receive(:build_login_config) do |args|
        expect(args[:account_id]).to eq(7001)
        expect(args[:login_type]).to eq(LOGIN_TYPE_SPECIFIC)
        expect(args[:login_configs]).to eq(LOGIN_CONFIGS_SAMPLE)
        expect(args[:login_configs]).not_to be(LOGIN_CONFIGS_SAMPLE)
      end

      logo_content = double('LogoPaperclipContent')
      fav_content = double('FavPaperclipContent')
      allow(logo_content).to receive(:present?).and_return(true)
      allow(fav_content).to receive(:present?).and_return(true)

      logo_att = double('LogoAttachment', content: logo_content, content_file_name: 'logo.png', id: 1)
      fav_att = double('FavAttachment', content: fav_content, content_file_name: 'fav.ico', id: 2)
      allow(original_portal).to receive(:logo).and_return(logo_att)
      allow(original_portal).to receive(:fav_icon).and_return(fav_att)

      logo_adapter = double('LogoStringioAdapter')
      fav_adapter = double('FavStringioAdapter')
      allow(logo_adapter).to receive(:original_filename=)
      allow(fav_adapter).to receive(:original_filename=)
      allow(logo_adapter).to receive(:path).and_return('/tmp/portal_clone/101/logo/original.png')
      allow(fav_adapter).to receive(:path).and_return('/tmp/portal_clone/101/fav_icon/original.ico')

      logo_io = double('LogoIOAdapter', read: 'logo-bytes')
      fav_io = double('FavIOAdapter', read: 'fav-bytes')
      registry = double('Registry')
      allow(registry).to receive(:for).with(logo_content).and_return(logo_io)
      allow(registry).to receive(:for).with(fav_content).and_return(fav_io)
      allow(Paperclip).to receive(:io_adapters).and_return(registry)
      allow(Paperclip::StringioAdapter).to receive(:new).and_return(logo_adapter, fav_adapter)

      assigned_icons = {}
      allow(cloned_instance).to receive(:logo_attributes=) { |attrs| assigned_icons[:logo] = attrs[:content] }
      allow(cloned_instance).to receive(:fav_icon_attributes=) { |attrs| assigned_icons[:fav] = attrs[:content] }

      described_class.new(original_portal).call

      expect(assigned_icons[:logo]).to eq(logo_adapter)
      expect(assigned_icons[:fav]).to eq(fav_adapter)
      expect(assigned_icons[:logo]).not_to eq(assigned_icons[:fav])
      expect(assigned_icons[:logo]).not_to eq(logo_content)
      expect(assigned_icons[:fav]).not_to eq(fav_content)
      expect(assigned_icons[:logo].path).not_to eq(assigned_icons[:fav].path)
      expect(registry).to have_received(:for).with(logo_content).once
      expect(registry).to have_received(:for).with(fav_content).once
    end

    it 'wraps Paperclip read bytes in BINARY StringIO before StringioAdapter' do
      logo_content = double('LogoPaperclipContent')
      allow(logo_content).to receive(:present?).and_return(true)

      logo_att = double('LogoAttachment', content: logo_content, content_file_name: 'logo.png', id: 1)
      allow(original_portal).to receive(:logo).and_return(logo_att)
      allow(original_portal).to receive(:fav_icon).and_return(nil)

      logo_adapter = double('PaperclipAssign')
      allow(logo_adapter).to receive(:original_filename=)
      utf8_bytes = +"café"
      io_adapter = double('IOAdapter', read: utf8_bytes)
      registry = double('Registry')
      allow(registry).to receive(:for).with(logo_content).and_return(io_adapter)
      allow(Paperclip).to receive(:io_adapters).and_return(registry)
      allow(Paperclip::StringioAdapter).to receive(:new).and_return(logo_adapter)

      expect(StringIO).to receive(:new).and_wrap_original do |method, str, *rest|
        expect(str.encoding).to eq(Encoding::BINARY)
        method.call(str, *rest)
      end

      described_class.new(original_portal).call

      expect(cloned_instance).to have_received(:logo_attributes=).with(content: logo_adapter)
      expect(cloned_instance).not_to have_received(:fav_icon_attributes=)
    end

    it 'logs and skips assignment when Paperclip read fails' do
      logo_content = double('LogoPaperclipContent')
      allow(logo_content).to receive(:present?).and_return(true)

      logo_att = double('LogoAttachment', content: logo_content, content_file_name: 'logo.png', id: 99)
      allow(original_portal).to receive(:logo).and_return(logo_att)
      allow(original_portal).to receive(:fav_icon).and_return(nil)

      io_adapter = double('IOAdapter')
      allow(io_adapter).to receive(:read).and_raise(StandardError.new('read failed'))
      registry = double('Registry')
      allow(registry).to receive(:for).with(logo_content).and_return(io_adapter)
      allow(Paperclip).to receive(:io_adapters).and_return(registry)

      expect(Rails.logger).to receive(:error).with(
        /Portal::Services::Cloner#logo: failed to build assignable content from attachment: read failed/
      )

      described_class.new(original_portal).call

      expect(cloned_instance).not_to have_received(:logo_attributes=)
    end

    it 'logs and skips assignment when StringioAdapter creation fails' do
      logo_content = double('LogoPaperclipContent')
      allow(logo_content).to receive(:present?).and_return(true)

      logo_att = double('LogoAttachment', content: logo_content, content_file_name: 'logo.png', id: 101)
      allow(original_portal).to receive(:logo).and_return(logo_att)
      allow(original_portal).to receive(:fav_icon).and_return(nil)

      io_adapter = double('IOAdapter', read: 'bytes')
      registry = double('Registry')
      allow(registry).to receive(:for).with(logo_content).and_return(io_adapter)
      allow(Paperclip).to receive(:io_adapters).and_return(registry)
      allow(Paperclip::StringioAdapter).to receive(:new).and_raise(StandardError.new('adapter init failed'))

      expect(Rails.logger).to receive(:error).with(
        /Portal::Services::Cloner#logo: failed to build assignable content from attachment: adapter init failed/
      )

      described_class.new(original_portal).call

      expect(cloned_instance).not_to have_received(:logo_attributes=)
    end

    it 'returns early from assign_cloned_icon when attachment content is blank' do
      blank_content = double('BlankContent', blank?: true)
      att = double('Attachment', content: blank_content, id: 3)

      cloner = described_class.new(original_portal)
      cloner.send(:assign_cloned_icon, :logo, att)

      expect(cloned_instance).not_to have_received(:logo_attributes=)
    end

    it 'returns early from assign_cloned_icon when source_attachment is nil' do
      cloner = described_class.new(original_portal)
      cloner.send(:assign_cloned_icon, :logo, nil)

      expect(cloned_instance).not_to have_received(:logo_attributes=)
    end

    it 'does not build login_config when original login_config is not present' do
      login_config = login_config_double(login_configs: nil, present: false)
      allow(original_portal).to receive(:login_config).and_return(login_config)

      expect(cloned_instance).not_to receive(:build_login_config)

      described_class.new(original_portal).call
    end

    it 'passes nil login_configs when original has none' do
      login_config = login_config_double(login_configs: nil)
      allow(original_portal).to receive(:login_config).and_return(login_config)

      expect(cloned_instance).to receive(:build_login_config).with(
        account_id: 7001,
        login_type: LOGIN_TYPE_SPECIFIC,
        login_configs: nil
      )

      described_class.new(original_portal).call
    end

    it 'does not build login_config when present but not login-type-specific' do
      login_config = login_config_double(
        login_configs: LOGIN_CONFIGS_EMPTY,
        login_type: LOGIN_TYPE_ALL,
        login_type_specific: false
      )
      allow(original_portal).to receive(:login_config).and_return(login_config)

      expect(cloned_instance).not_to receive(:build_login_config)

      described_class.new(original_portal).call
    end

    it 'calls handle_cloned_portal_save when cloned_portal.save is true' do
      cloner = described_class.new(original_portal)
      expect(cloner).to receive(:handle_cloned_portal_save).once
      cloner.call
    end

    it 'does not call handle_cloned_portal_save when cloned_portal.save is false' do
      allow(cloned_instance).to receive(:save).and_return(false)
      cloner = described_class.new(original_portal)
      expect(cloner).not_to receive(:handle_cloned_portal_save)
      cloner.call
    end
  end
end
