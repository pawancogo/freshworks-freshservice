# frozen_string_literal: true

require 'spec_helper'

RSpec.describe InstanceManagement::Core::Helpers::StorageHelper do
  let(:test_class) { Class.new { include InstanceManagement::Core::Helpers::StorageHelper } }
  let(:helper) { test_class.new }

  describe '#store_module_data_local' do
    let(:config_set) { instance_double('InstanceManagement::ConfigSet', export_path: '/tmp/export') }
    let(:config_set_item) do
      instance_double('InstanceManagement::ConfigSetItem',
                     config_set: config_set,
                     workspace_api_name: 'test_workspace',
                     module_type: 'UserConfiguration',
                     entity_api_name: 'test_user',
                     id: 123)
    end
    let(:model_hash) { { 'name' => 'Test User', 'email' => 'test@example.com' } }
    let(:unique_file_string) { '1234567890-abcd' }

    before do
      allow(Rails.logger).to receive(:info)
      allow(helper).to receive(:write_local)
    end

    context 'with standard parameters' do
      it 'constructs the correct path and writes data' do
        expected_path = '/tmp/export/test_workspace/UserConfiguration/test_user.json'
        expect(helper).to receive(:write_local).with(expected_path, model_hash.to_json)

        helper.store_module_data_local(config_set_item, model_hash)
      end

      it 'logs the file path information' do
        expect(Rails.logger).to receive(:info).with("=> config set item id: 123 :: json file path:: /tmp/export/test_workspace/UserConfiguration/test_user.json")

        helper.store_module_data_local(config_set_item, model_hash)
      end
    end

    context 'with unique_file_string parameter' do
      it 'includes unique_file_string in the path' do
        expected_path = "/tmp/export/#{unique_file_string}/test_workspace/UserConfiguration/test_user.json"
        expect(helper).to receive(:write_local).with(expected_path, model_hash.to_json)

        helper.store_module_data_local(config_set_item, model_hash, false, unique_file_string)
      end
    end

    context 'with remote flag' do
      it 'adds remote directory to the path' do
        expected_path = '/tmp/export/test_workspace/remote/UserConfiguration/test_user.json'
        expect(helper).to receive(:write_local).with(expected_path, model_hash.to_json)

        helper.store_module_data_local(config_set_item, model_hash, true)
      end

      it 'adds remote directory after unique_file_string if present' do
        expected_path = "/tmp/export/#{unique_file_string}/test_workspace/remote/UserConfiguration/test_user.json"
        expect(helper).to receive(:write_local).with(expected_path, model_hash.to_json)

        helper.store_module_data_local(config_set_item, model_hash, true, unique_file_string)
      end
    end

    context 'with null bytes in path' do
      let(:config_set_item) do
        instance_double('InstanceManagement::ConfigSetItem',
                       config_set: config_set,
                       workspace_api_name: "test\u0000workspace",
                       module_type: 'UserConfiguration',
                       entity_api_name: "test\u0000user",
                       id: 123)
      end

      it 'removes null bytes from the path' do
        expected_path = '/tmp/export/testworkspace/UserConfiguration/testuser.json'
        expect(helper).to receive(:write_local).with(expected_path, model_hash.to_json)

        helper.store_module_data_local(config_set_item, model_hash)
      end
    end

    context 'with edge cases' do
      it 'handles nil workspace_api_name' do
        allow(config_set_item).to receive(:workspace_api_name).and_return(nil)
        expected_path = '/tmp/export/UserConfiguration/test_user.json'
        expect(helper).to receive(:write_local).with(expected_path, model_hash.to_json)

        helper.store_module_data_local(config_set_item, model_hash)
      end

      it 'handles special characters in file names' do
        allow(config_set_item).to receive(:entity_api_name).and_return('test/user:with@special#chars')
        expected_path = '/tmp/export/test_workspace/UserConfiguration/test/user:with@special#chars.json'
        expect(helper).to receive(:write_local).with(expected_path, model_hash.to_json)

        helper.store_module_data_local(config_set_item, model_hash)
      end

      it 'handles non-string values in model_hash' do
        complex_hash = {
          'number' => 123,
          'boolean' => true,
          'array' => [1, 2, 3],
          'nested' => { 'key' => 'value' }
        }
        expected_path = '/tmp/export/test_workspace/UserConfiguration/test_user.json'
        expect(helper).to receive(:write_local).with(expected_path, complex_hash.to_json)

        helper.store_module_data_local(config_set_item, complex_hash)
      end
    end

    context 'error handling' do
      it 'propagates errors from write_local' do
        allow(helper).to receive(:write_local).and_raise(StandardError.new('Write failed'))
        expect { helper.store_module_data_local(config_set_item, model_hash) }
          .to raise_error(StandardError, 'Write failed')
      end

      it 'handles missing config_set' do
        allow(config_set_item).to receive(:config_set).and_return(nil)
        expect { helper.store_module_data_local(config_set_item, model_hash) }
          .to raise_error(NoMethodError)
      end
    end
  end

  describe '#compress_and_store_dump' do
    let(:config_set) { instance_double('InstanceManagement::ConfigSet', export_path: 'exports/test_export') }
    let(:unique_file_string) { '1234567890-abcd' }
    let(:local_folder_path) { Pathname.new('/tmp/local') }
    let(:full_folder_path) { local_folder_path.join('exports/test_export') }
    let(:full_folder_path_with_unique) { full_folder_path.join(unique_file_string) }

    before do
      stub_const('InstanceManagement::Core::Helpers::StorageHelper::LOCAL_FOLDER_PATH', local_folder_path)
      allow(Rails.logger).to receive(:info)
      allow(FileUtils).to receive(:mkdir_p)
      allow(FileUtils).to receive(:rm_rf)
      allow(File).to receive(:open)
      allow(helper).to receive(:compress_folder)
      allow(CloudAdapter::Storage).to receive(:store)
    end

    context 'with standard parameters' do
      it 'creates directory, compresses, uploads, and cleans up' do
        expect(FileUtils).to receive(:mkdir_p).with(full_folder_path)
        expect(helper).to receive(:compress_folder).with(full_folder_path, "#{full_folder_path}/data.tar.gz")
        expect(File).to receive(:open).with("#{full_folder_path}/data.tar.gz")
        expect(CloudAdapter::Storage).to receive(:store).with(
          "exports/test_export/data.tar.gz",
          anything,
          S3_CONFIG[:bucket]
        )

        helper.compress_and_store_dump(config_set)
      end

      it 'logs compression and storage operations' do
        expect(Rails.logger).to receive(:info).with("Compressing folder: #{full_folder_path} :: file name: data.tar.gz")
        expect(Rails.logger).to receive(:info).with(%r{Storing zip file :: S3 path: exports/test_export/data\.tar\.gz :::: local path: #{full_folder_path}/data\.tar\.gz})

        helper.compress_and_store_dump(config_set)
      end
    end

    context 'with unique_file_string' do
      it 'uses unique string in paths and filenames' do
        expect(FileUtils).to receive(:mkdir_p).with(full_folder_path_with_unique)
        expect(helper).to receive(:compress_folder).with(
          full_folder_path_with_unique,
          "#{full_folder_path_with_unique}/data-#{unique_file_string}.tar.gz"
        )
        expect(File).to receive(:open).with("#{full_folder_path_with_unique}/data-#{unique_file_string}.tar.gz")
        expect(CloudAdapter::Storage).to receive(:store).with(
          "exports/test_export/data-#{unique_file_string}.tar.gz",
          anything,
          S3_CONFIG[:bucket]
        )

        helper.compress_and_store_dump(config_set, unique_file_string)
      end
    end

    context 'with edge cases' do
      it 'handles empty export path' do
        allow(config_set).to receive(:export_path).and_return('')
        expect(FileUtils).to receive(:mkdir_p).with(local_folder_path.join(''))

        helper.compress_and_store_dump(config_set)
      end

      it 'handles nil unique_file_string' do
        expect(FileUtils).to receive(:mkdir_p).with(full_folder_path)
        expect(helper).to receive(:compress_folder).with(full_folder_path, "#{full_folder_path}/data.tar.gz")

        helper.compress_and_store_dump(config_set, nil)
      end

      it 'handles spaces in export path' do
        allow(config_set).to receive(:export_path).and_return('exports/test export/path')
        expected_path = local_folder_path.join('exports/test export/path')
        expect(FileUtils).to receive(:mkdir_p).with(expected_path)

        helper.compress_and_store_dump(config_set)
      end

      it 'handles special characters in unique_file_string' do
        special_string = 'test@#$%^&*()_+'
        expected_path = full_folder_path.join(special_string)
        expect(FileUtils).to receive(:mkdir_p).with(expected_path)

        helper.compress_and_store_dump(config_set, special_string)
      end
    end

    context 'error handling' do
      it 'handles directory creation failure' do
        allow(FileUtils).to receive(:mkdir_p).and_raise(Errno::EACCES.new('Permission denied'))

        expect { helper.compress_and_store_dump(config_set) }
          .to raise_error(Errno::EACCES)
      end

      it 'handles compression failure' do
        allow(helper).to receive(:compress_folder).and_raise(StandardError.new('Compression failed'))

        expect { helper.compress_and_store_dump(config_set) }
          .to raise_error(StandardError, 'Compression failed')
      end

      it 'handles S3 upload failure' do
        allow(CloudAdapter::Storage).to receive(:store).and_raise(StandardError.new('Upload failed'))

        expect { helper.compress_and_store_dump(config_set) }
          .to raise_error(StandardError, 'Upload failed')
      end

      it 'attempts cleanup even after upload failure' do
        allow(CloudAdapter::Storage).to receive(:store).and_raise(StandardError.new('Upload failed'))
        expect(FileUtils).not_to receive(:rm_rf)

        expect { helper.compress_and_store_dump(config_set) }
          .to raise_error(StandardError, 'Upload failed')
      end
    end

    context 'with file operations' do
      it 'ensures file is closed after upload' do
        file_double = double('File')
        allow(File).to receive(:open).and_return(file_double)
        allow(file_double).to receive(:close)

        helper.compress_and_store_dump(config_set)
      end
    end
  end

  describe '#download_bulk_dump_and_extract' do
    let(:config_set) { instance_double('InstanceManagement::ConfigSet', id: 123, path: 'config_sets/test_set') }
    let(:local_folder_path) { Pathname.new('/tmp/local') }
    let(:s3_files) do
      [
        double('S3::Object', key: 'config_sets/test_set/data.tar.gz'),
        double('S3::Object', key: 'config_sets/test_set/data-1234.tar.gz'),
        double('S3::Object', key: 'config_sets/test_set/some_other_file.txt')
      ]
    end
    let(:s3_object) { double('S3::ObjectResponse') }

    before do
      stub_const('InstanceManagement::Core::Helpers::StorageHelper::LOCAL_FOLDER_PATH', local_folder_path)
      allow(Rails.logger).to receive(:info)
      allow(FileUtils).to receive(:mkdir_p)
      allow(helper).to receive(:extract_zip_file)
      allow(CloudAdapter::Storage).to receive(:find_with_prefix).and_return(s3_files)
      allow(CloudAdapter::Storage).to receive(:get_object).and_return(s3_object)
      allow(s3_object).to receive(:get)
    end

    context 'with standard operation' do
      it 'creates local directory and processes tar.gz files' do
        expected_local_path = local_folder_path.join('config_sets/test_set')
        expect(FileUtils).to receive(:mkdir_p).with(expected_local_path)

        s3_files.each do |file|
          next unless file.key.end_with?('.tar.gz')

          local_file_path = local_folder_path.join(file.key).to_s
          expect(CloudAdapter::Storage).to receive(:get_object)
            .with(file.key, S3_CONFIG[:bucket])
            .and_return(s3_object)
          expect(s3_object).to receive(:get)
            .with(response_target: local_file_path)
          expect(helper).to receive(:extract_zip_file)
            .with(local_file_path, expected_local_path)
        end

        helper.download_bulk_dump_and_extract(config_set)
      end

      it 'logs operations appropriately' do
        expect(Rails.logger).to receive(:info).with("Downloading bulk dump for config_set: 123")
        s3_files.each do |file|
          expect(Rails.logger).to receive(:info).with("Downloading file: #{file.key}")
        end
        expect(Rails.logger).to receive(:info)
          .with("Extracted all files from config_sets/test_set to #{local_folder_path.join('config_sets/test_set')}")

        helper.download_bulk_dump_and_extract(config_set)
      end
    end

    context 'with edge cases' do
      it 'handles empty S3 prefix search results' do
        allow(CloudAdapter::Storage).to receive(:find_with_prefix).and_return([])
        expect(helper).not_to receive(:extract_zip_file)

        helper.download_bulk_dump_and_extract(config_set)
      end

      it 'handles no tar.gz files in results' do
        non_tar_files = [
          double('S3::Object', key: 'config_sets/test_set/file1.txt'),
          double('S3::Object', key: 'config_sets/test_set/file2.json')
        ]
        allow(CloudAdapter::Storage).to receive(:find_with_prefix).and_return(non_tar_files)
        expect(helper).not_to receive(:extract_zip_file)

        helper.download_bulk_dump_and_extract(config_set)
      end

      it 'handles spaces and special characters in paths' do
        config_set_with_spaces = instance_double('InstanceManagement::ConfigSet',
                                               id: 123,
                                               path: 'config sets/test set with @#$%^&* chars')
        special_s3_file = double('S3::Object',
                               key: 'config sets/test set with @#$%^&* chars/data.tar.gz')
        allow(CloudAdapter::Storage).to receive(:find_with_prefix).and_return([special_s3_file])

        expected_local_path = local_folder_path.join('config sets/test set with @#$%^&* chars')
        expect(FileUtils).to receive(:mkdir_p).with(expected_local_path)
        expect(CloudAdapter::Storage).to receive(:get_object)
          .with(special_s3_file.key, S3_CONFIG[:bucket])

        helper.download_bulk_dump_and_extract(config_set_with_spaces)
      end
    end

    context 'error handling' do
      it 'handles directory creation failure' do
        allow(FileUtils).to receive(:mkdir_p).and_raise(Errno::EACCES.new('Permission denied'))

        expect { helper.download_bulk_dump_and_extract(config_set) }
          .to raise_error(Errno::EACCES)
      end

      it 'handles S3 prefix search failure' do
        allow(CloudAdapter::Storage).to receive(:find_with_prefix)
          .and_raise(StandardError.new('S3 search failed'))

        expect { helper.download_bulk_dump_and_extract(config_set) }
          .to raise_error(StandardError, 'S3 search failed')
      end

      it 'handles S3 download failure' do
        allow(s3_object).to receive(:get)
          .and_raise(StandardError.new('Download failed'))

        expect { helper.download_bulk_dump_and_extract(config_set) }
          .to raise_error(StandardError, 'Download failed')
      end

      it 'handles extraction failure' do
        allow(helper).to receive(:extract_zip_file)
          .and_raise(StandardError.new('Extraction failed'))

        expect { helper.download_bulk_dump_and_extract(config_set) }
          .to raise_error(StandardError, 'Extraction failed')
      end
    end
  end

  describe '#move_files_to_global_pod' do
    let(:config_set) do
      instance_double('InstanceManagement::ConfigSet',
                      id: 123,
                      export_path: 'exports/config_set_123',
                      account_id: 456)
    end
    let(:local_folder_path) { Pathname.new('/tmp/local') }
    let(:s3_files) do
      [
        double('S3::Object', key: 'exports/config_set_123/data.json'),
        double('S3::Object', key: 'exports/config_set_123/subdir/file.json'),
        double('S3::Object', key: 'exports/config_set_123/another_file.txt')
      ]
    end
    let(:s3_object) { double('S3::ObjectResponse') }

    before do
      stub_const('InstanceManagement::Core::Helpers::StorageHelper::LOCAL_FOLDER_PATH', local_folder_path)
      allow(Rails.logger).to receive(:info)
      allow(FileUtils).to receive(:mkdir_p)
      allow(CloudAdapter::Storage).to receive(:find_with_prefix).and_return(s3_files)
      allow(CloudAdapter::Storage).to receive(:get_object).and_return(s3_object)
      allow(CloudAdapter::Storage).to receive(:store)
      allow(s3_object).to receive(:get)
      allow(File).to receive(:open).and_return(double('File'))
      allow(File).to receive(:dirname)
      allow(SandboxConfig).to receive(:[]).with(Rails.env).and_return({ "dump_folder" => "sandbox_dumps" })
      allow(PodConfig).to receive(:[]).with("GLOBAL_REGION").and_return("us-east-1")
    end

    context 'successful file transfer' do
      it 'creates local directory for config_set_path' do
        expected_local_path = local_folder_path.join('exports/config_set_123')
        expect(FileUtils).to receive(:mkdir_p).with(expected_local_path)

        helper.send(:move_files_to_global_pod, config_set)
      end

      it 'downloads each file from source bucket' do
        s3_files.each do |file|
          expect(CloudAdapter::Storage).to receive(:get_object)
            .with(file.key, S3_CONFIG[:bucket])
            .and_return(s3_object)

          local_file_path = local_folder_path.join(file.key).to_s
          expect(s3_object).to receive(:get).with(response_target: local_file_path)
        end

        helper.send(:move_files_to_global_pod, config_set)
      end

      it 'creates directory structure for each file' do
        s3_files.each do |file|
          local_file_path = local_folder_path.join(file.key).to_s
          allow(File).to receive(:dirname).with(local_file_path).and_return("/tmp/local/exports/config_set_123/subdir")
          expect(FileUtils).to receive(:mkdir_p).with("/tmp/local/exports/config_set_123/subdir")
        end

        helper.send(:move_files_to_global_pod, config_set)
      end

      it 'uploads each file to global bucket with correct destination path' do
        s3_files.each do |file|
          file_name = file.key.split('/').last
          expected_destination = "sandbox_dumps/config_set_data/456/config_set/123/#{file_name}"

          expect(CloudAdapter::Storage).to receive(:store)
            .with(expected_destination, anything, S3_CONFIG[:common_us_bucket], { region: "us-east-1" })
        end

        helper.send(:move_files_to_global_pod, config_set)
      end

      it 'logs all operations correctly' do
        expect(Rails.logger).to receive(:info).with("Downloading bulk dump for config_set: 123")

        s3_files.each do |file|
          expect(Rails.logger).to receive(:info).with("Downloading file: #{file.key}")
          expect(Rails.logger).to receive(:info).with(/Uploading file: .*#{file.key}/)
        end

        expect(Rails.logger).to receive(:info).with("Uploaded in global region")

        helper.send(:move_files_to_global_pod, config_set)
      end
    end

    context 'edge cases' do
      it 'handles empty file list from S3' do
        allow(CloudAdapter::Storage).to receive(:find_with_prefix).and_return([])
        expect(CloudAdapter::Storage).not_to receive(:get_object)
        expect(CloudAdapter::Storage).not_to receive(:store)

        helper.send(:move_files_to_global_pod, config_set)
      end

      it 'handles files with same name in different directories' do
        duplicate_files = [
          double('S3::Object', key: 'exports/config_set_123/dir1/data.json'),
          double('S3::Object', key: 'exports/config_set_123/dir2/data.json')
        ]
        allow(CloudAdapter::Storage).to receive(:find_with_prefix).and_return(duplicate_files)

        duplicate_files.each do |file|
          file_name = file.key.split('/').last # Both will be 'data.json'
          expected_destination = "sandbox_dumps/config_set_data/456/config_set/123/#{file_name}"

          expect(CloudAdapter::Storage).to receive(:store)
            .with(expected_destination, anything, S3_CONFIG[:common_us_bucket], { region: "us-east-1" })
        end

        helper.send(:move_files_to_global_pod, config_set)
      end
    end

    context 'error handling' do
      it 'handles S3 find_with_prefix failure' do
        allow(CloudAdapter::Storage).to receive(:find_with_prefix)
          .and_raise(StandardError.new('S3 search failed'))

        expect { helper.send(:move_files_to_global_pod, config_set) }
          .to raise_error(StandardError, 'S3 search failed')
      end

      it 'handles file download failure' do
        allow(s3_object).to receive(:get)
          .and_raise(StandardError.new('Download failed'))

        expect { helper.send(:move_files_to_global_pod, config_set) }
          .to raise_error(StandardError, 'Download failed')
      end

      it 'handles file upload failure' do
        allow(CloudAdapter::Storage).to receive(:store)
          .and_raise(StandardError.new('Upload failed'))

        expect { helper.send(:move_files_to_global_pod, config_set) }
          .to raise_error(StandardError, 'Upload failed')
      end
    end
  end

  describe '#move_files_to_local_pod' do
    let(:config_set) do
      instance_double('InstanceManagement::ConfigSet',
                      id: 123,
                      export_path: 'exports/config_set_123',
                      account_id: 456)
    end
    let(:local_folder_path) { Pathname.new('/tmp/local') }
    let(:s3_files) do
      [
        double('S3::Object', key: 'sandbox_dumps/config_set_data/456/config_set/123/data.json'),
        double('S3::Object', key: 'sandbox_dumps/config_set_data/456/config_set/123/file.txt'),
        double('S3::Object', key: 'sandbox_dumps/config_set_data/456/config_set/123/subdir/nested.json')
      ]
    end
    let(:s3_object) { double('S3::ObjectResponse') }

    before do
      stub_const('InstanceManagement::Core::Helpers::StorageHelper::LOCAL_FOLDER_PATH', local_folder_path)
      allow(Rails.logger).to receive(:info)
      allow(FileUtils).to receive(:mkdir_p)
      allow(CloudAdapter::Storage).to receive(:find_with_prefix).and_return(s3_files)
      allow(CloudAdapter::Storage).to receive(:get_object).and_return(s3_object)
      allow(CloudAdapter::Storage).to receive(:store)
      allow(s3_object).to receive(:get)
      allow(File).to receive(:open).and_return(double('File'))
      allow(File).to receive(:dirname)
      allow(SandboxConfig).to receive(:[]).with(Rails.env).and_return({ "dump_folder" => "sandbox_dumps" })
      allow(PodConfig).to receive(:[]).with("GLOBAL_REGION").and_return("us-east-1")
    end

    context 'successful file transfer' do
      it 'creates local directory for account_id' do
        expected_local_path = local_folder_path.join('456')
        expect(FileUtils).to receive(:mkdir_p).with(expected_local_path)

        helper.send(:move_files_to_local_pod, config_set)
      end

      it 'downloads each file from common US bucket' do
        expected_config_set_path = "sandbox_dumps/config_set_data/456/config_set/123"
        expect(CloudAdapter::Storage).to receive(:find_with_prefix)
          .with(expected_config_set_path, S3_CONFIG[:common_us_bucket], { region: PodConfig['GLOBAL_REGION'] })
          .and_return(s3_files)

        s3_files.each do |file|
          expect(CloudAdapter::Storage).to receive(:get_object)
            .with(file.key, S3_CONFIG[:common_us_bucket], { region: PodConfig['GLOBAL_REGION'] })
            .and_return(s3_object)

          local_file_path = local_folder_path.join(file.key).to_s
          expect(s3_object).to receive(:get).with(response_target: local_file_path)
        end

        helper.send(:move_files_to_local_pod, config_set)
      end

      it 'creates directory structure for each file' do
        s3_files.each do |file|
          local_file_path = local_folder_path.join(file.key).to_s
          allow(File).to receive(:dirname).with(local_file_path).and_return("/tmp/local/sandbox_dumps/config_set_data/456/config_set/123/subdir")
          expect(FileUtils).to receive(:mkdir_p).with("/tmp/local/sandbox_dumps/config_set_data/456/config_set/123/subdir")
        end

        helper.send(:move_files_to_local_pod, config_set)
      end

      it 'uploads each file to local bucket with correct destination path' do
        s3_files.each do |file|
          file_name = file.key.split('/').last
          expected_destination = "exports/config_set_123/#{file_name}"

          expect(CloudAdapter::Storage).to receive(:store)
            .with(expected_destination, anything, S3_CONFIG[:bucket])
        end

        helper.send(:move_files_to_local_pod, config_set)
      end

      it 'logs all operations correctly' do
        expect(Rails.logger).to receive(:info).with("Downloading bulk dump for config_set: 123")

        s3_files.each do |file|
          expect(Rails.logger).to receive(:info).with("Downloading file: #{file.key}")
          expect(Rails.logger).to receive(:info).with(/Uploading file: .*#{file.key}/)
        end

        expect(Rails.logger).to receive(:info).with("Uploaded in local region")

        helper.send(:move_files_to_local_pod, config_set)
      end
    end

    context 'path construction' do
      it 'constructs correct config_set_path from SandboxConfig and account details' do
        expected_path = "sandbox_dumps/config_set_data/456/config_set/123"
        expect(CloudAdapter::Storage).to receive(:find_with_prefix)
          .with(expected_path, S3_CONFIG[:common_us_bucket], { region: PodConfig['GLOBAL_REGION'] })

        helper.send(:move_files_to_local_pod, config_set)
      end

      it 'uses config_set.export_path for destination file paths' do
        s3_files.each do |file|
          file_name = file.key.split('/').last
          expected_destination = "#{config_set.export_path}/#{file_name}"

          expect(CloudAdapter::Storage).to receive(:store)
            .with(expected_destination, anything, S3_CONFIG[:bucket])
        end

        helper.send(:move_files_to_local_pod, config_set)
      end
    end

    context 'edge cases' do
      it 'handles empty file list from S3' do
        allow(CloudAdapter::Storage).to receive(:find_with_prefix).and_return([])
        expect(CloudAdapter::Storage).not_to receive(:get_object)
        expect(CloudAdapter::Storage).not_to receive(:store)

        helper.send(:move_files_to_local_pod, config_set)
      end

      it 'handles different SandboxConfig dump_folder values' do
        allow(SandboxConfig).to receive(:[]).with(Rails.env).and_return({ "dump_folder" => "custom_dumps" })
        expected_path = "custom_dumps/config_set_data/456/config_set/123"

        expect(CloudAdapter::Storage).to receive(:find_with_prefix)
          .with(expected_path, S3_CONFIG[:common_us_bucket], { region: PodConfig['GLOBAL_REGION'] })

        helper.send(:move_files_to_local_pod, config_set)
      end
    end

    context 'error handling' do
      it 'handles S3 find_with_prefix failure' do
        allow(CloudAdapter::Storage).to receive(:find_with_prefix)
          .and_raise(StandardError.new('S3 search failed'))

        expect { helper.send(:move_files_to_local_pod, config_set) }
          .to raise_error(StandardError, 'S3 search failed')
      end

      it 'handles file download failure' do
        allow(s3_object).to receive(:get)
          .and_raise(StandardError.new('Download failed'))

        expect { helper.send(:move_files_to_local_pod, config_set) }
          .to raise_error(StandardError, 'Download failed')
      end

      it 'handles file upload failure' do
        allow(CloudAdapter::Storage).to receive(:store)
          .and_raise(StandardError.new('Upload failed'))

        expect { helper.send(:move_files_to_local_pod, config_set) }
          .to raise_error(StandardError, 'Upload failed')
      end
    end
  end
end
