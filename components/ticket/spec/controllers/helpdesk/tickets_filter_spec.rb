# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Helpdesk::TicketsController do
  include TicketHelper
  include GroupHelper
  include Wf::FilterFunctionalTestsHelper
  include Import::CustomField

  setup :activate_authlogic

  before_all do
    @account.ticket_fields_with_nested_fields.custom_fields.each &:destroy
  end

  before do
    @account.reload
    @test_ticket = create_ticket({status: 2}, create_group(@account, {name: 'Tickets'}))
    @group = @account.groups.first
    3.times { prep_a_ticket }
    log_in(@agent)
    allow_any_instance_of(Account).to receive(:urgency_impact_present?).and_return(true)
  end

  it 'should test all filter test cases' do
    @account.features.major_incident.destroy
    @account.features.reload
    get :filter_options
    filters = assigns(:show_options)
    Wf::TestCase.new(filters).working
  end

  describe 'major incident filter' do
    context 'with major incident feature' do
      it 'will list major incidents default filter view' do
        @account.features.major_incident.destroy
        @account.features.reload
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(EmailDelivery, anything)
          @account.features.major_incident.create
        end
        get :filter_options
        filters = assigns(:show_options)
        ticket_type_filter = filters.each.detect { |f| f[:name] == 'ticket_type' }
        # ticket_type_filter = {is_in: :dropdown, condition: :ticket_type, name: 'ticket_type', container: :dropdown, operator: :is_in,
        #   options: [%w[Incident Incident], ['Service Request', 'Service Request']], value: '', f_type: :default, ff_name: 'default', label: 'ticket_type'}
        expect(ticket_type_filter[:options].flatten.include?(TicketConstants::MAJOR_INCIDENT)).to be_truthy
        Wf::TestCase.new(filters).working
      ensure
        @account.features.major_incident.destroy
      end
    end
  end
end
