# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Portal::CheckSpam::Versioned do

  describe '#content' do
    context 'when admin try to update portal' do
      it 'returns array of pages and template content' do
        params = { content: {template: {head: "<script>alert('dummy')</script>"}, pages: {home_page: '<h1>Welcome</h1>'} } }
        expect(Portal::CheckSpam::Versioned.new(params: params).content).to match(['<h1>Welcome</h1>', "<script>alert('dummy')</script>", ])
      end
    end
  end
end
