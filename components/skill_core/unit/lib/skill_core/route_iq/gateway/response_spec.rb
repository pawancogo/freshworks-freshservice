# frozen_string_literal: true
require "#{ROOT}/components/skill_core/lib/skill_core/route_iq/gateway/response"

RSpec.describe SkillCore::RouteIq::Gateway::Response, type: :unit do
  describe '#initialize' do
    it 'initializes with status, body, and error' do
      response = described_class.new(status: 200, body: { data: 'test' }, error: 'some error')
      expect(response.status).to eq(200)
      expect(response.body).to eq({ data: 'test' })
      expect(response.error).to eq('some error')
    end

    it 'initializes with status and body, error defaults to nil' do
      response = described_class.new(status: 200, body: { data: 'test' })
      expect(response.status).to eq(200)
      expect(response.body).to eq({ data: 'test' })
      expect(response.error).to be_nil
    end
  end

  describe '#success?' do
    context 'when status is in the 200-299 range' do
      it 'returns true for status 200' do
        response = described_class.new(status: 200, body: {})
        expect(response.success?).to be true
      end

      it 'returns true for status 201' do
        response = described_class.new(status: 201, body: {})
        expect(response.success?).to be true
      end

      it 'returns true for status 299' do
        response = described_class.new(status: 299, body: {})
        expect(response.success?).to be true
      end

      it 'returns true for status 250' do
        response = described_class.new(status: 250, body: {})
        expect(response.success?).to be true
      end
    end

    context 'when status is outside the 200-299 range' do
      it 'returns false for status 199' do
        response = described_class.new(status: 199, body: {})
        expect(response.success?).to be false
      end

      it 'returns false for status 300' do
        response = described_class.new(status: 300, body: {})
        expect(response.success?).to be false
      end

      it 'returns false for status 400' do
        response = described_class.new(status: 400, body: {})
        expect(response.success?).to be false
      end

      it 'returns false for status 500' do
        response = described_class.new(status: 500, body: {})
        expect(response.success?).to be false
      end
    end
  end

  describe '#client_error?' do
    context 'when status is in the 400-499 range' do
      it 'returns true for status 400' do
        response = described_class.new(status: 400, body: {})
        expect(response.client_error?).to be true
      end

      it 'returns true for status 404' do
        response = described_class.new(status: 404, body: {})
        expect(response.client_error?).to be true
      end

      it 'returns true for status 499' do
        response = described_class.new(status: 499, body: {})
        expect(response.client_error?).to be true
      end

      it 'returns true for status 422' do
        response = described_class.new(status: 422, body: {})
        expect(response.client_error?).to be true
      end
    end

    context 'when status is outside the 400-499 range' do
      it 'returns false for status 399' do
        response = described_class.new(status: 399, body: {})
        expect(response.client_error?).to be false
      end

      it 'returns false for status 500' do
        response = described_class.new(status: 500, body: {})
        expect(response.client_error?).to be false
      end

      it 'returns false for status 200' do
        response = described_class.new(status: 200, body: {})
        expect(response.client_error?).to be false
      end

      it 'returns false for status 300' do
        response = described_class.new(status: 300, body: {})
        expect(response.client_error?).to be false
      end
    end
  end

  describe '#server_error?' do
    context 'when status is 500 or higher' do
      it 'returns true for status 500' do
        response = described_class.new(status: 500, body: {})
        expect(response.server_error?).to be true
      end

      it 'returns true for status 501' do
        response = described_class.new(status: 501, body: {})
        expect(response.server_error?).to be true
      end

      it 'returns true for status 502' do
        response = described_class.new(status: 502, body: {})
        expect(response.server_error?).to be true
      end

      it 'returns true for status 999' do
        response = described_class.new(status: 999, body: {})
        expect(response.server_error?).to be true
      end
    end

    context 'when status is below 500' do
      it 'returns false for status 499' do
        response = described_class.new(status: 499, body: {})
        expect(response.server_error?).to be false
      end

      it 'returns false for status 400' do
        response = described_class.new(status: 400, body: {})
        expect(response.server_error?).to be false
      end

      it 'returns false for status 200' do
        response = described_class.new(status: 200, body: {})
        expect(response.server_error?).to be false
      end

      it 'returns false for status 300' do
        response = described_class.new(status: 300, body: {})
        expect(response.server_error?).to be false
      end
    end
  end

  describe 'attribute readers' do
    let(:response) { described_class.new(status: 201, body: { message: 'created' }, error: 'validation failed') }

    it 'provides access to status' do
      expect(response.status).to eq(201)
    end

    it 'provides access to body' do
      expect(response.body).to eq({ message: 'created' })
    end

    it 'provides access to error' do
      expect(response.error).to eq('validation failed')
    end
  end

  describe 'edge cases and combinations' do
    it 'handles string body' do
      response = described_class.new(status: 200, body: 'success')
      expect(response.body).to eq('success')
      expect(response.success?).to be true
    end

    it 'handles nil body' do
      response = described_class.new(status: 204, body: nil)
      expect(response.body).to be_nil
      expect(response.success?).to be true
    end

    it 'correctly categorizes boundary status codes' do
      # Test exact boundaries
      expect(described_class.new(status: 200, body: {}).success?).to be true
      expect(described_class.new(status: 299, body: {}).success?).to be true
      expect(described_class.new(status: 400, body: {}).client_error?).to be true
      expect(described_class.new(status: 499, body: {}).client_error?).to be true
      expect(described_class.new(status: 500, body: {}).server_error?).to be true

      # Test just outside boundaries
      expect(described_class.new(status: 199, body: {}).success?).to be false
      expect(described_class.new(status: 300, body: {}).success?).to be false
      expect(described_class.new(status: 399, body: {}).client_error?).to be false
      expect(described_class.new(status: 500, body: {}).client_error?).to be false
      expect(described_class.new(status: 499, body: {}).server_error?).to be false
    end
  end
end
