# frozen_string_literal: true

require 'integration_spec_helper'

# End-to-end document generation: custom date/time field placeholder resolution.
# Lives under document_generator/spec/workers (not spec/integration) to avoid IntegrationSpec/MandateHelperAndType.
#
# Slow-spec strategy: call document_template_properties (same placeholder resolution path as
# AutoGenerationWorker#handle_document_generation) instead of running the full worker (PDF + fulfillment).
# Fulfillment is covered in auto_generation_worker_spec.rb.
RSpec.describe 'Document generation with custom field date and time placeholders', type: :worker do
  include IntegrationTestHelpers
  include ::Catalog::ItemHelper
  include ::AttachmentHelper
  include ::DocumentGeneratorHelper
  include DateTimeFormatter

  let(:category) { create_service_category }
  let(:visibility) { ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] }

  describe 'catalog service item → custom date/time placeholder resolution' do
    before do
      @account = make_account_current
      @primary_ws = Workspace.primary_workspace
      @primary_ws.make_current
      TimeZone.set_time_zone
      enable_feature(:rte_fields)
      Account.current.enable_support_v2
      allow(CloudAdapter::Cdn).to receive(:cdn_enabled?).and_return(false)
      allow_any_instance_of(Paperclip::Attachment).to receive(:save).and_return(true)
    end

    after do
      make_account_current
      disable_feature(:rte_fields)
      Account.current.disable_support_v2
    end

    # Same resolution path as AutoGenerationWorker#handle_document_generation (before PDF generation).
    def capture_doc_template_props(requested_item)
      worker = DocumentGenerator::Ticket::AutoGenerationWorker.new
      worker.document_template_properties(requested_item, requested_item.service_request)[:doc_template_props]
    end

    def strip_field_suffix(field)
      rindex = field.name&.rindex(/_\d+\z/)
      rindex ? field.name[0...rindex] : field.name
    end

    def document_generator
      @document_generator ||= Object.new.extend(DocumentGenerator::Ticket::CommonMethods)
    end

    def expected_custom_field_placeholder_in_current_zone(requested_item, field)
      requested_item.reload
      document_generator.catalog_item_data_field_translation(requested_item)[strip_field_suffix(field)]
    end

    def expected_custom_field_placeholder(requested_item, field)
      TimeZone.set_time_zone
      expected_custom_field_placeholder_in_current_zone(requested_item, field)
    end

    def assign_requested_item_field_value(requested_item, field, value)
      requested_item.requested_item_value_attributes = { field.name => value }
      requested_item.save!
      requested_item.reload
    end

    def assign_requested_item_field_values(requested_item, field_values)
      attrs = field_values.each_with_object({}) { |(field, value), hash| hash[field.name] = value }
      requested_item.requested_item_value_attributes = attrs
      requested_item.save!
      requested_item.reload
    end

    def build_active_document_template(placeholders)
      build_doc_template(
        workspace_id: @primary_ws.display_id,
        state: :active,
        attachment: true,
        configs: { placeholders: Array(placeholders) }
      )
    end

    def custom_date_time_field(label:, date_only: false)
      field_attrs = { type: :custom_date_time, label: label, required: false }
      field_attrs[:date_only] = true if date_only
      get_field(field_attrs)
    end

    def apply_placeholder_mappings(catalog_item, placeholder_mappings)
      catalog_item.configs = catalog_item.configs.merge(placeholder_mappings: placeholder_mappings)
      catalog_item.doc_template = catalog_item.configs[:placeholder_mappings]
      catalog_item.save!
    end

    def custom_field_placeholder_mapping(token, field)
      { token => ["{{custom_field.#{strip_field_suffix(field)}}}", false] }
    end

    def setup_custom_date_placeholder_catalog(placeholder_token:, field_label:, date_only: false)
      timestamp = Time.now.to_i
      document_template = build_active_document_template(placeholder_token)
      date_field = custom_date_time_field(label: "#{field_label} #{timestamp}", date_only: date_only)
      catalog_item = build_document_catalog_item(
        document_template: document_template,
        placeholder_mappings: {},
        fields: [date_field]
      )
      date_obj = catalog_item.flat_fields.find { |f| f.field_type == 'custom_date' }
      apply_placeholder_mappings(
        catalog_item,
        custom_field_placeholder_mapping(placeholder_token, date_obj)
      )
      [catalog_item, date_obj, placeholder_token]
    end

    def setup_date_and_datetime_placeholder_catalog(date_only_token:, datetime_token:)
      timestamp = Time.now.to_i
      document_template = build_active_document_template([date_only_token, datetime_token])
      date_only_field = custom_date_time_field(label: "Date Only #{timestamp}", date_only: true)
      datetime_field = custom_date_time_field(label: "Date Time #{timestamp}")
      catalog_item = build_document_catalog_item(
        document_template: document_template,
        placeholder_mappings: {},
        fields: [date_only_field, datetime_field]
      )
      date_only_obj = catalog_item.flat_fields.find { |f| f.field_type == 'custom_date' && f.date_only? }
      datetime_obj = catalog_item.flat_fields.find { |f| f.field_type == 'custom_date' && !f.date_only? }
      apply_placeholder_mappings(
        catalog_item,
        custom_field_placeholder_mapping(date_only_token, date_only_obj).merge(
          custom_field_placeholder_mapping(datetime_token, datetime_obj)
        )
      )
      [catalog_item, date_only_obj, datetime_obj, date_only_token, datetime_token]
    end

    def build_document_catalog_item(document_template:, placeholder_mappings:, fields:)
      catalog_item = create_service_item(
        category.id,
        visibility: visibility,
        workspace_id: @primary_ws.display_id,
        item_type: Catalog::ItemConstants::ITEM_TYPE[:document]
      )
      catalog_item.fields = fields
      catalog_item.save!
      catalog_item.reload

      catalog_item.configs = {
        auto_gen_document: true,
        fulfillment: 'document',
        subject: 'Document for {{requested_for}}',
        placeholder_mappings: placeholder_mappings
      }
      catalog_item.template_id = document_template.id
      catalog_item.doc_template = placeholder_mappings
      catalog_item.save!

      catalog_item
    end

    def create_requested_item_for_catalog(catalog_item)
      service_request = create_service_request
      create_catalog_requested_item(service_request.id, catalog_item.id, 1)
    end

    def ensure_requested_item_value_record(requested_item)
      return requested_item if requested_item.requested_item_value.present?

      requested_item.build_requested_item_value
      requested_item.requested_item_value.requested_item_id = requested_item.id
      requested_item.requested_item_value.save!
      requested_item.reload
    end

    def assign_invalid_date_string(requested_item, field, invalid_value)
      requested_item.build_requested_item_value unless requested_item.requested_item_value
      requested_item.requested_item_value.requested_item_id = requested_item.id
      requested_item.requested_item_value.save!
      requested_item.requested_item_value.update_column(field.column_name, invalid_value)
      requested_item.reload
    end

    def expect_resolved_placeholder(captured_props, placeholder_token, expected_value)
      expect(captured_props).to be_present
      expect(captured_props[placeholder_token]).to eq(expected_value)
    end

    def with_application_time_zone(zone_name, &block)
      Time.use_zone(zone_name, &block)
    end

    def with_account_date_format(format_id)
      settings = Account.current.account_additional_settings ||
                 Account.current.create_account_additional_settings!(additional_settings: {})
      original_format = settings.date_format
      settings.update!(date_format: format_id)
      Account.current.clear_account_additional_settings_from_cache
      yield
    ensure
      settings.update!(date_format: original_format)
      Account.current.clear_account_additional_settings_from_cache
    end

    it 'resolves custom placeholders with valid date and time values', testID: '61827977' do
      catalog_item, date_obj, placeholder_token = setup_custom_date_placeholder_catalog(
        placeholder_token: '{{Appointment_DateTime}}',
        field_label: 'Appointment DateTime'
      )
      appointment_time = Time.zone.parse('2026-05-13 10:30:00')

      requested_item = create_requested_item_for_catalog(catalog_item)
      assign_requested_item_field_value(requested_item, date_obj, appointment_time)
      expected_value = expected_custom_field_placeholder(requested_item, date_obj)

      captured_props = capture_doc_template_props(requested_item)

      expect_resolved_placeholder(captured_props, placeholder_token, expected_value)
    end

    it 'resolves custom placeholders with date-only values', testID: '61827978' do
      catalog_item, date_obj, placeholder_token = setup_custom_date_placeholder_catalog(
        placeholder_token: '{{Start_Date}}',
        field_label: 'Start Date',
        date_only: true
      )

      requested_item = create_requested_item_for_catalog(catalog_item)
      assign_requested_item_field_value(requested_item, date_obj, Date.parse('2026-05-13'))
      expected_value = expected_custom_field_placeholder(requested_item, date_obj)

      captured_props = capture_doc_template_props(requested_item)

      expect_resolved_placeholder(captured_props, placeholder_token, expected_value)
    end

    it 'resolves empty custom date placeholders as blank', testID: '61827979' do
      catalog_item, _date_obj, placeholder_token = setup_custom_date_placeholder_catalog(
        placeholder_token: '{{Empty_Event}}',
        field_label: 'Empty Event'
      )

      requested_item = create_requested_item_for_catalog(catalog_item)
      ensure_requested_item_value_record(requested_item)

      captured_props = capture_doc_template_props(requested_item)

      expect_resolved_placeholder(captured_props, placeholder_token, '')
    end

    it 'resolves invalid date format in custom placeholders as blank', testID: '61827980' do
      catalog_item, date_obj, placeholder_token = setup_custom_date_placeholder_catalog(
        placeholder_token: '{{Invalid_Event}}',
        field_label: 'Invalid Event'
      )

      requested_item = create_requested_item_for_catalog(catalog_item)
      assign_invalid_date_string(requested_item, date_obj, 'not-a-date')

      captured_props = capture_doc_template_props(requested_item)

      expect_resolved_placeholder(captured_props, placeholder_token, '')
    end

    it 'resolves custom placeholders with date and time across different time zones', testID: '61827981' do
      catalog_item, date_obj, placeholder_token = setup_custom_date_placeholder_catalog(
        placeholder_token: '{{TZ_Event}}',
        field_label: 'TZ Event'
      )
      utc_time = Time.utc(2026, 6, 15, 18, 30, 0)

      requested_item = create_requested_item_for_catalog(catalog_item)
      assign_requested_item_field_value(requested_item, date_obj, utc_time)

      account_formatted = expected_custom_field_placeholder(requested_item, date_obj)

      tokyo_formatted = nil
      with_application_time_zone('Tokyo') do
        tokyo_formatted = expected_custom_field_placeholder_in_current_zone(requested_item, date_obj)
      end

      expect(account_formatted).to be_present
      expect(tokyo_formatted).to be_present
      expect(account_formatted).not_to eq(tokyo_formatted)

      captured_props = capture_doc_template_props(requested_item)
      expect_resolved_placeholder(captured_props, placeholder_token, account_formatted)
    end

    it 'resolves custom placeholders with date-only and datetime display formats', testID: '61827982' do
      catalog_item, date_only_obj, datetime_obj, date_token, datetime_token = setup_date_and_datetime_placeholder_catalog(
        date_only_token: '{{Event_Date}}',
        datetime_token: '{{Event_DateTime}}'
      )

      event_date = Date.parse('2026-05-13')
      event_time = Time.zone.parse('2026-05-13 10:30:00')

      requested_item = create_requested_item_for_catalog(catalog_item)
      assign_requested_item_field_values(requested_item, { date_only_obj => event_date, datetime_obj => event_time })

      expected_date_only = expected_custom_field_placeholder(requested_item, date_only_obj)
      expected_datetime = expected_custom_field_placeholder(requested_item, datetime_obj)

      captured_props = capture_doc_template_props(requested_item)

      expect(captured_props).to be_present
      expect(captured_props[date_token]).to eq(expected_date_only)
      expect(captured_props[datetime_token]).to eq(expected_datetime)
      expect(expected_date_only).not_to eq(expected_datetime)

      with_account_date_format(2) do
        us_formatted = expected_custom_field_placeholder(requested_item, datetime_obj)
        with_account_date_format(1) do
          non_us_formatted = expected_custom_field_placeholder(requested_item, datetime_obj)
          expect(us_formatted).to be_present
          expect(non_us_formatted).to be_present
          expect(us_formatted).not_to eq(non_us_formatted)
        end
      end
    end
  end
end
