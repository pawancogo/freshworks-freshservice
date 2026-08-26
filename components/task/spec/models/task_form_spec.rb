# frozen_string_literal: true
require 'spec_helper'

RSpec.describe TaskForm, type: :model do

  before_all do
    @task_form = TaskForm.new(account_id: 1, task_id: 999)
  end

  describe 'callbacks' do
    it 'does not call #fields_save after save unless creating' do
      expect(@task_form).not_to receive(:fields_save).and_call_original
      @task_form.save
    end

    it 'calls #fields_save after create' do
      expect(@task_form).to receive(:fields_save)
      @task_form.save
    end
  end

  describe '#module_id' do
    it 'returns the correct module id' do
      expect(@task_form.module_id).to eq(FormService::Constants::FORM_MODULES[:journey_task])
    end
  end

  describe '#attachment_fields' do
    it 'returns only attachment fields from flat_fields' do
      attachment = double('field', attachment_field?: true)
      text = double('field', attachment_field?: false)
      allow(@task_form).to receive(:flat_fields).and_return([attachment, text])
      expect(@task_form.attachment_fields).to eq([attachment])
    end

    it 'returns empty array when no attachment fields exist' do
      allow(@task_form).to receive(:flat_fields).and_return([])
      expect(@task_form.attachment_fields).to eq([])
    end
  end

  describe '#existing_attachment_fields' do
    it 'returns hash of column_name to field id for attachment fields' do
      attachment = double('field', attachment_field?: true, column_name: 'gf_attachment_01', id: 42)
      text = double('field', attachment_field?: false, column_name: 'cf_text01', id: 10)
      allow(@task_form).to receive(:flat_fields).and_return([attachment, text])
      expect(@task_form.existing_attachment_fields).to eq({ 'gf_attachment_01' => 42 })
    end

    it 'excludes attachment fields with nil column_name' do
      attachment = double('field', attachment_field?: true, column_name: nil, id: 42)
      allow(@task_form).to receive(:flat_fields).and_return([attachment])
      expect(@task_form.existing_attachment_fields).to eq({})
    end
  end
end
