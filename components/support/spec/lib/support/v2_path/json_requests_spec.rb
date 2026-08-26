# frozen_string_literal: true

RSpec.describe Support::V2Path::JsonRequests do
  describe '#matches?' do
    context 'when request not json' do
      it 'returns false' do
        request = ActionDispatch::TestRequest.create
        webpath = Support::V2Path::JsonRequests.new
        expect(webpath.matches?(request)).to be false
      end
    end
    context 'when json request' do
      it 'returns true' do
        request = ActionDispatch::TestRequest.create
        request.format = :json
        webpath = Support::V2Path::JsonRequests.new
        expect(webpath.matches?(request)).to be true
      end
    end
  end
end
