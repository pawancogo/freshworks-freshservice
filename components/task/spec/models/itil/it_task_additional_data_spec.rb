# frozen_string_literal: true
require 'spec_helper'
require 'sidekiq/testing'

RSpec.describe Itil::ItTaskAdditionalData do

  include JourneyTaskHelper

  def build_additional_data(cf_attachment_ids: nil)
    custom_fields = {
      memory: '4 GB',
      disk_space: '250 GB',
      cf_text: 'test',
      cf_number: 1,
      multi_select: %w[1 2],
      cf_lookup: User.first.id,
      multi: [User.first.id.to_s]
    }
    custom_fields[:cf_attachment] = cf_attachment_ids unless cf_attachment_ids.nil?

    {
      service_items: {
        cf_multi_select_dropdown: [
          {
            item_id: 1,
            custom_fields: custom_fields
          }
        ]
      },
      activity_display_id: 1
    }
  end

  let(:additional_data) { build_additional_data }

  before_all do
    popluate_service_item_field_data(
      %i[
        create_custom_text
        create_number_field
        create_custom_multi_select_dropdown
        create_custom_lookup
        create_custom_multi_lookup
        create_custom_attachment
      ]
    )
  end

  after(:all) do
    cleanup_service_item_field_data
  end

  describe '#additional_data' do
    it 'returns {} when the column is nil' do
      record = described_class.new(account_id: current_account.id, task_id: 1, additional_data: nil)
      expect(record.additional_data).to eq({})
    end

    it 'returns stored hash when set' do
      record = described_class.new(account_id: current_account.id, task_id: 1, additional_data: { 'k' => 'v' })
      expect(record.additional_data).to eq({ 'k' => 'v' })
    end
  end

  describe '#Additional Data responses' do

    it 'When additional_data is null' do
      it_task_additional_data = Itil::ItTaskAdditionalData.new(account_id: current_account.id, task_id: 1, additional_data: nil)
      response = it_task_additional_data.service_items_response_hash(:not_expanded)
      expect(response).to(be(nil))
    end

    it 'additional data response for not expanded' do
      it_task_additional_data = Itil::ItTaskAdditionalData.new(account_id: current_account.id, task_id: 1, additional_data: additional_data)
      response = it_task_additional_data.service_items_response_hash(:not_expanded)
      response_item = response['service_items']['cf_multi_select_dropdown'][0]
      expect(response_item['item_id'].present?).to(be(true))
      expect(response_item['custom_fields'].present?).to(be(true))
      expect(response_item['custom_fields'].is_a?(Hash)).to(be(true))
      expect(response_item['custom_fields']['memory']).to(eq('4 GB'))
    end

    it 'additional data response for ui' do
      it_task_additional_data = Itil::ItTaskAdditionalData.new(account_id: current_account.id, task_id: 1, additional_data: additional_data)
      response = it_task_additional_data.service_items_response_hash(:ui)
      response_item = response['service_items']['cf_multi_select_dropdown'][0]
      expect(response_item['item_id'].present?).to(be(true))
      expect(response_item['custom_fields'].present?).to(be(true))
      expect(response_item['custom_fields'].is_a?(Hash)).to(be(true))
      expect(response_item['custom_fields']['memory']).to(eq('4 GB'))
    end

    it 'additional data response for expanded' do
      it_task_additional_data = Itil::ItTaskAdditionalData.new(account_id: current_account.id, task_id: 1, additional_data: additional_data)
      response = it_task_additional_data.service_items_response_hash(:expanded)
      response_item = response['service_items']['cf_multi_select_dropdown'][0]
      expect(response_item['item_id'].present?).to(be(true))
      expect(response_item['custom_fields'].present?).to(be(true))
      expect(response_item['custom_fields'].is_a?(Array)).to(be(true))
      expect(response_item['custom_fields'].find { |field| field[:name] == 'cf_text' }[:value]).to(eq('test'))
    end

    context 'when custom_fields include cf_attachment (ItTasksServiceItemsHelper#extract_attachment_value)' do
      context 'when attachment ids exist on Account.current.attachments' do
        let!(:helpdesk_attachment) do
          attachment = current_account.attachments.build(
            attachable: current_account,
            content: Rack::Test::UploadedFile.new(Rails.root.join('spec/fixtures/files/attachment.txt'), 'text/plain'),
            content_updated_at: Time.zone.now
          )
          attachment.skip_virus_detection = true
          attachment.save!
          attachment
        end

        let(:additional_data) { build_additional_data(cf_attachment_ids: [helpdesk_attachment.id]) }

        it 'resolves attachment ids to private_api blueprint payloads for :ui' do
          it_task_additional_data = Itil::ItTaskAdditionalData.new(account_id: current_account.id, task_id: 1, additional_data: additional_data)
          response = it_task_additional_data.service_items_response_hash(:ui)
          cf_attachment = response.dig('service_items', 'cf_multi_select_dropdown', 0, 'custom_fields', 'cf_attachment')

          expect(cf_attachment).to(be_an(Array))
          expect(cf_attachment.size).to(eq(1))
          expect(cf_attachment.first[:parent_id]).to(eq(current_account.id))
          expect(cf_attachment.first[:attachable_type]).to(eq('Account'))
        end
      end

      context 'when attachment ids do not exist on the account' do
        let(:additional_data) { build_additional_data(cf_attachment_ids: [9_999_999_999_999_999]) }

        it 'returns an empty array for :ui' do
          it_task_additional_data = Itil::ItTaskAdditionalData.new(account_id: current_account.id, task_id: 1, additional_data: additional_data)
          response = it_task_additional_data.service_items_response_hash(:ui)
          cf_attachment = response.dig('service_items', 'cf_multi_select_dropdown', 0, 'custom_fields', 'cf_attachment')

          expect(cf_attachment).to(eq([]))
        end
      end
    end

    context 'when activity_display_id is present in additional_data' do
      it 'returns the correct activity_display_id' do
        it_task_additional_data = Itil::ItTaskAdditionalData.new(account_id: current_account.id, task_id: 1, additional_data: additional_data )
        expect(it_task_additional_data.activity_display_id).to(eq(1))
      end
    end

    context 'when additional_data is nil' do
      it 'returns nil for activity_display_id without raising' do
        it_task_additional_data = Itil::ItTaskAdditionalData.new(account_id: current_account.id, task_id: 1, additional_data: nil)
        expect(it_task_additional_data.activity_display_id).to(be_nil)
      end
    end
  end
end
