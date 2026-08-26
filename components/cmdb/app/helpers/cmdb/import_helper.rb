module Cmdb::ImportHelper
  def to_hash(rowarray)
    array_hash = ([nil] + rowarray).inject([]) { |o, e| o << [e, o.size - 1] }
    array_hash[0] = ['...', '']
    return array_hash
  end

  def get_csv_headers
    raw @rows[0].map { |e| e.downcase.strip }.to_json
  end
end
