# frozen_string_literal: true

require_relative '../../document_generator_helper.rb'

RSpec.describe DocumentGenerator::DocxTable do
  include WorkspaceHelper
  include DocumentGeneratorHelper
  before { setup }

  def setup
    super
    @account.reload
    @agent.make_current
    @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current
  end

  it 'should get xml content when the zip file is empty will not set the xml content' do
    path = FileUtils.mkdir_p("#{Rails.root}/tmp/document_template/#{Account.current.id}")
    allow(Zip::File).to receive(:open).and_yield(double(glob: []))
    doc = DocumentGenerator::DocxTable.open_with_xml_content(path[0])
    expect(doc.instance_variable_get(:@xml_content)).not_to be_nil
  end

  it 'Job should generate document and send out attachment as a note' do
    xml_content = <<-XML
    <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
      <w:body>
        <w:p>
          <w:r>
            <w:t>{{placeholder}}</w:t>
          </w:r>
        </w:p>
      </w:body>
    </w:document>
    XML
    doc = Nokogiri::XML(xml_content)
    mock_paragraph_node = instance_double(Nokogiri::XML::Node)
    mock_text_node = instance_double(Nokogiri::XML::Node)
    allow(mock_text_node).to receive(:remove)
    allow(mock_paragraph_node).to receive(:at_xpath).and_return(mock_text_node)
    allow(mock_paragraph_node).to receive(:add_next_sibling)
    allow(doc).to receive(:at_xpath).with("//w:p[w:r/w:t[contains(text(), '{{placeholder}}')]]", anything).and_return(mock_paragraph_node)
    allow(Nokogiri::XML).to receive(:new).and_return(doc)
    table_block = '{% wordtable headers="[{"name":"asset_state_54","label":"Asset State"},{"name":"serial_number_54","label":"Serial Number"},{"name":"asset_tag","label":"Asset Tag"},{"name":"workspace_id","label":"Workspace"}]" collection="ticket.requester.assigned_assets" %} {% endwordtable %}"}'
    placeholder = '{{placeholder}}'
    ticket = { placeholder: 'placeholder_value' }
    DocumentGenerator::DocxTable.new(xml_content).add_table(table_block, placeholder, ticket)
  end

  it 'Job should generate document and send out attachment as a note' do
    xml_content = <<-XML
    <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
      <w:body>
        <w:p>
          <w:r>
            <w:t>{{placeholder}}</w:t>
          </w:r>
        </w:p>
      </w:body>
    </w:document>
    XML
    doc = Nokogiri::XML(xml_content)
    mock_paragraph_node = instance_double(Nokogiri::XML::Node)
    mock_text_node = instance_double(Nokogiri::XML::Node)
    allow(mock_text_node).to receive(:remove)
    allow(mock_paragraph_node).to receive(:at_xpath).and_return(mock_text_node)
    allow(mock_paragraph_node).to receive(:add_next_sibling)
    allow(doc).to receive(:at_xpath).and_return(mock_paragraph_node)
    allow(Nokogiri::XML).to receive(:new).and_return(doc)
    table_block = '{% wordtable headers="[{"name":"asset_state_54","label":"Asset State"},{"name":"serial_number_54","label":"Serial Number"},{"name":"asset_tag","label":"Asset Tag"},{"name":"workspace_id","label":"Workspace"}]" collection="ticket.requester.assigned_assets" %} {% endwordtable %}"}'
    placeholder = '{{placeholder}}'
    ticket = { placeholder: 'placeholder_value' }
    DocumentGenerator::DocxTable.new(xml_content).add_table(table_block, placeholder, ticket)
  end

  it 'Job should generate document and send out attachment as a note' do
    xml_content = <<-XML
    <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
      <w:body>
        <w:p>
          <w:r>
            <w:t>{{placeholder}}</w:t>
          </w:r>
        </w:p>
      </w:body>
    </w:document>
    XML
    doc = Nokogiri::XML(xml_content)
    mock_paragraph_node = instance_double(Nokogiri::XML::Node)
    mock_text_node = instance_double(Nokogiri::XML::Node)
    allow(mock_text_node).to receive(:remove)
    allow(mock_paragraph_node).to receive(:at_xpath).and_return(nil)
    allow(mock_paragraph_node).to receive(:add_next_sibling)
    allow(doc).to receive(:at_xpath).and_return(mock_paragraph_node)
    allow(Nokogiri::XML).to receive(:new).and_return(doc)
    table_block = '{% wordtable headers="[{"name":"asset_state_54","label":"Asset State"},{"name":"serial_number_54","label":"Serial Number"},{"name":"asset_tag","label":"Asset Tag"},{"name":"workspace_id","label":"Workspace"}]" collection="ticket.requester.assigned_assets" %} {% endwordtable %}"}'
    placeholder = 'nil'
    ticket = { placeholder: 'placeholder_value' }
    DocumentGenerator::DocxTable.new(xml_content).add_table(table_block, placeholder, ticket)
  end

end
