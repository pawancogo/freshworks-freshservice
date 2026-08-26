# encoding: utf-8
require 'open-uri'

class RemoteFile < ::Tempfile
  include HashUtil

  OpenSSL::SSL.send(:remove_const, :VERIFY_PEER)
  OpenSSL::SSL.send(:const_set, :VERIFY_PEER, OpenSSL::SSL::VERIFY_NONE)

   attr_accessor :open_uri_path, :username, :password

  def initialize(path, username = nil, password = nil, file_name = nil, tmpdir = Dir::tmpdir)
    @original_filename  = file_name || File.basename(path).split('=')[1] || File.basename(path)
    @remote_path        = path
    self.username = username
    self.password = password

    super digest_hash(path), tmpdir
    fetch
  end

  def fetch
    string_io = get_uri
    self.open_uri_path = string_io.path if string_io.respond_to?(:path)
    self.write string_io.read.force_encoding("UTF-8")
    self.rewind
    self
  end

  def unlink_open_uri
    FileUtils.rm_rf open_uri_path
  end

  def original_filename
    @original_filename
  end

  def content_type
    mime = `file --mime -br #{self.path}`.strip
    mime = mime.gsub(/^.*: */,"")
    mime = mime.gsub(/;.*$/,"")
    mime = mime.gsub(/,.*$/,"")
    mime
  end

  def get_uri
    return URI.open(@remote_path) if username.nil? and password.nil?
    URI.open(@remote_path, http_basic_authentication: [username, password])
  end
end
