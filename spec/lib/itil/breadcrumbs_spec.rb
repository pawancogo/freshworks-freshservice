# frozen_string_literal: false
require 'spec_helper'

describe Itil::Breadcrumbs do
  it 'Check workspace breadcrumbs' do
    begin

      test_object = Object.new
      test_object.extend(Itil::Breadcrumbs)
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(true)
      allow_any_instance_of(Workspace).to receive(:logo_url).and_return('')
      allow(test_object).to receive(:current_account).and_return(Account.current)
      allow(test_object).to receive(:content_tag).and_return('')
      allow(test_object).to receive(:image_tag).and_return('')
      allow(test_object).to receive(:link_to).and_return('')
      test_object.safe_send(:generate_workspace_name)
    end
  end
  it 'Check workspace breadcrumbs with url' do
    begin

      test_object = Object.new
      test_object.extend(Itil::Breadcrumbs)
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(true)
      allow_any_instance_of(Workspace).to receive(:logo_url).and_return('/a/url')
      allow(test_object).to receive(:current_account).and_return(Account.current)
      allow(test_object).to receive(:content_tag).and_return('')
      allow(test_object).to receive(:image_tag).and_return('')
      allow(test_object).to receive(:link_to).and_return('')
      test_object.safe_send(:generate_workspace_name)
    end
  end
end
