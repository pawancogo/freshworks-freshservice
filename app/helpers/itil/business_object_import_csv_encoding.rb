# frozen_string_literal: true

# Custom object (business object) CSV import only: decodes Excel CP1252 exports and avoids
# String#blank? on invalid UTF-8-labelled bytes. Include after ImportCsvUtil so #content_of overrides.
module Itil
  module BusinessObjectImportCsvEncoding
    def content_of(file_location, bucket_name)
      csv_file = CloudAdapter::Storage.read(file_location, bucket_name)
      # Storage may return UTF-8-labelled bytes that are not valid UTF-8 (e.g. Excel CP1252).
      # blank?/strip can raise ArgumentError: invalid byte sequence in UTF-8.
      return '' if csv_file.nil? || csv_file.bytes.empty?

      raw = csv_file.b
      utf8 = raw.force_encoding(Encoding::UTF_8)
      return utf8 if utf8.valid_encoding?

      raw.force_encoding(Encoding::Windows_1252)
         .encode(Encoding::UTF_8, invalid: :replace, undef: :replace, replace: '')
    end
  end
end
