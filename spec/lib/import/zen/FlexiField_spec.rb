# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Import::Zen::FlexiField do
  include Import::Freshdesk::FlexiField
  include Import::FreshdeskCustomField
  include Import::CustomField
  include Import::Zen::FlexiField

  setup :activate_authlogic

  before_all do
    @account.make_current
  end

  before(:each) do
    @account.clear_ticket_fields_from_cache
  end

  def create_field_spec(label)
    fields_hash = {
      ticket_fields:[
        {
          type: 'text',
          field_type: 'custom_text',
          title: label,
          label_in_portal: label,
          description: '',
          active: true,
          required: false,
          required_for_closure: false,
          visible_in_portal: true,
          editable_in_portal: true,
          required_in_portal: false,
          visible_in_approvals_page: true,
          id: 2222,
          action: 'create',
          import_id: 2222
        }
      ]
    }

    File.open('./spec/fixtures/files/ticket_fields.xml', 'w') { |f| f.write(JSON.unparse(fields_hash)) }
    set_current_account
    save_zd_custom_fields('./spec/fixtures/files/ticket_fields.xml')
    @account.ticket_fields.find_by(import_id: 2222)
  end

  it 'should save non filterable custom fields - zendesk' do
    label = "new_tf_#{Faker::Name.name.parameterize('_')}"
    text_field = create_field_spec(label)
    expect(text_field.label).to eq(label)
    File.open('./spec/fixtures/files/ticket_fields.xml', 'w') do |f|
      File.delete(f)
    end
  end

  it 'should save non filterable custom fields with read flag enabled- zendesk' do
    label = "new_tf_#{Faker::Name.name.parameterize('_')}"
    text_field = create_field_spec(label)
    expect(text_field.label).to eq(label)
    expect(text_field.field_type).to eq('custom_text')
    expect(text_field.flexifield_def_entry).to eq(nil)
    expect(text_field.prefered_ff_col).to be_present

    File.open('./spec/fixtures/files/ticket_fields.xml', 'w') do |f|
      File.delete(f)
    end
  end
end
