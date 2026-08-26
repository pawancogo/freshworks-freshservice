# frozen_string_literal: true
require 'spec_helper'

describe Import::Freshservice::EsmFileUtil, type: :service do
  include WorkspaceHelper
  include FreshserviceImportHelper

  setup :activate_authlogic

  context "Freshservice Import File Extraction" do
    before(:each) do
      login_admin
    end

    it 'should esm extract global workspace' do
      allow(Paperclip).to receive(:io_adapters).and_return(IoAdaper.new)
      allow_any_instance_of(Account).to receive(:freshservice_import).and_return(IoAdaper.new)
      allow_any_instance_of(Workspace).to receive(:name).and_return(Workspace.global_workspace_name)
      tmpdir = Dir.mktmpdir
      test_file_path = "#{tmpdir}/test.xml"
      File.open(test_file_path, "wb") { |file| file.write(get_esm_itil_xml('release', 2, 1)) }
      zip_file_path = "#{tmpdir}/zippedfile.zip"
      Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
        zipfile.mkdir("IT")
        zipfile.mkdir(Workspace.global_workspace_name)
        ['IT', Workspace.global_workspace_name].each { |dir| zipfile.add("#{dir}/#{File.basename(test_file_path)}", test_file_path) }
      end
      test_instance = Object.new.extend(Import::Freshservice::EsmFileUtil)
      allow(test_instance).to receive(:get_zip_file).and_return(Zip::File.open(zip_file_path))
      result = test_instance.esm_extract_zip(Workspace.global_workspace_name)
      expect(result[:workspaces]).to include('IT', Workspace.global_workspace_name)
    ensure
      FileUtils.remove_dir(result[:base_dir], true)
      FileUtils.remove_dir(tmpdir, true)
    end

    it 'should esm extract global workspace' do
      allow(Paperclip).to receive(:io_adapters).and_return(IoAdaper.new)
      allow_any_instance_of(Account).to receive(:freshservice_import).and_return(IoAdaper.new)
      allow_any_instance_of(Workspace).to receive(:name).and_return(Workspace.global_workspace_name)
      allow(File).to receive(:exists?).and_return(true)
      tmpdir = Dir.mktmpdir
      test_file_path = "#{tmpdir}/test.xml"
      File.open(test_file_path, "wb") { |file| file.write(get_esm_itil_xml('release', 2, 1)) }
      zip_file_path = "#{tmpdir}/zippedfile.zip"
      Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
        zipfile.mkdir("IT")
        zipfile.mkdir(Workspace.global_workspace_name)
        ['IT', Workspace.global_workspace_name].each { |dir| zipfile.add("#{dir}/#{File.basename(test_file_path)}", test_file_path) }
      end
      test_instance = Object.new.extend(Import::Freshservice::EsmFileUtil)
      allow(test_instance).to receive(:get_zip_file).and_return(Zip::File.open(zip_file_path))
      result = test_instance.esm_extract_zip('IT')
      expect(result[:workspaces]).to be_nil
    ensure
      FileUtils.remove_dir(result[:base_dir], true)
      FileUtils.remove_dir(tmpdir, true)
    end

    it 'should throw error while extracting' do
      allow(Paperclip).to receive(:io_adapters).and_return(IoAdaper.new)
      allow_any_instance_of(Account).to receive(:freshservice_import).and_return(IoAdaper.new)
      test_instance = Object.new.extend(Import::Freshservice::EsmFileUtil)
      begin
        test_instance.esm_extract_zip('IT')
      rescue => e
        expect(e.message).should_not be_nil
      end
    end
  end

  class IoAdaper
    def for(args = nil)
      TestFile.new
    end
    def attachments
      Helpdesk::Attachment.create
      Helpdesk::Attachment.all
    end
  end
  class ZipFile
    def is_directory
      false
    end
  end
  class TestFile
    include FreshserviceImportHelper
    def read
      get_esm_itil_xml('release', 2, 1)
    end
    def original_filename
      'testzip'
    end
    def close
    end
    def unlink
    end
  end
end
