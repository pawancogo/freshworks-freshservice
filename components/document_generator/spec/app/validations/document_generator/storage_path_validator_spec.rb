# frozen_string_literal: true

require 'rails_helper'

RSpec.describe DocumentGenerator::StoragePathValidator, type: :validator do
  let(:validator) { described_class.new }

  describe '#validate_storage_path' do
    context 'when storage path is valid' do
      it 'returns success for simple path' do
        result = validator.validate_storage_path('Documents/ValidFolder')
        expect(result).to be_success
      end

      it 'returns success for path with supported placeholders' do
        result = validator.validate_storage_path('Documents/{{ticket.requester.last_name}}/Files')
        expect(result).to be_success
      end

      it 'returns success for path with multiple supported placeholders' do
        result = validator.validate_storage_path('{{ticket.requester.name}}/{{ticket.requester.name}}/Files')
        expect(result).to be_success
      end

      it 'returns success for path with hyphens and underscores' do
        result = validator.validate_storage_path('My-Files_2024/Valid-Folder_Name')
        expect(result).to be_success
      end

      it 'returns success for nested path structure' do
        result = validator.validate_storage_path('Projects/2024/{{ticket.requester.last_name}}/Documents')
        expect(result).to be_success
      end

      it 'returns success for path with numbers' do
        result = validator.validate_storage_path('Folder123/SubFolder456')
        expect(result).to be_success
      end
    end

    context 'when storage path is blank' do
      it 'returns failure for empty string' do
        result = validator.validate_storage_path('')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_blank)
        expect(result.errors.first.details).to eq('Storage path cannot be blank')
      end

      it 'returns failure for nil' do
        result = validator.validate_storage_path(nil)
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_blank)
        expect(result.errors.first.details).to eq('Storage path cannot be blank')
      end

      it 'returns failure for whitespace only' do
        result = validator.validate_storage_path('   ')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_blank)
        expect(result.errors.first.details).to eq('Storage path cannot be blank')
      end
    end

    context 'when storage path contains unsupported placeholders' do
      it 'returns failure for unsupported placeholder' do
        result = validator.validate_storage_path('Documents/{{user.department}}/Files')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:unsupported_placeholders)
        expect(result.errors.first.details).to include('user.department')
      end

      it 'returns failure for multiple unsupported placeholders' do
        result = validator.validate_storage_path('{{user.department}}/{{asset.name}}/Files')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:unsupported_placeholders)
        expect(result.errors.first.details).to include('user.department')
        expect(result.errors.first.details).to include('asset.name')
      end

      it 'returns failure for mix of supported and unsupported placeholders' do
        result = validator.validate_storage_path('{{ticket.requester.last_name}}/{{user.department}}/Files')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:unsupported_placeholders)
        expect(result.errors.first.details).to include('user.department')
        expect(result.errors.first.details).not_to include('ticket.requester.last_name')
      end

      it 'returns failure for completely invalid placeholder' do
        result = validator.validate_storage_path('Documents/{{invalid_field}}/Files')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:unsupported_placeholders)
        expect(result.errors.first.details).to include('invalid_field')
      end

      it 'returns failure for placeholder with liquid filter that is unsupported' do
        result = validator.validate_storage_path('Documents/{{user.name | upcase}}/Files')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:unsupported_placeholders)
      end

      it 'should not allow supported placeholder with liquid filter' do
        result = validator.validate_storage_path('Documents/{{ticket.requester.last_name | upcase}}/Files')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:unsupported_placeholders)
      end

      it 'should not reevaluate supported_placeholder_expressions if already evaluated' do
        allow(validator).to receive(:@supported_expressions).and_return(['ticket.requester.last_name'])
        result = validator.validate_storage_path('{{ticket.requester.last_name}}/{{user.department}}/Files')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:unsupported_placeholders)
      end
    end

    context 'when storage path contains forbidden characters' do
      it "returns failure for forbidden character: ':' " do
        result = validator.validate_storage_path('Documents/Invalid:Folder')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_restricted_characters)
      end

      it "returns failure for forbidden character: ';' " do
        result = validator.validate_storage_path('Documents/Invalid;Folder')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_restricted_characters)
      end

      it "returns failure for forbidden character: '*' " do
        result = validator.validate_storage_path('Documents/Invalid*Folder')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_restricted_characters)
      end

      it "returns failure for forbidden character: '?' " do
        result = validator.validate_storage_path('Documents/Invalid?Folder')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_restricted_characters)
      end

      it "returns failure for forbidden character: '\"' " do
        result = validator.validate_storage_path('Documents/Invalid\"Folder')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_restricted_characters)
      end

      it "returns failure for forbidden character: '<' " do
        result = validator.validate_storage_path('Documents/Invalid<Folder')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_restricted_characters)
      end

      it "returns failure for forbidden character: '>' " do
        result = validator.validate_storage_path('Documents/Invalid>Folder')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_restricted_characters)
      end

      it "returns failure for forbidden character: '|' " do
        result = validator.validate_storage_path('Documents/Invalid|Folder')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_restricted_characters)
      end

      it "returns failure for forbidden character: '\\' " do
        result = validator.validate_storage_path('Documents/Invalid\Folder')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_restricted_characters)
      end

      it 'returns failure for multiple forbidden characters' do
        result = validator.validate_storage_path('Documents/Invalid:Folder;With*Multiple?Chars')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_restricted_characters)
      end
    end

    context 'when storage path starts with invalid characters' do
      it 'returns failure for path starting with tilde' do
        result = validator.validate_storage_path('Documents/~InvalidFolder')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_restricted_characters)
        expect(result.errors.first.details).to include("'~' at the beginning of folder name")
      end

      it 'returns failure for path starting with dot' do
        result = validator.validate_storage_path('Documents/.InvalidFolder')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_restricted_characters)
        expect(result.errors.first.details).to include("'.' at the beginning of folder name")
      end
    end

    context 'when storage path ends with invalid characters' do
      it 'returns failure for path ending with tilde' do
        result = validator.validate_storage_path('Documents/InvalidFolder~')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_restricted_characters)
        expect(result.errors.first.details).to include("'~' at the end of folder name")
      end

      it 'returns failure for path ending with dot' do
        result = validator.validate_storage_path('Documents/InvalidFolder.')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_restricted_characters)
        expect(result.errors.first.details).to include("'.' at the end of folder name")
      end
    end

    context 'when storage path has multiple validation issues' do
      it 'returns failure with multiple error details' do
        result = validator.validate_storage_path('Documents/Invalid:Folder~/Bad*Name.')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_restricted_characters)
        details = result.errors.first.details
        expect(details).to include(':')
        expect(details).to include("'~' at the end of folder name")
        expect(details).to include("'.' at the end of folder name")
      end

      it 'returns failure for complex invalid path' do
        result = validator.validate_storage_path('~Invalid:Path;With*Multiple?Issues.')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_restricted_characters)
        details = result.errors.first.details
        expect(details).to include("'~' at the beginning of folder name")
        expect(details).to include("'.' at the end of folder name")
        expect(details).to include(':')
        expect(details).to include(';')
        expect(details).to include('*')
        expect(details).to include('?')
      end
    end

    context 'edge cases' do
      it 'handles path with only placeholders' do
        result = validator.validate_storage_path('{{ticket.requester.name}}/{{ticket.requester.last_name}}')
        expect(result).to be_success
      end

      it 'handles path with mixed valid and invalid parts' do
        result = validator.validate_storage_path('ValidFolder/Invalid:Folder/AnotherValid')
        expect(result).to be_failure
        expect(result.errors.first.code).to eq(:storage_path_restricted_characters)
        expect(result.errors.first.details).to include(':')
      end

      it 'handles single character folder names' do
        result = validator.validate_storage_path('A/B/C')
        expect(result).to be_success
      end

      it 'handles very long folder names' do
        long_name = 'A' * 100
        result = validator.validate_storage_path("Documents/#{long_name}")
        expect(result).to be_success
      end
    end
  end

  describe '#sanitize_storage_path' do
    context 'when folder names have leading/trailing spaces' do
      it 'trims spaces from folder names' do
        result = validator.sanitize_storage_path('  Documents  /  Folder1  ')
        expect(result).to eq('Documents/Folder1')
      end

      it 'trims spaces from nested folders' do
        result = validator.sanitize_storage_path(' Folder1 / Folder2 / Folder3 ')
        expect(result).to eq('Folder1/Folder2/Folder3')
      end

      it 'trims spaces but preserves internal spaces in folder names' do
        result = validator.sanitize_storage_path('  My Documents  /  User Files  ')
        expect(result).to eq('My Documents/User Files')
      end
    end

    context 'when path contains placeholders' do
      it 'preserves placeholders while trimming spaces' do
        result = validator.sanitize_storage_path('  Documents  / {{ticket.requester.name}} /  Files  ')
        expect(result).to eq('Documents/{{ticket.requester.name}}/Files')
      end

      it 'handles placeholders at the beginning and end' do
        result = validator.sanitize_storage_path('  {{ticket.requester.name}}  /  Documents  / {{ticket.requester.last_name}}  ')
        expect(result).to eq('{{ticket.requester.name}}/Documents/{{ticket.requester.last_name}}')
      end

      it 'preserves multiple placeholders in single folder name' do
        result = validator.sanitize_storage_path('  {{year}} - {{month}}  /  Files  ')
        expect(result).to eq('{{year}} - {{month}}/Files')
      end

      it 'handles placeholders with spaces inside' do
        result = validator.sanitize_storage_path('  Documents  / {{ticket.requester.last_name}}  / {{ticket.requester.name}}  ')
        expect(result).to eq('Documents/{{ticket.requester.last_name}}/{{ticket.requester.name}}')
      end

      it 'handles folder names with text and placeholders' do
        result = validator.sanitize_storage_path('  SR-{{ticket.requester.last_name}}  /  Documents  ')
        expect(result).to eq('SR-{{ticket.requester.last_name}}/Documents')
      end
    end

    context 'when path has no spaces' do
      it 'returns the path unchanged' do
        result = validator.sanitize_storage_path('Documents/Folder1/Folder2')
        expect(result).to eq('Documents/Folder1/Folder2')
      end

      it 'handles path with placeholders unchanged' do
        result = validator.sanitize_storage_path('Documents/{{ticket.requester.last_name}}/Files')
        expect(result).to eq('Documents/{{ticket.requester.last_name}}/Files')
      end
    end

    context 'when path is blank' do
      it 'returns empty string for empty input' do
        result = validator.sanitize_storage_path('')
        expect(result).to eq('')
      end

      it 'returns nil for nil input' do
        result = validator.sanitize_storage_path(nil)
        expect(result).to be_nil
      end
    end

    context 'edge cases' do
      it 'handles single folder with spaces' do
        result = validator.sanitize_storage_path('  Documents  ')
        expect(result).to eq('Documents')
      end

      it 'handles path with only spaces between slashes' do
        result = validator.sanitize_storage_path('   /   /   ')
        expect(result).to eq('//')
      end

      it 'handles multiple consecutive spaces' do
        result = validator.sanitize_storage_path('    Documents    /    Files    ')
        expect(result).to eq('Documents/Files')
      end

      it 'handles tabs and other whitespace characters' do
        result = validator.sanitize_storage_path("\tDocuments\t/\tFiles\t")
        expect(result).to eq('Documents/Files')
      end

      it 'handles very long paths with spaces' do
        result = validator.sanitize_storage_path('  Folder1  /  Folder2  /  Folder3  /  Folder4  /  Folder5  ')
        expect(result).to eq('Folder1/Folder2/Folder3/Folder4/Folder5')
      end
    end
  end

  describe 'private methods' do
    describe '#current_account' do
      it 'returns the current account' do
        account = Account.current
        result = validator.send(:current_account)
        expect(result).to eq(account)
      end

      it 'delegates to Account.current' do
        expect(Account).to receive(:current).and_call_original
        validator.send(:current_account)
      end
    end

    describe '#get_supported_placeholder_expressions' do
      it 'memoizes the result to avoid recomputing' do
        expect(validator).to receive(:placeholders_for_document_storage_path).once.and_call_original
        first_result = validator.send(:get_supported_placeholder_expressions)
        second_result = validator.send(:get_supported_placeholder_expressions)
        expect(first_result).to equal(second_result)
        expect(first_result).to be_an(Array)
      end

      it 'returns cached value when @supported_expressions is already defined' do
        cached_value = ['{{ticket.requester.last_name}}', '{{ticket.requester.name}}']
        validator.instance_variable_set(:@supported_expressions, cached_value)
        expect(validator).not_to receive(:placeholders_for_document_storage_path)
        result = validator.send(:get_supported_placeholder_expressions)
        expect(result).to eq(cached_value)
      end
    end

    describe '#extract_hard_coded_path' do
      it 'removes liquid placeholders correctly' do
        path = 'Documents/{{ticket.requester.last_name}}/Files/{{ticket.requester.name}}'
        hard_coded = validator.send(:extract_hard_coded_path, path)
        expect(hard_coded).to eq('Documents//Files/')
      end

      it 'handles nested placeholders' do
        path = '{{ticket.requester.name}}/{{ticket.requester.last_name}}'
        hard_coded = validator.send(:extract_hard_coded_path, path)
        expect(hard_coded).to eq('/')
      end
    end

    describe '#trim_folder_name' do
      it 'trims spaces from simple folder name' do
        result = validator.send(:trim_folder_name, '  Documents  ')
        expect(result).to eq('Documents')
      end

      it 'preserves internal spaces' do
        result = validator.send(:trim_folder_name, '  My Documents  ')
        expect(result).to eq('My Documents')
      end

      it 'preserves placeholders while trimming' do
        result = validator.send(:trim_folder_name, '  {{ticket.requester.last_name}}  ')
        expect(result).to eq('{{ticket.requester.last_name}}')
      end

      it 'handles multiple placeholders' do
        result = validator.send(:trim_folder_name, '  {{year}}-{{month}}  ')
        expect(result).to eq('{{year}}-{{month}}')
      end

      it 'handles mixed text and placeholders' do
        result = validator.send(:trim_folder_name, '  SR-{{ticket.requester.last_name}}  ')
        expect(result).to eq('SR-{{ticket.requester.last_name}}')
      end
    end

    describe '#validate_folder_names' do
      it 'returns empty array for valid folder names' do
        folder_names = %w[ValidFolder AnotherValid Folder123]
        result = validator.send(:validate_folder_names, folder_names)
        expect(result).to be_empty
      end

      it 'returns invalid characters for problematic folder names' do
        folder_names = %w[ValidFolder Invalid:Folder AnotherValid]
        result = validator.send(:validate_folder_names, folder_names)
        expect(result).to include(':')
      end
    end

    describe '#find_invalid_characters_for_folder' do
      it 'detects forbidden characters' do
        result = validator.send(:find_invalid_characters_for_folder, 'Invalid:Folder')
        expect(result).to include(':')
      end

      it 'detects invalid start characters' do
        result = validator.send(:find_invalid_characters_for_folder, '~InvalidFolder')
        expect(result).to include("'~' at the beginning of folder name")
      end

      it 'detects invalid end characters' do
        result = validator.send(:find_invalid_characters_for_folder, 'InvalidFolder.')
        expect(result).to include("'.' at the end of folder name")
      end
    end
  end
end
