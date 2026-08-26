require 'open-uri'
module Cmdb::Probe::Util
  include Cmdb::Discovery::Constants
  
  # PROBE_URL = "https://#{Cmdb::ProbeDetails::ENDPOINT}/#{Cmdb::ProbeDetails::BUCKET}/Probe/FreshService Probe-%{probe_version}.msi"

  def probe_manifest
    @probe_manifest ||= JSON.parse(CloudAdapter::Storage.read("#{Cmdb::ProbeDetails::PROBE_FOLDER}/#{Cmdb::ProbeDetails::PROBE_FOLDER.downcase}-manifest.json", Cmdb::ProbeDetails::BUCKET))
  end

  def cdn_probe_manifest
    @cdn_probe_manifest ||= begin
      JSON.parse(URI.open("https://#{Cmdb::ProbeDetails::CDN_ENDPOINT}/#{Cmdb::ProbeDetails::PROBE_FOLDER}/win-manifest.json").read)
    end
  end

  def manifest_version
    probe_manifest["ProductVersion"]
  end

  def cdn_manifest_version
    manifest = cdn_probe_manifest
    (manifest["AvailableTo"] == "*" || manifest["AvailableTo"].include?(current_account.full_domain.split(".").first)) ? manifest["ProductVersion"] : manifest["OldVersion"]
  end

  def probe_src
    "#{Cmdb::ProbeDetails::PROBE_FOLDER}/#{probe_manifest['ProductName'].gsub(" ","-")}-#{manifest_version}.msi"
  end

  def oid_src(version)
    version ? "#{Cmdb::ProbeDetails::PROBE_FOLDER}/devices_v#{version}.csv" : "#{Cmdb::ProbeDetails::PROBE_FOLDER}/devices.csv"
  end

  def cdn_probe_src
    "#{Cmdb::ProbeDetails::PROBE_FOLDER}/win-installer-#{cdn_manifest_version}.msi"
  end

  def probe_filename version: manifest_version
    "fs-#{PROBE_DISCOVERY_TYPE}-#{version}.msi"
  end

  def store_in_s3(payload_path, payload, bucket_name)
    CloudAdapter::Storage.store(payload_path, payload, bucket_name)
  end

  def latest_version?(current_version)
    Gem::Version.new(current_version) < Gem::Version.new(manifest_version)
  end
end
