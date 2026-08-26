# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Portal::CheckSpam::Default do

  describe '#content' do
    context 'when admin try to update portal' do
      it 'returns array of pages and template content' do
        params = { portal_template: {head: "<script>alert('dummy')</script>"} }
        expect(Portal::CheckSpam::Default.new(params: params).content).to match(["<script>alert('dummy')</script>"])
      end
    end
  end
end
