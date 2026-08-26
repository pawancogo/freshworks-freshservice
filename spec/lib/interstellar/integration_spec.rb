# frozen_string_literal: true
require 'spec_helper'

describe Interstellar::Integration do
  describe '#push_subscription_data' do
    it 'should push the data to Interstellar' do
      response = OpenStruct.new('body' => ({ 'partition' => 1, 'offset' => 200, 'requestId' => UUIDTools::UUID.timestamp_create.hexdigest, "topic" => 'topic' }))
      allow_any_instance_of(InterstellarProxy).to receive(:call).and_return(response)
      args = { event: :subscription_updated }
      expect(Interstellar::Integration.new(event: args[:event]).push_subscription_data).to eq(response)
    end
  end

  describe '#push_custom_events_data' do
    it 'should push the data to Interstellar' do
      response = OpenStruct.new('body' => ({ 'partition' => 1, 'offset' => 200, 'requestId' => UUIDTools::UUID.timestamp_create.hexdigest, "topic" => 'topic' }))
      allow_any_instance_of(InterstellarProxy).to receive(:call).and_return(response)
      args = { department: 'IT' }
      expect(Interstellar::Integration.new.push_custom_events_data(args)).to eq(response)
    end
  end

  describe '#fetch_customer_info' do
    let(:email) { 'sample@freshservice.com' }
    let(:headers) { { 'API-Token': INTERSTELLAR_CONFIG['crm_lookup_api_token'], 'Content-Type': 'application/json' } }
    let(:url) { INTERSTELLAR_CONFIG['crm_lookup_url'] }
    let(:request_body) { { email: email } }
    before do
      allow_any_instance_of(Interstellar::Integration).to receive(:make_proxy_request).with(
        body: request_body,
        params: nil,
        request_method: :post,
        headers: headers,
        url: url
      ).and_return(proxy_response)
    end
    context 'when response is successful' do
      let(:proxy_response) do
        OpenStruct.new(
          body: {
            'email' => 'smb.ae@freshworks.com',
            'calendly' => "{\n\"calendly\": {\n  \"default\": {\n    \"demo\": \"https://calendly.com/ashlyn-saju-/freshdesk-demo\", \n    \"talk_to_sales\": \"https://calendly.com/ashlyn-saju-/product-consultation-fd\"\n  }\n}\n}",
            'FW_Enrichment_Source__c' => '',
            'FW_Enriched_Company_Size_Range__c' => '51-250'
          },
          status: 200
        )
      end
      it 'fetches customer info and determines segment type' do
        response = Interstellar::Integration.new.fetch_customer_info
        segment_type = Interstellar::Integration.new.extract_segment_type(response)
        expect(segment_type).to eq('SMB')
      end
    end
    context 'when response status is not success' do
      let(:proxy_response) { OpenStruct.new(body: nil, status: 500) }
      it 'returns default segment type' do
        response = Interstellar::Integration.new.fetch_customer_info
        segment_type = Interstellar::Integration.new.extract_segment_type(response)
        expect(segment_type).to eq('DEFAULT')
      end
    end
    context 'when response body is not available' do
      let(:proxy_response) { OpenStruct.new(body: nil, status: 200) }
      it 'returns default segment type' do
        response = Interstellar::Integration.new.fetch_customer_info
        segment_type = Interstellar::Integration.new.extract_segment_type(response)
        expect(segment_type).to eq('DEFAULT')
      end
    end
    context 'Parsing throws exception' do
      let(:proxy_response) { OpenStruct.new(body: nil, status: 200) }
      before do
        allow_any_instance_of(Interstellar::Integration).to receive(:make_proxy_request).and_raise(JSON::ParserError)
      end
      it 'returns default segment type' do
        response = Interstellar::Integration.new.fetch_customer_info
        segment_type = Interstellar::Integration.new.extract_segment_type(response)
        expect(segment_type).to eq('DEFAULT')
      end
    end
  end

  describe '#parse_demo_scheduling_endpoints' do
    let(:integration) { Interstellar::Integration.new }

    context 'when calendly JSON has newlines and spaces' do
      let(:response) do
        {
          'calendly' => "{\n\"calendly\": {\n  \"default\": {\n    \"demo\": \"https://calendly.com/ashlyn-saju-/book-your-1-1-demo--\", \n    \"talk_to_sales\": \"https://calendly.com/ashlyn-saju-/product-consultation--\"\n  }\n}\n}"
        }
      end

      it 'parses the calendly JSON correctly' do
        result = integration.send(:parse_demo_scheduling_endpoints, response)
        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
        expect(result).to include(
          { event_url: 'https://calendly.com/ashlyn-saju-/book-your-1-1-demo--', event_name: 'demo' },
          { event_url: 'https://calendly.com/ashlyn-saju-/product-consultation--', event_name: 'talk_to_sales' }
        )
      end
    end

    context 'when calendly JSON is compact without newlines' do
      let(:response) do
        {
          'calendly' => '{"calendly": {"default": {"demo": "https://calendly.com/test/demo", "talk_to_sales": "https://calendly.com/test/sales"}}}'
        }
      end

      it 'parses the calendly JSON correctly' do
        result = integration.send(:parse_demo_scheduling_endpoints, response)
        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
        expect(result).to include(
          { event_url: 'https://calendly.com/test/demo', event_name: 'demo' },
          { event_url: 'https://calendly.com/test/sales', event_name: 'talk_to_sales' }
        )
      end
    end

    context 'when calendly JSON has multiple spaces' do
      let(:response) do
        {
          'calendly' => "{  \"calendly\":   {   \"default\":  {  \"demo\":  \"https://calendly.com/test/demo\"  }  }  }"
        }
      end

      it 'normalizes spaces and parses correctly' do
        result = integration.send(:parse_demo_scheduling_endpoints, response)
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(result).to include(
          { event_url: 'https://calendly.com/test/demo', event_name: 'demo' }
        )
      end
    end
  end
end
