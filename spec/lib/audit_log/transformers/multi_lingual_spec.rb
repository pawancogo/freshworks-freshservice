# frozen_string_literal: true
require 'spec_helper'
load 'support/audit_log/multi_lingual_helper.rb'

RSpec.describe AuditLog::Transformers::MultiLingual do
  let(:klass) { AuditLog::Transformers::MultiLingual }

  context "multi_lingual" do

    before do
      allow_any_instance_of(Account).to receive(:current).and_return(@account.make_current)
    end

    it "transforms config create" do
      response = dummy_multi_lingual_response('create', 'french', 'service_catalog', nil)
      transformed = klass.new(response).transform
      expect(transformed[:changes].to_s).to include('Updated Service Catalog Translation')
      expect(transformed[:changes].to_s).to include('french')
    end

    it "transforms config update" do
      response = dummy_multi_lingual_response('update', 'french', 'service_catalog', nil)
      transformed = klass.new(response).transform
      expect(transformed[:changes].to_s).to include('Updated Service Catalog Translation')
      expect(transformed[:changes].to_s).to include('french')
    end

    it "transforms config delete" do
      response = dummy_multi_lingual_response('destroy', 'french', 'service_catalog', nil)
      transformed = klass.new(response).transform
      expect(transformed[:changes].to_s).to include('Deleted Service Catalog Translation')
      expect(transformed[:changes].to_s).to include('french')
    end

    it "shouldn't transforms invalid action" do
      response = dummy_multi_lingual_response('invalid', 'french', 'service_catalog', nil)
      transformed = klass.new(response).transform
      expect(transformed).to be(nil)
    end
  end
end
