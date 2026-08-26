# frozen_string_literal: true
require_relative '../../spec_helper'

describe ::Ticket::TicketDrop, type: :model do
  include TicketHelper
  include Catalog::ItemHelper

  setup :activate_authlogic
  before do
    @account.reload
    @account.make_current
    @category = create_service_category
  end

  let(:service_request) { create_service_request({ requester_id: @agent.id }) }

  def expect_formatted_date_in(service_item_fields, field_label)
    expect(service_item_fields).to be_a(String)
    expect(service_item_fields).to include(field_label)
    expect(service_item_fields).to match(%r{\d{2}/\d{2}/\d{4}|Mar.*2026|2026.*26|2026-03-26|:\d{2}\s*(AM|PM)| \d{2}:\d{2}})
  end

  def expect_formatted_date_in_raw_items(raw_items, field_label)
    expect(raw_items).to be_a(Array)
    expect(raw_items).not_to be_empty
    custom_fields = raw_items.first['custom_fields']
    expect(custom_fields).to be_a(Hash)
    expect(custom_fields).to have_key(field_label)
    expect(custom_fields[field_label].to_s).to match(%r{\d{2}/\d{2}/\d{4}|Mar.*2026|2026.*26|2026-03-26|:\d{2}\s*(AM|PM)| \d{2}:\d{2}})
  end

  before do
    allow_any_instance_of(Account).to receive(:features_included?).and_call_original
    allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
    allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end

  context 'fetch_service_item_fields (custom_date formula vs non-formula, date_only vs date_time)' do
    it 'case 1: custom_date with formula field (date only)' do
      catalog_item = create_service_item_with_custom_date_only_formula_field(@category.id)
      req_item = create_catalog_requested_item(service_request.id, catalog_item.id, 1)
      date_field = catalog_item.flat_fields.find(&:formula_field?)
      req_item.build_requested_item_additional_value_ext
      req_item.requested_item_additional_value_ext.formulas = { date_field.column_name => '2026-03-26' }
      req_item.requested_item_additional_value_ext.save!

      sr_drop = ::Ticket::TicketDrop.new(req_item.service_request)
      result = sr_drop.send(:fetch_service_item_fields, :agent_fields, ::Ticket::TicketDrop::SERVICE_FIELD_OPTIONS)
      expect_formatted_date_in(result, date_field.label)
    end

    it 'case 2: custom_date with time formula field' do
      catalog_item = create_service_item_with_custom_date_formula_field(@category.id)
      req_item = create_catalog_requested_item(service_request.id, catalog_item.id, 1)
      date_field = catalog_item.flat_fields.find(&:formula_field?)
      req_item.build_requested_item_additional_value_ext
      req_item.requested_item_additional_value_ext.formulas = { date_field.column_name => '2026-03-26T10:30:00+00:00' }
      req_item.requested_item_additional_value_ext.save!

      sr_drop = ::Ticket::TicketDrop.new(req_item.service_request)
      result = sr_drop.send(:fetch_service_item_fields, :agent_fields, ::Ticket::TicketDrop::SERVICE_FIELD_OPTIONS)
      expect_formatted_date_in(result, date_field.label)
    end

    it 'case 3: custom_date without formula field (date only)' do
      catalog_item = create_service_item_with_custom_date_only_field(@category.id)
      req_item = create_catalog_requested_item(service_request.id, catalog_item.id, 1)
      date_field = catalog_item.flat_fields.first
      req_item.requested_item_value_attributes = { date_field.name => '2026-03-26' }
      req_item.save!

      sr_drop = ::Ticket::TicketDrop.new(req_item.service_request)
      result = sr_drop.send(:fetch_service_item_fields, :agent_fields, ::Ticket::TicketDrop::SERVICE_FIELD_OPTIONS)
      expect_formatted_date_in(result, date_field.label)
    end

    it 'case 4: custom_date with time without formula field' do
      catalog_item = create_service_item_with_custom_date_time_field(@category.id)
      req_item = create_catalog_requested_item(service_request.id, catalog_item.id, 1)
      date_field = catalog_item.flat_fields.first
      req_item.requested_item_value_attributes = { date_field.name => '2026-03-26T10:30:00+00:00' }
      req_item.save!

      sr_drop = ::Ticket::TicketDrop.new(req_item.service_request)
      result = sr_drop.send(:fetch_service_item_fields, :agent_fields, ::Ticket::TicketDrop::SERVICE_FIELD_OPTIONS)
      expect_formatted_date_in(result, date_field.label)
    end
  end

  context 'raw_fetch_service_item_fields (custom_date in structured output)' do
    def drop_with_context(service_request_obj)
      drop = ::Ticket::TicketDrop.new(service_request_obj)
      # BaseDrop#context= calls context['current_portal'] and context.registers; provide both
      context_double = double('context', registers: { content_type: nil })
      allow(context_double).to receive(:[]).and_return(nil)
      drop.context = context_double
      drop
    end

    it 'case 1: custom_date formula (date only) appears in custom_fields hash' do
      catalog_item = create_service_item_with_custom_date_only_formula_field(@category.id)
      req_item = create_catalog_requested_item(service_request.id, catalog_item.id, 1)
      date_field = catalog_item.flat_fields.find(&:formula_field?)
      req_item.build_requested_item_additional_value_ext
      req_item.requested_item_additional_value_ext.formulas = { date_field.column_name => '2026-03-26' }
      req_item.requested_item_additional_value_ext.save!
      sr_drop = drop_with_context(req_item.service_request)
      result = sr_drop.send(:raw_fetch_service_item_fields, :agent_fields, ::Ticket::TicketDrop::SERVICE_FIELD_OPTIONS)
      items = result.is_a?(String) ? JSON.parse(result) : result
      expect_formatted_date_in_raw_items(Array(items), date_field.label)
    end

    it 'case 2: custom_date without formula (date_time) appears in custom_fields hash' do
      catalog_item = create_service_item_with_custom_date_time_field(@category.id)
      req_item = create_catalog_requested_item(service_request.id, catalog_item.id, 1)
      date_field = catalog_item.flat_fields.first
      req_item.requested_item_value_attributes = { date_field.name => '2026-03-26T10:30:00+00:00' }
      req_item.save!
      sr_drop = drop_with_context(req_item.service_request)
      result = sr_drop.send(:raw_fetch_service_item_fields, :agent_fields, ::Ticket::TicketDrop::SERVICE_FIELD_OPTIONS)
      items = result.is_a?(String) ? JSON.parse(result) : result
      expect_formatted_date_in_raw_items(Array(items), date_field.label)
    end
  end

  describe 'custom lookup placeholders email and id stripping logic' do
    let(:lookup_user) { @account.agents.first.user }

    before do
      Workspace.primary_workspace&.make_current
    end

    context 'when lookup field alias is email' do
      let!(:email_lookup_field) { create_ticket_lookup_field(field_alias: 'email') }

      let(:ticket_with_email_lookup) do
        create_ticket(custom_field: { email_lookup_field.name => lookup_user.id })
      end

      it 'resolves lf_email_id to the stored user id' do
        ticket = ticket_with_email_lookup.reload
        drop = described_class.new(ticket)
        expect(drop.before_method('lf_email_id')).to eq(lookup_user.id)
      end

      it 'resolves lf_email_email to the selected user email' do
        ticket = ticket_with_email_lookup.reload
        drop = described_class.new(ticket)
        expect(drop.before_method('lf_email_email')).to eq(drop.send(:escape_liquid_attribute, lookup_user.email))
      end
    end

    context 'when lookup field alias ends with _id' do
      let!(:user_id_lookup_field) { create_ticket_lookup_field(field_alias: 'user_id') }

      let(:ticket_with_user_id_lookup) do
        create_ticket(custom_field: { user_id_lookup_field.name => lookup_user.id })
      end

      it 'resolves lf_user_id_id using lf_user_id_<account_id> (only trailing placeholder _id is stripped)' do
        ticket = ticket_with_user_id_lookup.reload
        drop = described_class.new(ticket)
        expect(drop.before_method('lf_user_id_id')).to eq(lookup_user.id)
      end
    end
  end
end
