# frozen_string_literal: true
require 'spec_helper'

RSpec.describe DocumentGenerator::StoragePathResolver, type: :service do
  include Catalog::ItemHelper
  include ::TicketHelper
  include UsersHelper

  let(:account) { @account }
  let(:requester) { add_new_user(account, { name: 'John Smith', email: 'john@company.com' }) }
  let(:requested_for) { add_new_user(account, { name: 'Sarah Johnson', email: 'sarah@company.com' }) }
  let(:service_request) do
    sr = create_service_request({ requester_id: requester.id, requested_for_id: requested_for.id})
    sr.subject = 'New Laptop Request'
    sr.save!
    sr
  end
  let(:catalog_item) { create_service_item(create_service_category.id, { name: 'MacBook Pro' }) }
  let(:requested_item) { create_catalog_requested_item(service_request.id, catalog_item.id, 1) }
  let(:resolver) { described_class.new(requested_item) }

  before do
    account.make_current
  end

  describe '#initialize' do
    it 'sets the requested_item' do
      expect(resolver.requested_item).to eq(requested_item)
    end
  end

  describe '#resolve' do
    context 'when storage_path is blank' do
      it 'returns nil when input is nil' do
        expect(resolver.resolve(nil)).to be_nil
      end

      it 'returns empty string for empty string' do
        expect(resolver.resolve('')).to eq('')
      end

      it 'returns empty string for whitespace (strips leading/trailing spaces)' do
        expect(resolver.resolve('   ')).to eq('')
      end

      it 'returns empty string for tabs and newlines' do
        expect(resolver.resolve("\t\n  ")).to eq('')
      end

      it 'returns empty string for empty components' do
        expect(resolver.resolve('/   /   /')).to eq('')
      end
    end

    context 'with ticket placeholders' do
      it 'resolves ticket subject', testID: 'TC-61821498' do
        storage_path = 'Tickets/{{ticket.subject}}/documents'
        result = resolver.resolve(storage_path)
        expected_result = "Tickets/#{service_request.subject}/documents"
        expect(result).to eq(expected_result)
      end
    end

    context 'with multiple placeholders' do
      it 'resolves complex path with multiple placeholders' do
        storage_path = 'Requests/{{ticket.requester.name}}/{{ticket.subject}}'
        result = resolver.resolve(storage_path)
        expected_result = "Requests/#{service_request.requester.name}/#{service_request.subject}"
        expect(result).to eq(expected_result)
      end

      it 'resolves path with mixed placeholder types' do
        storage_path = '{{ticket.requester.email}}_{{ticket.subject}}'
        result = resolver.resolve(storage_path)
        expected_result = "#{service_request.requester.email}_#{service_request.subject}"
        expect(result).to eq(expected_result)
      end
    end

    context 'with no placeholders' do
      it 'returns the original path unchanged' do
        storage_path = 'Documents/static/path'
        result = resolver.resolve(storage_path)
        expect(result).to eq('Documents/static/path')
      end
    end

    context 'with invalid placeholders' do
      it 'leaves invalid placeholders unreplaced' do
        storage_path = 'Documents/{{invalid.field}}/{{ticket.requester.name}}'
        result = resolver.resolve(storage_path)
        expected_result = "Documents/#{service_request.requester.name}"
        expect(result).to eq(expected_result)
      end

      it 'with only one invalid placeholder' do
        storage_path = '{{invalid.field}}'
        result = resolver.resolve(storage_path)
        expect(result).to eq('')
      end
    end

    context 'error handling' do
      context 'with liquid syntax error' do
        it 'returns original path for malformed liquid' do
          storage_path = 'Documents/{{invalid liquid syntax'
          result = resolver.resolve(storage_path)
          expect(result).to eq(storage_path)
        end
      end

      context 'with standard error' do
        it 'returns original path for other errors' do
          storage_path = 'Documents/{{ticket.requester.name}}'
          allow(Liquid::Template).to receive(:parse).and_raise(StandardError, 'Test error')
          result = resolver.resolve(storage_path)
          expect(result).to eq(storage_path)
        end
      end
    end

    context 'with nil associations' do
      let(:service_request_without_requested_for) { create_service_request({ requester_id: requester.id, requested_for_id: nil }) }
      let(:requested_item_nil_for) { create_catalog_requested_item(service_request_without_requested_for.id, catalog_item.id, 1) }
      let(:resolver_nil_for) { described_class.new(requested_item_nil_for) }

      it 'handles nil requested_for gracefully', testID: 'TC-61821497' do
        storage_path = 'Requests/{{ticket.requester.name}}/For_{{ticket.requested_for.name}}'
        result = resolver_nil_for.resolve(storage_path)
        expected_result = "Requests/#{service_request_without_requested_for.requester.name}/For_"
        expect(result).to eq(expected_result)
      end
    end

    context 'path injection and sanitization' do
      context 'path traversal attacks' do
        it 'removes path traversal sequences (..)' do
          storage_path = 'Documents/../../etc/{{ticket.subject}}/passwd'
          result = resolver.resolve(storage_path)
          expect(result).not_to include('..')
          expected_result = "Documents/etc/#{service_request.subject}/passwd"
          expect(result).to eq(expected_result)
        end

        it 'removes multiple path traversal sequences' do
          storage_path = '../../../etc/passwd/{{ticket.requester.name}}'
          result = resolver.resolve(storage_path)
          expect(result).not_to include('..')
          expected_result = "etc/passwd/#{service_request.requester.name}"
          expect(result).to eq(expected_result)
        end

        it 'removes current directory references (.)' do
          storage_path = './Documents/./{{ticket.subject}}/./files'
          result = resolver.resolve(storage_path)
          expect(result).not_to match(%r{/\./})
          expected_result = "Documents/#{service_request.subject}/files"
          expect(result).to eq(expected_result)
        end
      end

      context 'absolute path prevention' do
        it 'removes leading slashes to prevent absolute paths' do
          storage_path = '/var/www/{{ticket.requester.name}}/files'
          result = resolver.resolve(storage_path)
          expect(result).not_to start_with('/')
          expected_result = "var/www/#{service_request.requester.name}/files"
          expect(result).to eq(expected_result)
        end

        it 'removes multiple leading slashes' do
          storage_path = '///root/{{ticket.subject}}'
          result = resolver.resolve(storage_path)
          expect(result).not_to start_with('/')
          expected_result = "root/#{service_request.subject}"
          expect(result).to eq(expected_result)
        end
      end

      context 'dangerous characters' do
        it 'removes null bytes' do
          storage_path = "Documents/\x00malicious/{{ticket.subject}}"
          result = resolver.resolve(storage_path)
          expect(result).not_to include("\x00")
          expected_result = "Documents/malicious/#{service_request.subject}"
          expect(result).to eq(expected_result)
        end

        it 'removes control characters' do
          storage_path = "Documents/\x01\x02\x03test/{{ticket.subject}}"
          result = resolver.resolve(storage_path)
          expect(result).not_to match(/[\x00-\x1f]/)
          expected_result = "Documents/test/#{service_request.subject}"
          expect(result).to eq(expected_result)
        end

        it 'removes dangerous special characters' do
          # Test characters that could break file systems or commands
          storage_path = 'Documents/<script>alert()</script>/{{ticket.subject}}'
          result = resolver.resolve(storage_path)
          expect(result).not_to include('<', '>')
        end

        it 'removes pipe and semicolon characters' do
          storage_path = 'Documents/file|command;rm/{{ticket.subject}}'
          result = resolver.resolve(storage_path)
          expect(result).not_to include('|', ';')
        end

        it 'removes question marks and asterisks (wildcard characters)' do
          storage_path = 'Documents/file*.txt?/{{ticket.subject}}'
          result = resolver.resolve(storage_path)
          expect(result).not_to include('*', '?')
        end
      end

      context 'backslash normalization' do
        it 'normalizes backslashes to forward slashes' do
          storage_path = 'Documents\\{{ticket.requester.name}}\\files'
          result = resolver.resolve(storage_path)
          expect(result).not_to include('\\')
          expected_result = "Documents/#{service_request.requester.name}/files"
          expect(result).to eq(expected_result)
        end

        it 'handles mixed slashes' do
          storage_path = 'Documents/{{ticket.requester.name}}\\files/{{ticket.subject}}'
          result = resolver.resolve(storage_path)
          expect(result).not_to include('\\')
          expected_result = "Documents/#{service_request.requester.name}/files/#{service_request.subject}"
          expect(result).to eq(expected_result)
        end
      end

      context 'multiple consecutive slashes' do
        it 'collapses multiple slashes into one using squeeze' do
          storage_path = 'Documents///{{ticket.subject}}//files'
          result = resolver.resolve(storage_path)
          expect(result).not_to match(%r{//})
          expected_result = "Documents/#{service_request.subject}/files"
          expect(result).to eq(expected_result)
        end

        it 'handles extreme cases with many slashes' do
          storage_path = 'Documents//////{{ticket.subject}}////////files'
          result = resolver.resolve(storage_path)
          expect(result).not_to match(%r{//})
          expected_result = "Documents/#{service_request.subject}/files"
          expect(result).to eq(expected_result)
        end
      end

      context 'hidden files prevention' do
        it 'removes leading dots from path components' do
          # This would create a hidden file/directory
          storage_path = 'Documents/.hidden/{{ticket.subject}}'
          result = resolver.resolve(storage_path)
          expected_result = "Documents/hidden/#{service_request.subject}"
          expect(result).to eq(expected_result)
        end

        it 'removes trailing dots from path components' do
          storage_path = 'Documents/test../{{ticket.subject}}'
          result = resolver.resolve(storage_path)
          expected_result = "Documents/test/#{service_request.subject}"
          expect(result).to eq(expected_result)
        end
      end

      context 'trailing slashes' do
        it 'removes trailing slashes' do
          storage_path = 'Documents/{{ticket.requester.name}}//'
          result = resolver.resolve(storage_path)
          expect(result).not_to end_with('/')
          expected_result = "Documents/#{service_request.requester.name}"
          expect(result).to eq(expected_result)
        end
      end

      context 'edge cases' do
        it 'handles empty path after sanitization' do
          storage_path = '../../..'
          result = resolver.resolve(storage_path)
          expect(result).to eq('')
        end

        it 'handles path with only dangerous characters' do
          storage_path = '<>:"|?*'
          result = resolver.resolve(storage_path)
          expect(result).to eq('')
        end

        it 'preserves legitimate special characters in names', testID: 'TC-61821532' do
          # Hyphens, underscores, and spaces should be preserved
          storage_path = 'Documents/My-Files_2024/{{ticket.subject}}'
          result = resolver.resolve(storage_path)
          expected_result = "Documents/My-Files_2024/#{service_request.subject}"
          expect(result).to eq(expected_result)
        end
      end
    end
  end
end
