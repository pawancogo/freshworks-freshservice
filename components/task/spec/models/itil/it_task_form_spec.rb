# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Itil::ItTaskForm, type: :model do
  subject(:task_form) { described_class.new }

  let(:custom_text_field) { instance_double(Itil::ItTaskFormField, field_type: :custom_text) }
  let(:custom_url_field) { instance_double(Itil::ItTaskFormField, field_type: :custom_url) }
  let(:custom_date_field) { instance_double(Itil::ItTaskFormField, field_type: :custom_date) }

  describe '#event_fields' do
    it 'does not consult custom_fields' do
      expect(task_form).not_to receive(:custom_fields)
      allow(task_form).to receive(:active_custom_fields).and_return(
        [custom_text_field, custom_url_field, custom_date_field]
      )

      expect(task_form.event_fields).to contain_exactly(custom_text_field)
    end

    it 'returns no event fields when active_custom_fields is empty even if custom_fields would still return rows' do
      allow(task_form).to receive(:active_custom_fields).and_return([])
      allow(task_form).to receive(:custom_fields).and_return([custom_text_field])

      expect(task_form.event_fields).to eq([])
    end
  end

  describe '#filter_fields' do
    it 'does not consult custom_fields' do
      expect(task_form).not_to receive(:custom_fields)
      allow(task_form).to receive(:active_custom_fields).and_return([custom_text_field, custom_url_field])

      expect(task_form.filter_fields).to contain_exactly(custom_text_field)
    end

    it 'returns no filter fields when active_custom_fields is empty even if custom_fields would still return rows' do
      allow(task_form).to receive(:active_custom_fields).and_return([])
      allow(task_form).to receive(:custom_fields).and_return([custom_text_field])

      expect(task_form.filter_fields).to eq([])
    end
  end
end
