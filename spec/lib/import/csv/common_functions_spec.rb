# frozen_string_literal: true
require 'rails_helper'
class TestCommonFunctions
  include Import::Csv::CommonFunctions
  def initialize(params = {})
    super(params)
  end
end

RSpec.describe Import::Csv::CommonFunctions do
  let(:item) { double('Item', id: 1, import_id: 56789, attachments: double('AttachmentRelation')) }
  let(:attachments) { 'https://example.com/file1.txt, https://example.com/file2.txt' }
  let(:filenames) { 'file1.txt, file2.txt' }
  let(:attachment_username) { 'dummy_user' }
  let(:attachment_password) { 'dummy_password' }
  let(:workspace_name) { 'test_workspace' }
  let(:workspace) { double('Workspace', name: workspace_name) }

  let(:workspace_id) { 123 }

  let(:common_functions) do
    TestCommonFunctions.new(
      model_field: {},
      custom_field: {},
      csv_row: {},
      type_of_import: 'ticket',
      attachment_limit: nil,
      workspace_id: workspace_id,
      username: attachment_username,
      password: attachment_password
    )
  end

  before do
    allow(SidekiqWorker).to receive(:enqueue)
    allow(item.attachments).to receive(:find_by).and_return(nil)
    allow(Workspace).to receive(:find_by).with(display_id: workspace_id).and_return(workspace)
  end

  it 'fetches the correct workspace name when the workspace exists' do
    expect(common_functions.get_workspace_name).to eq(workspace_name)
    expect(Workspace).to have_received(:find_by).with(display_id: workspace_id)
  end

  it 'returns nil if workspace is not found' do
    allow(Workspace).to receive(:find_by).with(display_id: workspace_id).and_return(nil)
    expect(common_functions.get_workspace_name).to be_nil
  end

  it 'returns nil if workspace_id is invalid' do
    common_functions.instance_variable_set(:@workspace_id, -1)
    allow(Workspace).to receive(:find_by).with(display_id: -1).and_return(nil)
    expect(common_functions.get_workspace_name).to be_nil
  end
end
