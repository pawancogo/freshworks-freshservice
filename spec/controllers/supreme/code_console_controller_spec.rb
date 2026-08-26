# frozen_string_literal: true
require 'spec_helper'

include SupremeConsoleWorkerMethods
describe Supreme::CodeConsoleController do
  Supreme::CodeConsoleController.skip_before_action :verify_signature, :check_freshops_subdomain

  it 'should not execute a LHM script in production' do
    args = {
      path: 'path',
      bucket_name: S3_CONFIG[:bucket]
    }
    allow(Rails.env).to receive(:production?).and_return(true)
    allow(CloudAdapter::Storage).to receive(:read).and_return("puts 'lhm.'")
    allow(CloudAdapter::Storage).to receive(:store)
    expected_hash = {id: args[:path], result: 'Execution Error', app_name: 'freshservice'}
    allow(Fdadmin::ApiCallsToInternalTools).to receive(:make_api_request_to_internal_tools).with(:get, expected_hash, :api_path, API_CONFIG_TOOLS[:domain]).and_return(expected_hash[:result])
    result = dynamic_rubyscript_evaluation(args)
    expect(response.status).to be_eql 200
    expect(result).to be_eql expected_hash[:result]
  end

  it 'should execute a non-LHM script' do
    args = {
      path: 'path',
      bucket_name: S3_CONFIG[:bucket],
      output_path: 'output_path'
    }
    allow(CloudAdapter::Storage).to receive(:read).and_return('puts 1')
    allow(CloudAdapter::Storage).to receive(:store)
    expected_hash = {id: args[:path], result: 'Code Executed', app_name: 'freshservice'}
    allow(Fdadmin::ApiCallsToInternalTools).to receive(:make_api_request_to_internal_tools).with(:get, expected_hash, :api_path, API_CONFIG_TOOLS[:domain]).and_return(expected_hash[:result])
    result = dynamic_rubyscript_evaluation(args)
    expect(response.status).to be_eql 200
    expect(result).to be_eql expected_hash[:result]
  end

  it 'should execute code with a valid freshops sub-domain' do
    post :execute_code, params: {}
    expect(response.status).to_not be_eql 404
  end

  it 'should not execute code with invalid freshops sub-domain' do
    host = request.host
    subdomain = host.split('.')[0]
    request.host = host.gsub(subdomain, 'abc')
    post :execute_code, params: {}
    expect(response.status).to be_eql 404
  end

  it 'should not execute a script which enqueues RemoveBusySetJobWorker' do
    args = {
      path: 'path',
      bucket_name: S3_CONFIG[:bucket]
    }
    allow(Rails.env).to receive(:production?).and_return(true)
    allow(CloudAdapter::Storage).to receive(:read).and_return('RemoveBusySetJobWorker')
    allow(CloudAdapter::Storage).to receive(:store)
    expected_hash = {id: args[:path], result: 'Execution Error', app_name: 'freshservice'}
    allow(Fdadmin::ApiCallsToInternalTools).to receive(:make_api_request_to_internal_tools).with(:get, expected_hash, :api_path, API_CONFIG_TOOLS[:domain]).and_return(expected_hash[:result])
    result = dynamic_rubyscript_evaluation(args)
    expect(response.status).to be_eql 200
    expect(result).to be_eql expected_hash[:result]
  end

  context 'when code_operation_type is read' do
    it 'should not execute code containing write operations' do
      args = {
        path: 'path',
        bucket_name: S3_CONFIG[:bucket],
        code_operation_type: 'read'
      }
      allow(CloudAdapter::Storage).to receive(:read).and_return('User.create(name: "test")')
      allow(CloudAdapter::Storage).to receive(:store)
      expected_hash = {id: args[:path], result: 'Execution Error', app_name: 'freshservice'}
      allow(Fdadmin::ApiCallsToInternalTools).to receive(:make_api_request_to_internal_tools).with(:get, expected_hash, :api_path, API_CONFIG_TOOLS[:domain]).and_return(expected_hash[:result])
      result = dynamic_rubyscript_evaluation(args)
      expect(response.status).to be_eql 200
      expect(result).to be_eql expected_hash[:result]
    end

    it 'should execute code without write operations' do
      args = {
        path: 'path',
        bucket_name: S3_CONFIG[:bucket],
        code_operation_type: 'read'
      }
      allow(CloudAdapter::Storage).to receive(:read).and_return('User.find_by(name: "test")')
      allow(CloudAdapter::Storage).to receive(:store)
      expected_hash = {id: args[:path], result: 'Code Executed', app_name: 'freshservice'}
      allow(Fdadmin::ApiCallsToInternalTools).to receive(:make_api_request_to_internal_tools).with(:get, expected_hash, :api_path, API_CONFIG_TOOLS[:domain]).and_return(expected_hash[:result])
      result = dynamic_rubyscript_evaluation(args)
      expect(response.status).to be_eql 200
      expect(result).to be_eql expected_hash[:result]
    end

    it 'should detect various write operations' do
      write_operations = [
        'User.create(name: "test")',
        'User.update_all(name: "test")',
        'User.increment!(:counter)',
        'User.touch',
        'ActiveRecord::Base.connection.execute("UPDATE users SET name = \'test\'")',
        'User.update_columns(name: "test")'
      ]

      write_operations.each do |code|
        args = {
          path: 'path',
          bucket_name: S3_CONFIG[:bucket],
          code_operation_type: 'read'
        }
        allow(CloudAdapter::Storage).to receive(:read).and_return(code)
        allow(CloudAdapter::Storage).to receive(:store)
        expected_hash = {id: args[:path], result: 'Execution Error', app_name: 'freshservice'}
        allow(Fdadmin::ApiCallsToInternalTools).to receive(:make_api_request_to_internal_tools).with(:get, expected_hash, :api_path, API_CONFIG_TOOLS[:domain]).and_return(expected_hash[:result])
        result = dynamic_rubyscript_evaluation(args)
        expect(response.status).to be_eql 200
        expect(result).to be_eql expected_hash[:result]
      end
    end
  end

  context 'when code_operation_type is not read' do
    it 'should execute code containing write operations' do
      args = {
        path: 'path',
        bucket_name: S3_CONFIG[:bucket],
        code_operation_type: 'write'
      }
      allow(CloudAdapter::Storage).to receive(:read).and_return('User.create(name: "test")')
      allow(CloudAdapter::Storage).to receive(:store)
      expected_hash = {id: args[:path], result: 'Code Executed', app_name: 'freshservice'}
      allow(Fdadmin::ApiCallsToInternalTools).to receive(:make_api_request_to_internal_tools).with(:get, expected_hash, :api_path, API_CONFIG_TOOLS[:domain]).and_return(expected_hash[:result])
      result = dynamic_rubyscript_evaluation(args)
      expect(response.status).to be_eql 200
      expect(result).to be_eql expected_hash[:result]
    end
  end

  context 'when code_operation_type is nil' do
    it 'should not execute code containing write operations (defaults to read-only)' do
      args = {
        path: 'path',
        bucket_name: S3_CONFIG[:bucket]
        # code_operation_type is intentionally nil
      }
      allow(CloudAdapter::Storage).to receive(:read).and_return('User.create(name: "test")')
      allow(CloudAdapter::Storage).to receive(:store)
      expected_hash = {id: args[:path], result: 'Execution Error', app_name: 'freshservice'}
      allow(Fdadmin::ApiCallsToInternalTools).to receive(:make_api_request_to_internal_tools).with(:get, expected_hash, :api_path, API_CONFIG_TOOLS[:domain]).and_return(expected_hash[:result])
      result = dynamic_rubyscript_evaluation(args)
      expect(response.status).to be_eql 200
      expect(result).to be_eql expected_hash[:result]
    end

    it 'should execute code without write operations (defaults to read-only)' do
      args = {
        path: 'path',
        bucket_name: S3_CONFIG[:bucket]
        # code_operation_type is intentionally nil
      }
      allow(CloudAdapter::Storage).to receive(:read).and_return('User.find_by(name: "test")')
      allow(CloudAdapter::Storage).to receive(:store)
      expected_hash = {id: args[:path], result: 'Code Executed', app_name: 'freshservice'}
      allow(Fdadmin::ApiCallsToInternalTools).to receive(:make_api_request_to_internal_tools).with(:get, expected_hash, :api_path, API_CONFIG_TOOLS[:domain]).and_return(expected_hash[:result])
      result = dynamic_rubyscript_evaluation(args)
      expect(response.status).to be_eql 200
      expect(result).to be_eql expected_hash[:result]
    end
  end

  describe 'GlobalSidekiqWorker enqueueing logic' do
    before do
      allow(GlobalSidekiqWorker).to receive(:enqueue)
    end

    context 'when code_operation_type is write' do
      it 'should enqueue without set_queue parameter' do
        post :execute_code, params: { code_operation_type: 'write' }

        expect(GlobalSidekiqWorker).to have_received(:enqueue).with(
          SupremeConsoleWorker,
          hash_not_including(:set_queue)
        )
      end
    end

    context 'when code_operation_type is not write' do
      it 'should enqueue with set_queue parameter for read operations' do
        post :execute_code, params: { code_operation_type: 'read' }

        expect(GlobalSidekiqWorker).to have_received(:enqueue).with(
          SupremeConsoleWorker,
          hash_including(set_queue: :code_console_execution_read_only)
        )
      end

      it 'should enqueue with set_queue parameter when code_operation_type is nil' do
        post :execute_code, params: {}

        expect(GlobalSidekiqWorker).to have_received(:enqueue).with(
          SupremeConsoleWorker,
          hash_including(set_queue: :code_console_execution_read_only)
        )
      end

      it 'should enqueue with set_queue parameter for any non-write value' do
        post :execute_code, params: { code_operation_type: 'execute' }

        expect(GlobalSidekiqWorker).to have_received(:enqueue).with(
          SupremeConsoleWorker,
          hash_including(set_queue: :code_console_execution_read_only)
        )
      end
    end
  end

  describe 'Write operation detection methods' do
    let(:test_worker) { Class.new { include SupremeConsoleWorkerMethods }.new }

    describe '#detect_write_operations_in_code' do
      context 'when code contains interpolation (#{})' do
        it 'should preserve code with interpolation' do
          code = 'puts "User #{operation} started"'
          result = test_worker.send(:detect_write_operations_in_code, code)
          expect(result).to be false
        end

        it 'should handle interpolation with write operations in strings' do
          code = 'puts "User #{operation} started"; User.find_by(name: "test")'
          result = test_worker.send(:detect_write_operations_in_code, code)
          expect(result).to be false
        end
      end

      context 'when code does not contain interpolation' do
        it 'should call remove_string_literals and detect actual write operations' do
          code = 'User.create(name: "test")'
          expect(test_worker).to receive(:remove_string_literals).with(code).and_return('User.create(name: "test")')
          result = test_worker.send(:detect_write_operations_in_code, code)
          expect(result).to be true
        end

        it 'should call remove_string_literals and not detect write operations in cleaned code' do
          code = 'puts "User.create operation started"'
          expect(test_worker).to receive(:remove_string_literals).with(code).and_return('')
          result = test_worker.send(:detect_write_operations_in_code, code)
          expect(result).to be false
        end

        it 'should handle mixed content with logger statements' do
          code = 'puts "Start"; User.create(name: "test"); puts "End"'
          expect(test_worker).to receive(:remove_string_literals).with(code).and_return('User.create(name: "test")')
          result = test_worker.send(:detect_write_operations_in_code, code)
          expect(result).to be true
        end
      end

      context 'when checking for write operations in cleaned code' do
        it 'should detect User.create operation' do
          code = 'User.create(name: "test")'
          allow(test_worker).to receive(:remove_string_literals).and_return(code)
          result = test_worker.send(:detect_write_operations_in_code, code)
          expect(result).to be true
        end

        it 'should detect User.update_all operation' do
          code = 'User.update_all(name: "test")'
          allow(test_worker).to receive(:remove_string_literals).and_return(code)
          result = test_worker.send(:detect_write_operations_in_code, code)
          expect(result).to be true
        end

        it 'should detect multiple write operations' do
          code = 'User.create(name: "test"); User.update_all(name: "test")'
          allow(test_worker).to receive(:remove_string_literals).and_return(code)
          result = test_worker.send(:detect_write_operations_in_code, code)
          expect(result).to be true
        end

        it 'should detect ActiveRecord connection operations' do
          code = 'ActiveRecord::Base.connection.execute("UPDATE users SET name = \'test\'")'
          allow(test_worker).to receive(:remove_string_literals).and_return(code)
          result = test_worker.send(:detect_write_operations_in_code, code)
          expect(result).to be true
        end

        it 'should detect Rails schema operations' do
          code = 'add_column :users, :new_field, :string'
          allow(test_worker).to receive(:remove_string_literals).and_return(code)
          result = test_worker.send(:detect_write_operations_in_code, code)
          expect(result).to be true
        end

        it 'should detect Redis operations' do
          code = 'Redis.new.set("key", "value")'
          allow(test_worker).to receive(:remove_string_literals).and_return(code)
          result = test_worker.send(:detect_write_operations_in_code, code)
          expect(result).to be true
        end

        it 'should not detect read operations' do
          code = 'User.find_by(name: "test")'
          allow(test_worker).to receive(:remove_string_literals).and_return(code)
          result = test_worker.send(:detect_write_operations_in_code, code)
          expect(result).to be false
        end

        it 'should not detect simple variable assignments' do
          code = 'name = "test"; age = 25'
          allow(test_worker).to receive(:remove_string_literals).and_return(code)
          result = test_worker.send(:detect_write_operations_in_code, code)
          expect(result).to be false
        end
      end
    end

    describe '#remove_string_literals' do
      context 'when code contains interpolation (#{})' do
        it 'should return code unchanged when interpolation is present' do
          code = 'puts "User #{operation} started"'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq(code)
        end

        it 'should return code unchanged for complex interpolation' do
          code = 'message = "Processing #{operation_type} for user #{user_id}"'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq(code)
        end

        it 'should return code unchanged for interpolation with method calls' do
          code = 'puts "Status: #{get_status}"'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq(code)
        end
      end

      context 'when removing Rails.logger statements' do
        it 'should remove Rails.logger.info statements' do
          code = 'Rails.logger.info("User.create operation started")'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should remove Rails.logger.debug statements' do
          code = 'Rails.logger.debug("Processing update request")'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should remove Rails.logger.error statements' do
          code = 'Rails.logger.error("Failed to execute delete")'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should remove Rails.logger.warn statements' do
          code = 'Rails.logger.warn("About to perform save")'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should remove Rails.logger statements with underscores' do
          code = 'Rails.logger.info("Processing request")'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end
      end

      context 'when removing generic logger statements' do
        it 'should remove logger.info statements' do
          code = 'logger.info("User.create operation started")'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should remove logger.debug statements' do
          code = 'logger.debug("Processing update request")'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should remove logger.error statements' do
          code = 'logger.error("Failed to execute delete")'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should remove logger statements with underscores' do
          code = 'logger.info("Processing request")'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end
      end

      context 'when removing puts statements' do
        it 'should remove puts statements with parentheses' do
          code = 'puts("User.create operation started")'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should remove puts statements with single quotes' do
          code = 'puts(\'Processing update request\')'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should remove puts statements with multiple parameters' do
          code = 'puts("Start", "Middle", "End")'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end
      end

      context 'when removing print statements' do
        it 'should remove print statements with parentheses' do
          code = 'print("save operation pending")'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should remove print statements with single quotes' do
          code = 'print(\'Processing request\')'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should remove print statements with complex content' do
          code = 'print("Status: #{status}, Operation: #{operation}")'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq(code)
        end
      end

      context 'when removing p statements' do
        it 'should remove p statements with parentheses' do
          code = 'p("debug info")'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should remove p statements with single quotes' do
          code = 'p(\'debug message\')'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should remove p statements with complex content' do
          code = 'p("Debug: #{variable}, Value: #{value}")'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq(code)
        end
      end

      context 'when removing logger statements without parentheses' do
        it 'should remove puts without parentheses' do
          code = 'puts "User.create operation started"'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should remove puts without parentheses with single quotes' do
          code = 'puts \'Processing update request\''
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should remove print without parentheses' do
          code = 'print "About to perform delete"'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should remove p without parentheses' do
          code = 'p "save operation pending"'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should remove statements with semicolons' do
          code = 'puts "Start"; puts "Middle"; puts "End"'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('; ; ')
        end

        it 'should remove statements with newlines' do
          code = "puts 'First line'\nputs 'Second line'"
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq("\n")
        end
      end

      context 'when preserving legitimate code' do
        it 'should preserve variable assignments' do
          code = 'name = "test"; age = 25'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq(code)
        end

        it 'should preserve method calls' do
          code = 'User.find_by(name: "test")'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq(code)
        end

        it 'should preserve hash definitions' do
          code = 'config = { name: "test", type: "user" }'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq(code)
        end

        it 'should preserve SQL strings' do
          code = 'sql = "SELECT * FROM users WHERE id = ?"'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq(code)
        end

        it 'should preserve class definitions' do
          code = 'class User < ApplicationRecord; end'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq(code)
        end

        it 'should preserve method definitions' do
          code = 'def process_data; puts "Processing"; end'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('def process_data; ; end')
        end
      end

      context 'when handling complex scenarios' do
        it 'should remove multiple logger statements' do
          code = 'puts "Start"; logger.info("Middle"); puts "End"'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('; ; ')
        end

        it 'should preserve code between logger statements' do
          code = 'puts "Start"; User.find_by(name: "test"); puts "End"'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('; User.find_by(name: "test"); ')
        end

        it 'should handle mixed content correctly' do
          code = 'puts "Debug"; name = "test"; logger.info("Info"); age = 25'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('; name = "test"; ; age = 25')
        end

        it 'should handle code with multiple semicolons' do
          code = 'puts "First"; name = "test"; puts "Second"; age = 25; puts "Third"'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('; name = "test"; ; age = 25; ')
        end

        it 'should handle code with newlines' do
          code = "puts 'First line'\nname = 'test'\nputs 'Second line'\nage = 25"
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq("\nname = 'test'\n\nage = 25")
        end
      end

      context 'when handling edge cases' do
        it 'should handle empty code' do
          code = ''
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should handle code with only logger statements' do
          code = 'puts "Hello"'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should handle code with only legitimate statements' do
          code = 'User.find_by(name: "test")'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq(code)
        end

        it 'should handle code with special characters' do
          code = 'puts "Special chars: !@#$%^&*()"'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end

        it 'should handle code with numbers and symbols' do
          code = 'puts "Count: 123, Symbol: @test"'
          result = test_worker.send(:remove_string_literals, code)
          expect(result).to eq('')
        end
      end
    end
  end
end
