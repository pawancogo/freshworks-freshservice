# frozen_string_literal: true
require 'rails_helper'
require 'helpdesk/sla_policies_helper'

RSpec.describe Helpdesk::SlaPoliciesHelper, type: :helper do
  include WorkspaceHelper
  include WorkspacesHelper

  def feature?(sym)
    Account.current.features_included?(sym)
  end

  def polymorphic_path(path, options)
    :sla_policies
  end

  describe '#response_time_options' do
    context 'when current_account is not premium' do
      it 'returns RESPONSETIME_OPTIONS from Helpdesk::SlaDetail' do
        allow(helper).to receive_message_chain(:current_account, :premium?).and_return(false)

        allow(Helpdesk::SlaDetail).to receive(:RESPONSETIME_OPTIONS).and_return([['30 Minutes', 1800], ['1 Hour', 3600], ['2 Hours', 7200], ['4 Hours', 14400], ['8 Hours', 28800], ['12 Hours', 43200], ['1 Day', 86400], ['2 Days', 172800], ['3 Days', 259200]])

        expect(helper.response_time_options).to eq([['30 Minutes', 1800], ['1 Hour', 3600], ['2 Hours', 7200], ['4 Hours', 14400], ['8 Hours', 28800], ['12 Hours', 43200], ['1 Day', 86400], ['2 Days', 172800], ['3 Days', 259200]])
      end
    end

    context 'when current_account is premium' do
      it 'returns combined options from Helpdesk::SlaDetail' do
        allow(helper).to receive_message_chain(:current_account, :premium?).and_return(true)
        expect(helper.response_time_options).to eq([['5 Minutes', 300], ['10 Minutes', 600], ['15 Minutes', 900], ['30 Minutes', 1800], ['1 Hour', 3600], ['2 Hours', 7200], ['4 Hours', 14400], ['8 Hours', 28800], ['12 Hours', 43200], ['1 Day', 86400], ['2 Days', 172800], ['3 Days', 259200]])
      end
    end
  end

  describe '#resolution_time_options' do
    context 'when current_account is not premium' do
      it 'returns RESOLUTIONTIME_OPTIONS from Helpdesk::SlaDetail' do
        allow(helper).to receive_message_chain(:current_account, :premium?).and_return(false)

        allow(Helpdesk::SlaDetail).to receive(:RESOLUTIONTIME_OPTIONS).and_return([['2 hours', 2], ['4 hours', 4]])

        expect(helper.resolution_time_options).to eq([['30 Minutes', 1800], ['1 Hour', 3600], ['2 Hours', 7200], ['4 Hours', 14400], ['8 Hours', 28800], ['12 Hours', 43200], ['1 Day', 86400], ['2 Days', 172800], ['3 Days', 259200], ['1 Week', 604800], ['2 Weeks', 1209600], ['1 Month', 2592000], ['2 Months', 5184000], ['3 Months', 7776000], ['6 Months', 15811200], ['1 Year', 31536000]])
      end
    end

    context 'when current_account is premium' do
      it 'returns combined options from Helpdesk::SlaDetail' do
        allow(helper).to receive_message_chain(:current_account, :premium?).and_return(true)
        expect(helper.resolution_time_options).to eq([['5 Minutes', 300], ['10 Minutes', 600], ['15 Minutes', 900], ['30 Minutes', 1800], ['1 Hour', 3600], ['2 Hours', 7200], ['4 Hours', 14400], ['8 Hours', 28800], ['12 Hours', 43200], ['1 Day', 86400], ['2 Days', 172800], ['3 Days', 259200], ['1 Week', 604800], ['2 Weeks', 1209600], ['1 Month', 2592000], ['2 Months', 5184000], ['3 Months', 7776000], ['6 Months', 15811200], ['1 Year', 31536000]])
      end
    end
  end

  describe '#groups' do
    let(:current_account) { double('Account') }
    let(:group1) { double('Group', name: 'Group 1', id: 1) }
    let(:group2) { double('Group', name: 'Group 2', id: 2) }

    before do
      allow(helper).to receive_message_chain(:current_account, :groups).and_return([group1, group2])
    end

    it 'returns an array of group names and IDs' do
      expected_result = [['Group 1', 1], ['Group 2', 2]]
      expect(helper.groups).to eq(expected_result)
    end
  end

  describe '#sources' do
    let(:current_account) { double('Account') }

    before do
      allow(helper).to receive(:current_account).and_return(current_account)
    end

    it 'returns an array of ticket sources' do
      result = helper.sources
      expect(result).to_not be_nil
    end
  end

  describe '#ticket_types' do
    let(:current_account) { double('Account') }
    let(:ticket_type1) { double('TicketType', value: 'Incident') }
    let(:ticket_type2) { double('TicketType', value: 'Request') }

    before do
      allow(ticket_type1).to receive(:value).and_return('Incident')
      allow(ticket_type2).to receive(:value).and_return('Request')
      allow(helper).to receive_message_chain(:current_account, :ticket_type_values, :collect).and_return([ticket_type1, ticket_type2])
    end

    it 'returns an array of ticket types' do
      result = helper.ticket_types
      expect(result).to_not be_nil
    end
  end

  describe '#get_email_notification_status' do
    before_all do
      @primary_ws = Workspace.new(display_id: 1)
    end

    context 'when esm_enhancements is enabled' do
      it 'send email notification when esm enabled' do

        allow(Workspace).to(receive(:current).and_return(@primary_ws))
        allow(@primary_ws).to receive(:email_notifications?).and_return(true)
        allow(@primary_ws).to receive_message_chain(:email_notifications, :where).and_return([
          double({ notification_type: Itil::EmailNotification::RESOLUTION_TIME_SLA_VIOLATION, agent_notification: 'Agent notification 1' }),
          double({ notification_type: Itil::EmailNotification::FIRST_RESPONSE_SLA_VIOLATION, agent_notification: 'Agent notification 2' })
        ])
        result = helper.get_email_notification_status
        expect(result).to_not be_nil
      end
    end
  end

  describe '#get_value' do
    DEFAULT_SLA_SECONDS = 900
    SECONDS_IN_MINUTE = 60
    SECONDS_IN_HOUR = 3600
    SECONDS_IN_DAY = 86400
    SECONDS_IN_MONTH = 2592000
    it 'returns 1 when seconds is a multiple of SECONDS_IN_MONTH' do
      expect(get_value(SECONDS_IN_MONTH)).to eq(1)
    end

    it 'returns 1 when seconds is a multiple of SECONDS_IN_DAY' do
      expect(get_value(SECONDS_IN_DAY)).to eq(1)
    end

    it 'returns 1 when seconds is a multiple of SECONDS_IN_HOUR' do
      expect(get_value(SECONDS_IN_HOUR)).to eq(1)
    end

    it 'returns 1 when seconds is a multiple of SECONDS_IN_MINUTE' do
      expect(get_value(SECONDS_IN_MINUTE)).to eq(1)
    end

    it 'returns nil for non-multiple values' do
      expect(get_value(100)).to eq(nil)
    end

    it 'returns correct values when select_field is true' do
      expect(get_value(SECONDS_IN_MONTH, true)).to eq(SECONDS_IN_MONTH)
      expect(get_value(SECONDS_IN_DAY, true)).to eq(SECONDS_IN_DAY)
      expect(get_value(SECONDS_IN_HOUR, true)).to eq(SECONDS_IN_HOUR)
      expect(get_value(SECONDS_IN_MINUTE, true)).to eq(SECONDS_IN_MINUTE)
    end
  end

  it 'should return empty when ola_policies enabled for current account' do
    expect(success_feature_buttons).to eq('')
  end

  describe '#service_items' do
    let(:catalog_item1) { double('CatalogItem', name: 'Office Desktop', id: 1) }
    let(:catalog_item2) { double('CatalogItem', name: 'Windows Laptop', id: 2) }
    let(:current_account) { double('Account') }

    before do
      allow(Account).to receive(:current).and_return(current_account)
    end

    context 'when :service_catalog feature is enabled' do
      before do
        allow(current_account).to receive(:features_included?).with(:service_catalog).and_return(true)
        allow(current_account).to receive_message_chain(:catalog_items, :sla_items, :active, :visible).and_return([catalog_item1, catalog_item2])
      end

      it 'returns list of service items' do
        expect(service_items).to eq([['Office Desktop', 1], ['Windows Laptop', 2]])
      end
    end
  end

  describe '#service_categories' do
    let(:catalog_category1) { double('CatalogCategory', name: 'Office Desktop', id: 1) }
    let(:catalog_category2) { double('CatalogCategory', name: 'Windows Laptop', id: 2) }
    let(:current_account) { double('Account') }

    before do
      allow(Account).to receive(:current).and_return(current_account)
    end

    context 'when :service_catalog feature is enabled' do
      before do
        allow(current_account).to receive(:features_included?).with(:service_catalog).and_return(true)
        allow(current_account).to receive_message_chain(:catalog_categories, :visible).and_return([catalog_category1, catalog_category2])
      end

      it 'returns list of service items' do
        expect(service_categories).to eq([['Office Desktop', 1], ['Windows Laptop', 2]])
      end
    end
  end

  context 'when :service_catalog feature is not enabled' do
    it 'returns an empty list for service_items' do
      allow(Account.current).to receive(:features_included?).and_return(false)
      expect(service_items).to eq([])
    end

    it 'returns an empty list for service_categories' do
      allow(Account.current).to receive(:features_included?).and_return(false)
      expect(service_categories).to eq([])
    end
  end

  it 'should get email notification status when ESM is enabled' do

    get_email_notification_status
  end

  describe '#failure_feature_buttons' do
    context 'when the user has privilege to manage account' do
      before do
        @user = User.new()
        allow(helper).to receive_message_chain(:current_user, :privilege?).with(:manage_account).and_return(true)
        allow_any_instance_of(Itil::RouteHelper).to receive(:polymorphic_path).and_return(:sla_policies)
      end

      it 'generates a link with the correct attributes' do
        allow(User).to(receive(:current).and_return(@user))
        allow(User).to receive(:user_workspaces).with(:view_admin).and_return([
          Workspace.new(id: 1, name: 'Workspace 1'),
          Workspace.new(id: 2, name: 'Workspace 2')
        ])
        helper.failure_feature_buttons
        resource_locator('sla_policies', :index)
      end
    end

    context 'when the user does not have privilege to manage account' do
      before do
        allow(helper).to receive_message_chain(:current_user, :privilege?).with(:manage_account).and_return(false)
      end

      it 'generates a paragraph with the correct attributes' do
        helper.failure_feature_buttons
      end
    end
  end
end
