# frozen_string_literal: true

require 'rspec'

RSpec.describe ZipGenerator do
  include PortalVersionsHelpers
  let(:zip_generator) { described_class.new }

  describe '#add_file' do
    it 'adds a file to the list of files to be zipped' do
      zip_generator.add_file('test_file', 'test_content')
      expect(zip_generator.instance_variable_get(:@files)).to include(%w[test_file test_content])
    end
  end

  describe '#generate_zip' do
    it 'generates a zip file containing the added files with .txt extension' do
      zip_generator.add_file('file1', 'content1')
      zip_generator.add_file('file2', 'content2')
      zip_content = zip_generator.generate_zip
      response_content = extract_files_from_zip(zip_content)
      expect(response_content).to eq({
        'file1.txt' => 'content1',
        'file2.txt' => 'content2'
      })
    end
  end
end
