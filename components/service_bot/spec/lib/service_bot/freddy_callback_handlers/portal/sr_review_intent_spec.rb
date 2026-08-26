# frozen_string_literal: true

require 'rails_helper'
require_relative '../portal/service_items_params_helpers.rb'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::SrReviewIntent, type: :unit do
  include ServiceBot::FreddyCallbackHandlers::Portal::ServiceItemsParamsHelpers

  def intent_meta(fields)
    @service_item = create_service_items(visibility: :published, size: 1, group_visibility: Catalog::Category::AGENT_GROUP_VISIBILITY[:visible_to_all])
    {"service_item_id" => @service_item.map(&:id), "fields" => fields, "status" => "POST_FORM_FILLING_OTHERS"}
  end

  def fields
    [{
       'label' => 'employee_first_name',
       'value' => 'Shireesha'
     },
     {
       'name' => 'employee_last_name',
       'value' => 'K'
     },
     {
       'name' => 'job_title',
       'value' => 'Manager'
     }]
  end

  describe '#call' do
    let(:params) { payload(options: {intent_meta: intent_meta(fields: fields), intent_type: 'review_service_request'}) }
    subject { described_class.new(params: params) }

    context 'when validator is valid' do
      it 'calls post_message_to_handler' do
        add_new_user(@account).make_current
        allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:valid?).and_return(true)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Portal::SrReviewIntent).to receive(:post_message_to_handler)
        subject.call
      end
    end

    context 'when validator is not valid' do
      it 'calls send_feedback and SrPartialFormFillIntent' do
        add_new_user(@account).make_current
        allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:valid?).and_return(false)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Portal::SrReviewIntent).to receive(:send_feedback)
        expect(ServiceBot::FreddyCallbackHandlers::Portal::SrPartialFormFillIntent).to receive(:new).and_call_original
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Portal::SrPartialFormFillIntent).to receive(:call)
        subject.call
      end
    end
  end

  describe '#template_name' do
    let(:params) { payload.merge( {intent_meta: intent_meta(fields: fields), intent_type: 'review_service_request'}) }
    it 'returns :simple_message' do
      expect(described_class.new(params: params).send(:template_name)).to eq(:simple_message)
    end
  end

  describe '#template_params' do
    it 'returns the correct message' do
      params = payload.with_indifferent_access
      params[:responses][0]['intent_type'] = 'review_service_request'
      params[:responses][0]['intent_meta'] = intent_meta([])
      expect(described_class.new(params: params).send(:template_params)).to eq({ message: I18n.t('integrations.portal_template.sr_confirmation', item_name: @service_item.first.name)})
    end
  end
end
