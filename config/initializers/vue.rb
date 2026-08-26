# frozen_string_literal: true
MAX_URI_LENGTH = 'MAX_URI_LENGTH'

if Rails.env.development? && defined?(WEBrick::HTTPRequest)
  WEBrick::HTTPRequest.send(:remove_const, MAX_URI_LENGTH) if WEBrick::HTTPRequest.const_defined?(MAX_URI_LENGTH)
  WEBrick::HTTPRequest.const_set(MAX_URI_LENGTH, 10240)
end

$vue_asset_url = "#{$vue_asset_host_url_https.sample}"
$itildesk_branch = ''
$d42_url = ''
$mapping = ''

if Rails.env.staging? || Rails.env.production?
  tag = `git describe --tags`.delete('*', '').strip
  # BRANCH or HEAD, if HEAD it means tag is passed
  rev = `git rev-parse --abbrev-ref HEAD`.delete('*', '').strip

  $itildesk_branch = (rev == 'HEAD') ? tag : rev
  $mapping = Rails.env.staging? ? ENV.fetch('AWS_STACK_NAME', '') : ENV.fetch('AWS_REGION', '')

  # vue url to be consumed by MFE
  $d42_url = "#{$vue_asset_url}/spa_assets/remoteEntry.js?tag=#{$itildesk_branch}&mapping=#{$mapping}".html_safe
else
  $d42_url = "#{$vue_asset_url}/spa_assets/remoteEntry.js"
end
