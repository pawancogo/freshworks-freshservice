# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../document_generator_helper'

RSpec.describe DocumentGenerator::Ticket::CommonMethods, type: :unit do
  include DocumentGeneratorHelper
  include Catalog::ItemHelper
  include ::TicketHelper
  include UsersHelper

  let(:account) { @account }

  let(:ticket_class) do
    Class.new do
      include DocumentGenerator::Ticket::CommonMethods
    end
  end

  let(:ticket) { ticket_class.new }

  let(:requester) { add_new_user(account, { name: 'John Smith', email: 'john@company.com' }) }
  let(:requested_for) { add_new_user(account, { name: 'Sarah Johnson', email: 'sarah@company.com' }) }
  let(:service_request) do
    sr = create_service_request({ requester_id: requester.id, requested_for_id: requested_for.id })
    sr.subject = 'Document request'
    sr.save!
    sr
  end

  let(:helper_instance) do
    Class.new do
      include DocumentGenerator::Ticket::CommonMethods
      attr_accessor :service_request
    end.new.tap { |o| o.service_request = service_request }
  end

  before do
    account.make_current
  end

  describe 'catalog_item_data_field_translation' do
    it 'if the custom field is not a custom_date type then it should return the custom_fields_hash unchanged' do
      text_field = instance_double('ServiceFormField', name: 'cf_test_text_field', field_type: 'text')
      item = instance_double('Catalog::Item', fields: [text_field])
      requested_item = instance_double('Catalog::RequestedItem', item: item)
      allow(requested_item).to receive(:custom_fields_hash).with(context: :document).and_return({ 'cf_test_text_field' => 'x' })

      expect(ticket.catalog_item_data_field_translation(requested_item)).to eq({ 'cf_test_text_field' => 'x' })
    end

    it 'if the custom field is a custom_date type then it should return the custom_fields_hash with the date formatted' do
      date_field = instance_double('ServiceFormField', name: 'cf_my_date_field', field_type: 'custom_date')

      item = instance_double('Catalog::Item', fields: [date_field])
      requested_item = instance_double('Catalog::RequestedItem', item: item)
      day_val = Date.new(2026, 5, 13).strftime('%a, %b %-d, %Y')
      allow(requested_item).to receive(:custom_fields_hash).with(context: :document).and_return({ 'cf_my_date_field' => day_val })
      expected = ticket.formated_date(Time.zone.parse(day_val), { format: :short_day_with_week, include_year: true })

      expect(ticket.catalog_item_data_field_translation(requested_item)).to eq({ 'cf_my_date_field' => expected })
    end

    it 'formats multiple custom_date fields independently' do
      date_only_field = instance_double('ServiceFormField', name: 'cf_date_only', field_type: 'custom_date')
      datetime_field = instance_double('ServiceFormField', name: 'cf_both_datetime', field_type: 'custom_date')
      item = instance_double('Catalog::Item', fields: [date_only_field, datetime_field])
      requested_item = instance_double('Catalog::RequestedItem', item: item)
      day_val = Date.new(2026, 5, 13).strftime('%a, %b %-d, %Y')
      time_val = Time.zone.parse('2026-05-13 10:00:00')
      allow(requested_item).to receive(:custom_fields_hash).with(context: :document).and_return({ 'cf_date_only' => day_val, 'cf_both_datetime' => time_val })
      expected_day = ticket.formated_date(Time.zone.parse(day_val), { format: :short_day_with_week, include_year: true })
      expected_time = ticket.formated_date(time_val, { format: :short_day_with_time, include_year: true })

      expect(ticket.catalog_item_data_field_translation(requested_item)).to eq(
        { 'cf_date_only' => expected_day, 'cf_both_datetime' => expected_time }
      )
    end
  end

  describe '#default_requester_email_content' do
    it 'uses Account full_url when multiple portals ITSM is disabled' do
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
      expect(::Email::PortalResolver).not_to receive(:resolve)

      body = helper_instance.send(:default_requester_email_content)

      expect(body).to include(Account.current.full_url)
      expect(body).to include(service_request.display_id.to_s)
    end

    it 'uses resolved portal full_url when multiple portals ITSM is enabled and resolver returns a portal' do
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      resolved = instance_double(Portal, full_url: 'https://resolved-portal.example.test')
      expect(::Email::PortalResolver).to receive(:resolve).with(
        resolution_type: :requester,
        recipient: service_request.requester,
        workspace: service_request.workspace,
        source_portal: service_request.try(:portal)
      ).and_return(resolved)

      body = helper_instance.send(:default_requester_email_content)

      expect(body).to include('https://resolved-portal.example.test')
    end

    it 'falls back to Account full_url when resolver returns nil' do
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(::Email::PortalResolver).to receive(:resolve).and_return(nil)

      body = helper_instance.send(:default_requester_email_content)

      expect(body).to include(Account.current.full_url)
    end

    it 'falls back to Account full_url when resolved portal has no full_url' do
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(::Email::PortalResolver).to receive(:resolve).and_return(instance_double(Portal, full_url: nil))

      body = helper_instance.send(:default_requester_email_content)

      expect(body).to include(Account.current.full_url)
    end
  end
end
