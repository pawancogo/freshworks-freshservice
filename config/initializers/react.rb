# frozen_string_literal: true
MAX_URI_LENGTH = 'MAX_URI_LENGTH'

if Rails.env.development? && defined?(WEBrick::HTTPRequest)
  WEBrick::HTTPRequest.send(:remove_const, MAX_URI_LENGTH) if WEBrick::HTTPRequest.const_defined?(MAX_URI_LENGTH)
  WEBrick::HTTPRequest.const_set(MAX_URI_LENGTH, 10240)
end

$react_asset_url = "#{$react_asset_host_url_https.sample}"
$itildesk_branch = ''
$react_url = ''

if Rails.env.staging? || Rails.env.production?
  # For prestaging/staging/production deployments, tag is always present
  tag = `git describe --tags`.delete('*', '').strip # returns [TAG]
  # For stack deployment, it is mandatory to create a unique itildesk branch name to link react with itildesk
  # below git command gives itildesk [BRANCH] name or [HEAD] if tag is used for cloning itildesk repo
  rev = `git rev-parse --abbrev-ref HEAD`.delete('*', '').strip # returns [HEAD] or [BRANCH] name
  # REACT_LINKED_ITILDESK_BRANCH is available as global variable in browser window to check the linked version
  $itildesk_branch = (rev == 'HEAD') ? tag : rev
  # react url to be consumed by MFE
  $react_url = "#{$react_asset_url}/mfe/apps/host_main/remoteEntry-#{$itildesk_branch}.js"
end
