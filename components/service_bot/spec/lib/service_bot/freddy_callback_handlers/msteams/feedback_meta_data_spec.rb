# frozen_string_literal: true

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::FeedbackMetaData do
  describe '#parent_query_text' do
    let(:subject) { Class.new { include ServiceBot::FreddyCallbackHandlers::Msteams::FeedbackMetaData }.new }

    context 'when parent user query is present' do
      before do
        @params = { parent_query_text: 'This is the parent query text.' }
        subject.instance_variable_set(:@params, @params)
      end

      it 'returns the first 500 characters of message' do
        result = subject.send(:parent_query_text)
        expect(result).to eq(@params[:parent_query_text][0..500])
      end
    end

    context 'when parent user query is not present' do
      before do
        @params = { other_param: 'Some value.' }
        subject.instance_variable_set(:@params, @params)
      end

      it 'returns nil' do
        result = subject.send(:parent_query_text)
        expect(result).to be_nil
      end
    end
  end
end
