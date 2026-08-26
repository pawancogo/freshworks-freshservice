# frozen_string_literal: true
require 'spec_helper'
RSpec.describe FreshPipe do
  describe '#job_tag' do
    context 'when args is a hash' do
      it 'retrieves the payload type from params' do
        assert_equal described_class.new.job_tag({params: {'payload_type' => 'sample'}}), 'sample'
      end

      it 'retrives the payload type from custom_payload_type' do
        assert_equal described_class.new.job_tag({custom_payload_type: 'sample1'}), 'sample1'
      end

      it 'fallback to default paylod type if both are not present' do
       assert_equal described_class.new.job_tag({}), :central_v2
     end
    end

    context 'when args is not a hash' do
      it 'retrieves the default payload type' do
        assert_equal described_class.new.job_tag([]), :central_v2
      end
    end

    context 'when args is nil' do
      it 'retrieves the default payload type' do
        assert_equal described_class.new.job_tag(nil), :central_v2
      end
    end
  end
end
