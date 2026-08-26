# frozen_string_literal: true
require_relative '../../../spec_helper'
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

RSpec.describe InstanceManagement::Modules::DocumentTemplateConfiguration, type: :helper, instance_management: true do
  include DocumentGeneratorHelper

  it_should_behave_like :ConfigurationActions, {module_name: 'DocumentTemplateConfiguration', _partial_status: false, _dependencies: false, global: false}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it 'validate construct hyperlink & fallback url' do
    model = FactoryBot.build(:itil_department, account_id: Account.current.id, workspace_id: Account.current.workspaces.first.display_id)
    doc_temp_config = described_class.new

    expect(doc_temp_config.send("construct_hyperlink", model)).to eq "/ws/#{model.workspace_id}/a/admin/document-templates/#{model.id}/edit"

    expect(doc_temp_config.send("fallback_url", model.workspace_id)).to eq "/ws/#{model.workspace_id}/a/admin/document-templates"

  end

  private

  def successful_import_model(options = {attachment: true})
    @account = @source_account
    build_doc_template({name: options[:name], attachment: true, workspace_id: Workspace.current.display_id})
    @document
  end

  def expected_keys
    %i[name description state attachment placeholders pdf_attachment form]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def new_model_data_from_source
    @account = @source_account
    build_doc_template({attachment: true, workspace_id: Workspace.current.display_id})
    @document
  end

  def model_for_api_name(name = nil)
    successful_import_model({name: name, attachment: false})
  end

  def model_scoper
    Account.current.document_templates.where(workspace_id: Workspace.current.display_id)
  end

  def expect_api_name_result(target_model_hash, export_hash)
    [:attachment].each do |key|
      target_model_hash.delete(key)
      export_hash.delete(key)
    end
    expect(JsonCompare.get_diff(target_model_hash, export_hash)).to eq({})
  end

end
