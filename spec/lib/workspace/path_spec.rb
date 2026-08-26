# frozen_string_literal: false
require 'spec_helper'

RSpec.describe Workspace::Path, type: :helper do
  include Workspace::Path

  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  class Request
    def initialize(host)
      @host = host
    end

    def host
      @host
    end
  end

  context 'Workspace webpath' do

    it 'should return true when esm enabled' do
      result = Workspace::Path::WebPath.new.matches?(Request.new(@account.full_domain))
      expect(result).to be(true)
    end

    it 'should return nil if account not present' do
      allow(Account).to receive(:fetch_by_full_domain).and_return(nil)
      result = Workspace::Path::WebPath.new.matches?(Request.new(@account.full_domain))
      expect(result).to be(true)
    end
  end
end
