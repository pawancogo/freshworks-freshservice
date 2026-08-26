# frozen_string_literal: true

RSpec.describe ServiceBot::FreddyCallbackHandlers::SrPartialFormFillHelper do

  let(:sr_partial_form_fill) do
    Class.new do
      include ServiceBot::FreddyCallbackHandlers::SrPartialFormFillHelper

      def initialize(params:)
        @params = params.with_indifferent_access
      end
    end
  end

  def params(options)
    {
      "channel_context": {
        "channel_type": options[:type],
      },
      "responses": [
        {
          "intent_type": options[:intent_type],
          "intent_meta": {
            "service_item_id": "3",
            "status": options[:status],
            "fields": [
              {
                "name": "cf_your_name_1",
                "value": "laura"
              }
            ]
          }
        }
      ]
    }
  end

  describe '#button_label' do
    context "when item is not complex and not multiturn supported" do
      it "shows the place request label as button label" do
        sr_partial_obj = sr_partial_form_fill.new(params: params({'type': 'msteams', 'intent_type': 'create_service_request_complex_form', 'status': nil}.with_indifferent_access))
        expect(sr_partial_obj.button_label).to eql(I18n.t('integrations.slack_template.place_request'))
      end
    end

    context 'when item is not complex but multiturn supported' do
      it "shows the open draft as a button label" do
        sr_partial_obj = sr_partial_form_fill.new(params: params({'type': 'msteams', 'intent_type': 'service_request_multiturn', 'status': nil}.with_indifferent_access))
        expect(sr_partial_obj.button_label).to eql('Edit form')
      end
    end

    context 'when item is muliturn supported' do
      context 'when user not want to respond the question' do
        it 'shows the user message without any button' do
          sr_partial_obj = sr_partial_form_fill.new(params: params({'type': 'msteams', 'intent_type': 'service_request_multiturn', 'status': 'EXIT_DETECTED'}.with_indifferent_access))
          expect(sr_partial_obj.button_label).to be_nil
          expect(sr_partial_obj.display_message).to eql(I18n.t(ServiceBot::PARTIAL_FORM_MESSAGE['EXIT_DETECTED']))
        end
      end
    end

    # Locks in the GCHAT branch of +button_label+ (helper line 20). Slack/Msteams
    # show "Place request"; GCHAT must show the localized "Enter details" copy
    # plus the trailing arrow glyph -- the arrow is what tells the GChat user
    # the button opens an external dialog rather than submitting inline.
    context 'when complex_form_intent? and channel_type is GCHAT' do
      it 'returns the GCHAT-localized enter_details copy with the trailing arrow' do
        sr_partial_obj = sr_partial_form_fill.new(
          params: params('type': 'GCHAT', 'intent_type': 'create_service_request_complex_form', 'status': nil).with_indifferent_access
        )
        expect(sr_partial_obj.button_label).to eq("#{I18n.t('integrations.service_bot.gchat.enter_details')} ↗")
      end
    end

    context 'when complex_form_intent? and channel_type is not GCHAT' do
      it 'returns the generic place_request label (no arrow)' do
        sr_partial_obj = sr_partial_form_fill.new(
          params: params('type': 'msteams', 'intent_type': 'create_service_request_complex_form', 'status': nil).with_indifferent_access
        )
        expect(sr_partial_obj.button_label).to eq(I18n.t('integrations.slack_template.place_request'))
      end
    end
  end

  describe '#complex_form' do
    context 'when complex is alredy define' do
      it 'return the define value' do
        sr_partial_obj = sr_partial_form_fill.new(params: params({'type': 'msteams', 'intent_type': 'service_request_multiturn', 'status': 'EXIT_DETECTED'}.with_indifferent_access))
        sr_partial_obj.instance_variable_set(:@_complex_form, true)
        expect(sr_partial_obj.complex_form?).to eq(true)
      end
    end

    context 'when complex is not define' do
      it 'check the item and return the value' do
        sr_partial_obj = sr_partial_form_fill.new(params: params({'type': 'msteams', 'intent_type': 'service_request_multiturn', 'status': 'EXIT_DETECTED'}.with_indifferent_access))
        item_double = double("Item")
        allow(item_double).to receive(:va_complex_form?).with(channel: :msteams, workspace_id: nil).and_return(true)
        allow(sr_partial_obj).to receive(:item).and_return(item_double)
        expect(sr_partial_obj.complex_form?).to eq(true)
      end
    end
  end

  describe '#display_message' do
    context 'when item is complex' do
      it "shows the complex form message" do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::SrPartialFormFillHelper).to receive(:complex_form?).and_return(true)
        sr_partial_obj = sr_partial_form_fill.new(params: params({'type': 'msteams', 'intent_type': 'create_service_request_complex_form', 'status': nil}.with_indifferent_access))
        expected_message = I18n.t('integrations.slack_template.complex_form')
        expect(sr_partial_obj.display_message).to eql(expected_message)
      end
    end

    context "when item is not complex and not multiturn supported" do
      it "shows the multiturn not suporrted form message" do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::SrPartialFormFillHelper).to receive(:complex_form?).and_return(false)
        sr_partial_obj = sr_partial_form_fill.new(params: params({'type': 'msteams', 'intent_type': 'create_service_request_complex_form', 'status': nil}.with_indifferent_access))
        expected_message = I18n.t('integrations.slack_template.unsupported_multiturn_form')
        expect(sr_partial_obj.display_message).to eql(expected_message)
      end
    end

    context 'when item is not complex but multiturn supported' do
      it "shows the form message based on the form status" do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::SrPartialFormFillHelper).to receive(:complex_form?).and_return(false)
        sr_partial_obj = sr_partial_form_fill.new(params: params({'type': 'msteams', 'intent_type': 'service_request_multiturn', 'status': nil}.with_indifferent_access))
        expected_message = I18n.t(ServiceBot::PARTIAL_FORM_MESSAGE['INVALID'])
        expect(sr_partial_obj.display_message).to eql(expected_message)
      end
    end
  end

  describe '#complex_form_message' do
    context 'when channel_type is GCHAT' do
      it 'returns gchat-specific complex form message' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::SrPartialFormFillHelper).to receive(:complex_form?).and_return(true)
        sr_partial_obj = sr_partial_form_fill.new(params: params({'type': 'GCHAT', 'intent_type': 'create_service_request_complex_form', 'status': nil}.with_indifferent_access))
        expect(sr_partial_obj.display_message).to eql(I18n.t('integrations.service_bot.gchat.complex_form'))
      end
    end

    context 'when channel_type is not GCHAT' do
      it 'returns generic complex form message' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::SrPartialFormFillHelper).to receive(:complex_form?).and_return(true)
        sr_partial_obj = sr_partial_form_fill.new(params: params({'type': 'SLACK', 'intent_type': 'create_service_request_complex_form', 'status': nil}.with_indifferent_access))
        expect(sr_partial_obj.display_message).to eql(I18n.t('integrations.slack_template.complex_form'))
      end
    end
  end
end
