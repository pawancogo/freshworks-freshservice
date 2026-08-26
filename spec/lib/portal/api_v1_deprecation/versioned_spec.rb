# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Portal::ApiV1Deprecation::Versioned do

  describe '#Api V1 Deprecation Ember' do
    context 'when content has v1 api' do
      it 'returns true for pages with api_v1_deprecation erm enable' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        params = { content: { pages: { portal_home: 'fs.com/itil/problems.json' }, template: {}}}
        expect(Portal::ApiV1Deprecation::Versioned.new(params: params).deprecated?).to be_truthy
      end

      it 'returns false for pages with api_v1_deprecation erm disable' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        params = { content: { pages: { portal_home: 'fs.com/itil/problems.json' }, template: {}}}
        expect(Portal::ApiV1Deprecation::Versioned.new(params: params).deprecated?).to be_falsey
      end

      it 'returns true for template with api_v1_deprecation erm enable' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        params = { content: { pages: {}, template: { layout: '\n\nfs.com/itil/problems.json', header: nil }}}
        expect(Portal::ApiV1Deprecation::Versioned.new(params: params).deprecated?).to be_truthy
      end

      it 'returns false for template with api_v1_deprecation erm disable' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        params = { content: { pages: {}, template: { layout: '\n\nfs.com/itil/problems.json' }}}
        expect(Portal::ApiV1Deprecation::Versioned.new(params: params).deprecated?).to be_falsey
      end
    end

    context 'when content do not has v1 api' do
      it 'returns false for pages with api_v1_deprecation erm enable' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        params = { content: { pages: { portal_home: 'fs.com/api/v2/problems' }, template: {}}}
        expect(Portal::ApiV1Deprecation::Versioned.new(params: params).deprecated?).to be_falsey
      end

      it 'returns false for template with api_v1_deprecation erm enable' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        params = { content: { pages: {}, template: { layout: '\n\nfs.com/api/v2/problems' }}}
        expect(Portal::ApiV1Deprecation::Versioned.new(params: params).deprecated?).to be_falsey
      end

      it 'returns false for pages with api_v1_deprecation erm disable' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        params = { content: { pages: { portal_home: 'fs.com/api/v2/problems' }, template: {}}}
        expect(Portal::ApiV1Deprecation::Versioned.new(params: params).deprecated?).to be_falsey
      end

      it 'returns false for template with api_v1_deprecation erm disable' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(false)
        params = { content: { pages: {}, template: { layout: '\n\nfs.com/api/v2/problems' }}}
        expect(Portal::ApiV1Deprecation::Versioned.new(params: params).deprecated?).to be_falsey
      end

      it 'raise error no content' do
        allow_any_instance_of(Account).to receive(:api_v1_deprecated_pc_feature?).and_return(true)
        expect(Portal::ApiV1Deprecation::Versioned.new(params: { content: {} }).deprecated?).to be_falsey
      end
    end
  end
end
